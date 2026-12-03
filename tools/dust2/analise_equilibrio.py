#!/usr/bin/env python3
"""Análise de equilíbrio do mapa 8x8 (grade de 60 x 50 células de 2 m).

Rodar: python3 tools/dust2/analise_equilibrio.py
Lê grade.txt, zonas.txt e os nomes das áreas em scripts/dust2_dados.gd e escreve
RELATORIO_EQUILIBRIO.md ao lado deste script. Não altera o layout.

Convenções:
- Superfície: toda célula '.' (inclui os telhados do túnel, zona U, e as rampas, zona V).
- Subterrâneo: células '.' das zonas U e V (túnel e rampas). Troca de nível só nas rampas (V).
- Custo: 2 m por passo reto, 2,83 m na diagonal (só com as duas células laterais livres).
- Tempo: distância / velocidade de caminhada (4 m/s) e de corrida (7 m/s), de posture_config.gd.
- Visão: bloqueiam '#' e pilares 'p'. Muros baixos (zona L) são '#' na grade e bloqueiam visão aqui
  (conservador: com a câmera em pé, a visão sobre o muro baixo é maior que isso).
- Spawns = bases A e B (o jogo usa as mesmas bases para renascer e como sites).
"""
import heapq
import math
import os
import re
from collections import deque

AQUI = os.path.dirname(os.path.abspath(__file__))
SCRIPTS = os.path.normpath(os.path.join(AQUI, "..", "..", "scripts"))
TAM = 2.0
VEL_CAMINHADA = 4.0   # m/s (posture_config.gd: walk_speed)
VEL_CORRIDA = 7.0     # m/s (posture_config.gd: sprint_speed)
ORIGEM = (-60.0, -50.0)
RAIO_VISAO = 10       # células (20 m): alcance da análise de visão
RAIO_COBERTURA = 3    # células (6 m): cobertura considerada "perto"

with open(os.path.join(AQUI, "grade.txt")) as f:
    G = [l.rstrip("\n") for l in f if l.strip()]
with open(os.path.join(AQUI, "zonas.txt")) as f:
    Z = [l.rstrip("\n") for l in f if l.strip()]
H, W = len(G), len(G[0])


def ler_areas():
    with open(os.path.join(SCRIPTS, "dust2_dados.gd")) as f:
        texto = f.read()
    bloco = texto[texto.index("const AREAS"):texto.index("const BASES")]
    padrao = r'\["([^"]+)", (\d+), (\d+), (\d+), (\d+), (true|false)\]'
    return [(m.group(1), int(m.group(2)), int(m.group(3)), int(m.group(4)), int(m.group(5)),
             m.group(6) == "true") for m in re.finditer(padrao, bloco)]


AREAS = ler_areas()


def ler_celulas(const):
    """Grade de índices de nome (CELULAS_SUP ou CELULAS_SUB) gerada pelo desenho.py."""
    with open(os.path.join(SCRIPTS, "dust2_dados.gd")) as f:
        texto = f.read()
    nomes = re.findall(r'"([^"]*)"', texto[texto.index("const NOMES"):texto.index("const CELULAS_SUP")])
    linhas = re.findall(r"\[([\d, ]+)\]", texto[texto.index("const " + const):])[:H]
    return nomes, [[int(v) for v in linha.split(",")] for linha in linhas]


NOMES, CELULAS_SUP = ler_celulas("CELULAS_SUP")
_, CELULAS_SUB = ler_celulas("CELULAS_SUB")


def nome(c, r, sub):
    """Nome exato da célula (subárea com o site ou a praça, ou região). Superfície: sub=False; túnel: sub=True."""
    grade = CELULAS_SUB if sub else CELULAS_SUP
    return NOMES[grade[r][c]] or "(sem nome)"


def livre(c, r):
    return 0 <= c < W and 0 <= r < H and G[r][c] == "."


def bloqueia_visao(c, r):
    return not (0 <= c < W and 0 <= r < H) or G[r][c] in "#p"


def camadas(c, r):
    """0 = superfície; -1 = subterrâneo (só U e V, e só se a célula é livre)."""
    if not livre(c, r):
        return []
    return [0, -1] if Z[r][c] in "UV" else [0]


VIZ4 = [(1, 0), (-1, 0), (0, 1), (0, -1)]
VIZ8 = VIZ4 + [(1, 1), (1, -1), (-1, 1), (-1, -1)]


def vizinhos(no):
    """Vizinhos de um nó (c, r, camada) com custo em metros. Diagonal só com as laterais livres."""
    c, r, k = no
    out = []
    for dc, dr in VIZ8:
        nc, nr = c + dc, r + dr
        if k not in camadas(nc, nr):
            continue
        if dc and dr and (k not in camadas(c + dc, r) or k not in camadas(c, r + dr)):
            continue
        custo = TAM * (math.sqrt(2) if dc and dr else 1.0)
        out.append(((nc, nr, k), custo))
    if Z[r][c] == "V" and livre(c, r):          # rampa: troca de nível na mesma célula
        out.append(((c, r, -1 if k == 0 else 0), 0.0))
    return out


def dijkstra(origens, bloqueados=frozenset()):
    dist, prev = {}, {}
    fila = []
    for o in origens:
        dist[o] = 0.0
        heapq.heappush(fila, (0.0, o))
    while fila:
        d, no = heapq.heappop(fila)
        if d > dist.get(no, math.inf):
            continue
        for viz, custo in vizinhos(no):
            if viz[:2] in bloqueados:
                continue
            nd = d + custo
            if nd < dist.get(viz, math.inf):
                dist[viz] = nd
                prev[viz] = no
                heapq.heappush(fila, (nd, viz))
    return dist, prev


def caminho(prev, fim):
    trecho = [fim]
    while trecho[-1] in prev:
        trecho.append(prev[trecho[-1]])
    return list(reversed(trecho))


def nos_da_area(nm):
    for n, c0, r0, c1, r1, s in AREAS:
        if n == nm and not s:
            return [(c, r, 0) for r in range(r0, r1 + 1) for c in range(c0, c1 + 1) if livre(c, r)]
    return []


def centro_da_celula(c, r):
    return (ORIGEM[0] + TAM * (c + 0.5), ORIGEM[1] + TAM * (r + 0.5))


def fluxo_disjunto(origens, destinos, permitidos):
    """Número máximo de rotas sem célula em comum entre origens e destinos (Edmonds-Karp, célula dividida)."""
    cap = {}
    INF = 10 ** 9

    def add(u, v, c):
        cap.setdefault(u, {})
        cap.setdefault(v, {})
        cap[u][v] = cap[u].get(v, 0) + c
        cap[v].setdefault(u, 0)

    for c_, r_ in permitidos:
        add((c_, r_, "in"), (c_, r_, "out"), 1)
        for dc, dr in VIZ4:
            v = (c_ + dc, r_ + dr)
            if v in permitidos:
                add((c_, r_, "out"), (v[0], v[1], "in"), 1)
    for o in origens:
        if o in permitidos:
            add("S", (o[0], o[1], "in"), INF)
    for d in destinos:
        if d in permitidos:
            add((d[0], d[1], "out"), "T", INF)
    flow = 0
    while True:
        pai = {"S": None}
        fila = deque(["S"])
        while fila and "T" not in pai:
            u = fila.popleft()
            for v, c in cap.get(u, {}).items():
                if c > 0 and v not in pai:
                    pai[v] = u
                    fila.append(v)
        if "T" not in pai:
            return flow
        gargalo = INF
        v = "T"
        while pai[v] is not None:
            gargalo = min(gargalo, cap[pai[v]][v])
            v = pai[v]
        v = "T"
        while pai[v] is not None:
            u = pai[v]
            cap[u][v] -= gargalo
            cap[v][u] += gargalo
            v = u
        flow += gargalo


def alcancavel(bloqueado, origens, destinos):
    """Há caminho de superfície entre as origens e os destinos sem passar pela célula bloqueada?"""
    vistos = set()
    fila = deque()
    for o in origens:
        if o[:2] != bloqueado:
            vistos.add(o)
            fila.append(o)
    alvo = set(destinos)
    while fila:
        no = fila.popleft()
        if no in alvo:
            return True
        for viz, _ in vizinhos(no):
            if viz[2] == 0 and viz[:2] != bloqueado and viz not in vistos:
                vistos.add(viz)
                fila.append(viz)
    return False


def hrun(c, r):
    n = 1
    for sg in (1, -1):
        k = c + sg
        while livre(k, r):
            n += 1
            k += sg
    return n


def vrun(c, r):
    n = 1
    for sg in (1, -1):
        k = r + sg
        while livre(c, k):
            n += 1
            k += sg
    return n


def linha_livre(c0, r0, c1, r1):
    dc, dr = abs(c1 - c0), -abs(r1 - r0)
    sc = 1 if c0 < c1 else -1
    sr = 1 if r0 < r1 else -1
    err = dc + dr
    c, r = c0, r0
    while (c, r) != (c1, r1):
        if (c, r) != (c0, r0) and bloqueia_visao(c, r):
            return False
        e2 = 2 * err
        if e2 >= dr:
            err += dr
            c += sc
        if e2 <= dc:
            err += dc
            r += sr
    return True


def componentes(celulas):
    celulas = set(celulas)
    grupos = []
    while celulas:
        semente = celulas.pop()
        grupo = [semente]
        fila = deque([semente])
        while fila:
            c, r = fila.popleft()
            for dc, dr in VIZ4:
                v = (c + dc, r + dr)
                if v in celulas:
                    celulas.remove(v)
                    grupo.append(v)
                    fila.append(v)
        grupos.append(grupo)
    return grupos


def main():
    sup_livres = [(c, r) for r in range(H) for c in range(W) if livre(c, r)]
    A = nos_da_area("Base A")
    B = nos_da_area("Base B")
    praca = nos_da_area("Praça Central")
    tunel_centro = (30, 25, -1)
    relatorio = []

    def p(texto=""):
        relatorio.append(texto)

    # --- simetria da grade
    espelho = sum(1 for r in range(H) for c in range(W) if G[r][c] != G[H - 1 - r][W - 1 - c])
    espelho_z = sum(1 for r in range(H) for c in range(W) if Z[r][c] != Z[H - 1 - r][W - 1 - c])

    # --- distâncias
    dA, prevA = dijkstra(A)
    dB, prevB = dijkstra(B)
    L_AB = min(dA.get((c, r, 0), math.inf) for c, r, _ in B)
    fim_B = min(B, key=lambda n: dA.get(n, math.inf))
    trecho_AB = caminho(prevA, fim_B)
    dP_A = min(dA.get((c, r, 0), math.inf) for c, r, _ in praca)
    dP_B = min(dB.get((c, r, 0), math.inf) for c, r, _ in praca)
    dT_A = dA.get(tunel_centro, math.inf)
    dT_B = dB.get(tunel_centro, math.inf)

    # --- rotas independentes (sem célula em comum) e rotas por faixa de custo
    origens = {(c, r) for c, r, _ in A}
    destinos = {(c, r) for c, r, _ in B}
    dA_c = {(c, r): dA.get((c, r, 0), math.inf) for c, r in sup_livres}
    dB_c = {(c, r): dB.get((c, r, 0), math.inf) for c, r in sup_livres}
    indep = fluxo_disjunto(origens, destinos, set(sup_livres))
    principais = fluxo_disjunto(origens, destinos,
                                {k for k in sup_livres if dA_c[k] + dB_c[k] <= 1.15 * L_AB})
    ate_160 = fluxo_disjunto(origens, destinos,
                               {k for k in sup_livres if dA_c[k] + dB_c[k] <= 1.60 * L_AB})
    alternativas = max(0, ate_160 - principais)

    # --- passagens estreitas e becos
    estreitas = {(c, r) for c, r in sup_livres if min(hrun(c, r), vrun(c, r)) <= 2}
    grupos_estreitos = [g for g in componentes(estreitas) if len(g) >= 3]
    grau = {(c, r): sum(1 for dc, dr in VIZ4 if livre(c + dc, r + dr)) for c, r in sup_livres}
    becos = [k for k in sup_livres if grau[k] == 1]
    cruzamentos_estreitos = [k for k in estreitas if grau[k] >= 3]

    # --- visão: quantas células de superfície cada uma enxerga num raio de 20 m
    visao = {}
    for c, r in sup_livres:
        n = 0
        for dr in range(-RAIO_VISAO, RAIO_VISAO + 1):
            for dc in range(-RAIO_VISAO, RAIO_VISAO + 1):
                if dc * dc + dr * dr > RAIO_VISAO * RAIO_VISAO or (dc == 0 and dr == 0):
                    continue
                if livre(c + dc, r + dr) and linha_livre(c, r, c + dc, r + dr):
                    n += 1
        visao[(c, r)] = n
    valores = sorted(visao.values())
    corte_top = valores[int(len(valores) * 0.95)]
    topo_visao = [k for k in sup_livres if visao[k] >= corte_top]

    # --- cobertura: célula com nenhum obstáculo a até RAIO_COBERTURA
    def tem_cobertura(c, r):
        for dr in range(-RAIO_COBERTURA, RAIO_COBERTURA + 1):
            for dc in range(-RAIO_COBERTURA, RAIO_COBERTURA + 1):
                if 0 <= c + dc < W and 0 <= r + dr < H and G[r + dr][c + dc] in "#p":
                    return True
        return False
    exposta = [k for k in sup_livres if not tem_cobertura(*k)]

    # --- gargalos: células do caminho mais curto cuja remoção separa A de B na superfície
    gargalos = []
    for c, r, _ in trecho_AB:
        if (c, r) in origens or (c, r) in destinos:
            continue
        if not alcancavel((c, r), A, B):
            gargalos.append((c, r))
    gargalos = sorted(set(gargalos))

    # --- a superfície liga as bases sem o túnel? (a busca de alcancavel só anda na camada 0)
    superficie_liga = alcancavel((-9, -9), A, B)  # célula fora do mapa: nenhuma célula é bloqueada
    # o caminho mais curto A->B usa o túnel?
    usa_tunel = sum(1 for n in trecho_AB if n[2] == -1)

    # ---- montagem do relatório
    p("# Relatório de equilíbrio do mapa 8x8 (Dust 2 próprio)")
    p()
    p("Gerado por `tools/dust2/analise_equilibrio.py` a partir de `grade.txt`, `zonas.txt` e `dust2_dados.gd`.")
    p("Este relatório só mede o layout atual. Nenhum dado do mapa foi alterado.")
    p()
    p("## Premissas")
    p()
    p(f"- Grade de {W} x {H} células de {TAM:.0f} m. Caminhada {VEL_CAMINHADA:.0f} m/s, corrida {VEL_CORRIDA:.0f} m/s.")
    p("- **Spawns = bases.** Base A e Base B são, ao mesmo tempo, o ponto de renascer e os sites A e B.")
    p("  Por isso a distância de cada spawn ao seu próprio site é zero. Este relatório mede a Base A e a Base B")
    p("  uma em relação à outra e em relação à Praça Central e ao túnel. Ver a seção de recomendações.")
    p("- Visão útil: 20 m. Cobertura: obstáculo a até 6 m. Gargalo: célula que, se removida, desconecta A de B na superfície.")
    p()
    p("## 1. Distâncias e tempo")
    p()
    p("| Trajeto | Distância (m) | Caminhando (s) | Correndo (s) |")
    p("|---|---:|---:|---:|")
    for nm, d in [("Base A -> Base B (superfície)", L_AB), ("Base A -> Praça Central", dP_A),
                  ("Base B -> Praça Central", dP_B), ("Base A -> centro do túnel", dT_A),
                  ("Base B -> centro do túnel", dT_B)]:
        p(f"| {nm} | {d:.1f} | {d / VEL_CAMINHADA:.1f} | {d / VEL_CORRIDA:.1f} |")
    p()
    p(f"Trajeto mais curto A->B: passa por {usa_tunel} célula(s) do túnel."
      if usa_tunel else "Trajeto mais curto A->B: só na superfície.")
    p(f"Simetria da grade: {espelho} células de terreno e {espelho_z} de zona diferem da cópia girada 180 graus.")
    p()
    p("## 2. Rotas")
    p()
    p(f"- Rotas independentes entre as bases (sem célula em comum): **{indep}**.")
    p(f"- Rotas principais (custo até 15% acima do mais curto): **{principais}**.")
    p(f"- Rotas alternativas (custo de 15% a 60% acima do mais curto): **{alternativas}**.")
    p(f"- A superfície liga as bases sem usar o túnel: **{'sim' if superficie_liga else 'não'}**.")
    p()
    p("## 3. Corredores estreitos, becos e cruzamentos")
    p()
    p(f"- Células de passagem de até 4 m de largura: **{len(estreitas)}**, em **{len(grupos_estreitos)}** passagens com 3 ou mais células.")
    passagens = sorted(grupos_estreitos, key=len)
    for g in passagens[:12]:
        c, r = g[0]
        p(f"  - {len(g)} células perto de {nome(c, r, False)} (ex.: célula {c},{r}).")
    p(f"- Becos sem saída (célula com uma única vizinha livre): **{len(becos)}**.")
    for c, r in becos[:12]:
        p(f"  - {nome(c, r, False)} (célula {c},{r}).")
    p(f"- Cruzamentos dentro de passagens estreitas: **{len(cruzamentos_estreitos)}**.")
    p("  (Cruzamentos em praça aberta não entram aqui: em área aberta toda célula tem 4 vizinhas.)")
    p()
    p("## 4. Visão e cobertura")
    p()
    p(f"- Células de superfície que enxergam 95% ou mais do máximo de visão (vantagem de visão): **{len(topo_visao)}**.")
    contagem = {}
    for c, r in topo_visao:
        contagem[nome(c, r, False)] = contagem.get(nome(c, r, False), 0) + 1
    for nm, n in sorted(contagem.items(), key=lambda kv: -kv[1])[:8]:
        p(f"  - {nm}: {n} células.")
    p(f"- Células sem cobertura a 6 m (campo aberto): **{len(exposta)}** de {len(sup_livres)} "
      f"({100 * len(exposta) / len(sup_livres):.0f}%).")
    contagem = {}
    for c, r in exposta:
        contagem[nome(c, r, False)] = contagem.get(nome(c, r, False), 0) + 1
    for nm, n in sorted(contagem.items(), key=lambda kv: -kv[1])[:8]:
        p(f"  - {nm}: {n} células expostas.")
    p()
    p("## 5. Gargalos")
    p()
    p(f"- Células do caminho A->B que, se bloqueadas, cortam a ligação na superfície: **{len(gargalos)}**.")
    for c, r in gargalos:
        p(f"  - célula {c},{r} ({nome(c, r, False)}).")
    if not gargalos:
        p("  - Nenhum: há pelo menos duas rotas disjuntas entre as bases.")
    p()
    p("## 6. Pontos de atenção (pelos números acima)")
    p()
    p(f"- Rotas independentes: {indep}. Abaixo de 3, uma bomba de rota (um jogador bloqueando um corredor) "
      "corta o acesso inteiro.")
    p(f"- Becos: {len(becos)}. Becos dão vantagem a quem está dentro, porque a saída é uma só.")
    p(f"- Exposição: {100 * len(exposta) / len(sup_livres):.0f}% da superfície sem cobertura num raio de 6 m.")
    p()
    return "\n".join(relatorio) + "\n"


if __name__ == "__main__":
    texto = main()
    saida = os.path.join(AQUI, "RELATORIO_EQUILIBRIO.md")
    with open(saida, "w", encoding="utf-8") as f:
        f.write(texto)
    print(texto)
    print("ESCRITO", saida)
