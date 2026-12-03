"""Desenha o mapa estilo Dust 2 (layout próprio) em grade de células de 2 m e gera os dados que o jogo lê.

Saídas (rodar: python3 desenho.py):
  grade.txt       geometria: '#' parede, '.' chão, 'p' pilar (em cima do chão)
  zonas.txt       material de cada célula:
                    chão:   G grama  D terra  C concreto  R piso rachado (bases)
                            V rampa do túnel  U túnel (vazio: o teto e o chão do túnel são peças à parte)
                            Q chão sobre a rocha do túnel (a rocha vai até o subsolo, em preto)
                    parede: K concreto alto (4 m)  T azulejo (3,5 m, bases)  E concreto enfeitado (3,5 m)
                            B tijolo (3 m)  L muro baixo (1,2 m)  P preto (3 m, boca do túnel)
  scripts/dust2_dados.gd  nomes das áreas, bases, luminárias, placas, entradas dos objetivos A e B e a identidade
                          de cada base (faixas, janelas e porta, sem colisão). O jogo lê este arquivo.

Eixos: coluna = x (oeste -> leste), linha = z (norte -> sul). Célula (c, r): x = -60 + 2c + 1, z = -50 + 2r + 1.
Layout girado 180 graus: Base A (sudoeste) e Base B (nordeste) são iguais, e o túnel passa na vertical pelo centro,
sob a Praça Central. Rodar o script também confere a simetria e mostra métricas (caminhos, becos, cruzamentos).
"""
import os
from collections import deque

W, H = 60, 50
g = [["#"] * W for _ in range(H)]    # '#' parede, '.' chão, 'p' pilar
Z = [[None] * W for _ in range(H)]   # zona de material (ver o cabeçalho)
AQUI = os.path.dirname(os.path.abspath(__file__))
SCRIPTS = os.path.normpath(os.path.join(AQUI, "..", "..", "scripts"))


def pinta(c0, r0, c1, r1, ch=".", zona=None):
    for r in range(r0, r1 + 1):
        for c in range(c0, c1 + 1):
            g[r][c] = ch
            if zona is not None:
                Z[r][c] = zona


# --- superfície: pisos e zonas (ordem importa: o que vem depois pinta por cima)
PISOS = [
    (6, 3, 12, 13, "G"),          # Canto Noroeste (grama)
    (47, 36, 53, 46, "G"),        # Canto Sudeste (grama)
    (6, 14, 12, 35, "D"),         # Corredor Oeste (terra)
    (47, 14, 53, 35, "D"),        # Corredor Leste (terra)
    (13, 3, 44, 8, "C"),          # Corredor Norte
    (15, 41, 46, 46, "C"),        # Corredor Sul
    (13, 9, 46, 13, "C"),         # Praça Norte
    (13, 36, 46, 40, "C"),        # Praça Sul
    (20, 14, 39, 35, "C"),        # Praça Central (em cima do túnel)
    (13, 23, 19, 26, "C"),        # Passagem Oeste
    (40, 23, 46, 26, "C"),        # Passagem Leste
    (6, 36, 14, 44, "R"),         # Base A (piso rachado)
    (45, 5, 53, 13, "R"),         # Base B (piso rachado)
]
for c0, r0, c1, r1, z in PISOS:
    pinta(c0, r0, c1, r1, ".", z)

# --- rampas de entrada do túnel: uma ao norte, outra ao sul (descem 3,2 m em 8 m)
pinta(29, 12, 30, 15, ".", "V")
pinta(29, 34, 30, 37, ".", "V")

# --- túnel vertical: núcleo, salas de emboscada e nichos (tudo abaixo da praça)
pinta(28, 16, 31, 33, ".", "U")
for c0, r0, c1, r1 in [(24, 21, 27, 23), (32, 26, 35, 28),       # salas de emboscada
                       (25, 17, 27, 18), (25, 29, 27, 30),       # nichos do lado oeste
                       (32, 31, 34, 32), (32, 19, 34, 20)]:      # nichos do lado leste
    pinta(c0, r0, c1, r1, ".", "U")

# --- bocas do túnel: paredes pretas dos dois lados da passagem
for c, r in [(28, 14), (28, 15), (31, 14), (31, 15), (28, 34), (28, 35), (31, 34), (31, 35)]:
    g[r][c] = "#"
    Z[r][c] = "P"

# --- pilares (cilíndricos na geometria) e muros baixos (cobertura)
for c, r in [(22, 17), (37, 32), (17, 11), (42, 38)]:
    g[r][c] = "p"
for c0, r0, c1, r1 in [(24, 6, 25, 7), (34, 42, 35, 43),    # muros no meio dos corredores Norte e Sul
                       (20, 19, 23, 19), (36, 30, 39, 30)]:  # muros na praça
    for r in range(r0, r1 + 1):
        for c in range(c0, c1 + 1):
            g[r][c] = "#"
            Z[r][c] = "L"


# --- zonas das paredes que sobraram: pelo chão vizinho (base -> azulejo, grama -> enfeitada, terra -> tijolo)
def zona_vizinha(c, r):
    zonas = set()
    for dc, dr in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        x, y = c + dc, r + dr
        if 0 <= x < W and 0 <= y < H and g[y][x] != "#":
            zonas.add(Z[y][x])
    return zonas


for r in range(H):
    for c in range(W):
        if g[r][c] == "#" and Z[r][c] is None:
            z = zona_vizinha(c, r)
            if "R" in z:
                Z[r][c] = "T"
            elif "G" in z:
                Z[r][c] = "E"
            elif "D" in z:
                Z[r][c] = "B"
            else:
                Z[r][c] = "K"

# --- rocha em volta do túnel: chão de superfície com a parte de baixo preta
for r in range(H):
    for c in range(W):
        if g[r][c] == "#" or Z[r][c] in ("U", "V"):
            continue
        vizinho_do_tunel = any(
            0 <= c + dc < W and 0 <= r + dr < H and Z[r + dr][c + dc] == "U"
            for dc in (-1, 0, 1) for dr in (-1, 0, 1))
        if vizinho_do_tunel:
            Z[r][c] = "Q"

# --- áreas com nome (o primeiro retângulo que contém a célula vence)
AREAS_SUP = [
    ("Base A", 6, 36, 14, 44),
    ("Base B", 45, 5, 53, 13),
    ("Entrada Norte do Túnel", 29, 12, 30, 15),
    ("Entrada Sul do Túnel", 29, 34, 30, 37),
    ("Canto Noroeste", 6, 3, 12, 13),
    ("Canto Sudeste", 47, 36, 53, 46),
    ("Corredor Oeste", 6, 14, 12, 35),
    ("Corredor Leste", 47, 14, 53, 35),
    ("Corredor Norte", 13, 3, 44, 8),
    ("Corredor Sul", 15, 41, 46, 46),
    ("Praça Norte", 13, 9, 46, 13),
    ("Praça Sul", 13, 36, 46, 40),
    ("Passagem Oeste", 13, 23, 19, 26),
    ("Passagem Leste", 40, 23, 46, 26),
    ("Praça Central", 20, 14, 39, 35),
]
AREAS_SUB = [
    ("Túnel · Nicho", 25, 17, 27, 18), ("Túnel · Nicho", 25, 29, 27, 30),
    ("Túnel · Nicho", 32, 31, 34, 32), ("Túnel · Nicho", 32, 19, 34, 20),
    ("Túnel · Sala de Emboscada", 24, 21, 27, 23), ("Túnel · Sala de Emboscada", 32, 26, 35, 28),
    ("Túnel Central", 28, 16, 31, 33),
]
# --- subáreas: parte de um site ou da praça, com nome próprio. A subárea vence a região em que está.
# Base A é o canto oeste de uma área aberta (sem sala fechada); Base B não tem rampa nem acesso direto ao túnel
# (o túnel fica pela Praça Norte e Sul), então os nomes saem da geografia real.
SUBAREAS_SUP = [
    ("Base A · Entrada Principal", 13, 36, 15, 40),
    ("Base A · Corredor de Acesso", 6, 33, 12, 35),
    ("Base A · Cobertura", 6, 36, 12, 40),
    ("Base A · Plataforma", 7, 41, 11, 44),
    ("Base B · Entrada Oeste", 45, 5, 46, 13),
    ("Base B · Entrada Sul", 47, 12, 53, 13),
    ("Base B · Plataforma B", 49, 5, 53, 9),
    ("Base B · Área de Cobertura", 47, 7, 48, 10),
    ("Praça Central · Entrada Norte da Praça", 20, 14, 27, 16),
    ("Praça Central · Entrada Norte da Praça", 32, 14, 39, 16),
    ("Praça Central · Entrada Sul da Praça", 20, 33, 27, 35),
    ("Praça Central · Entrada Sul da Praça", 32, 33, 39, 35),
    ("Praça Central · Barreira Curva", 20, 17, 24, 19),
    ("Praça Central · Barreira Curva", 35, 30, 39, 32),
    ("Praça Central · Saída Oeste", 20, 23, 22, 26),
    ("Praça Central · Saída Leste", 37, 23, 39, 26),
]
BASE_A = (-39.0, 0.0, 31.0)     # centro da Base A (c 10, r 40)
BASE_B = (39.0, 0.0, -31.0)     # centro da Base B (c 49, r 9)
LUZ_ROWS = [17, 21, 25, 29, 33]  # luminárias no teto do túnel, no eixo x = 0
LUZES = [(0.0, -0.3, -50.0 + 2 * r + 1) for r in LUZ_ROWS]
PLACAS = [("BASE A", (-39.0, 3.2, 31.0)), ("BASE B", (39.0, 3.2, -31.0)),
          ("TÚNEL", (0.0, 4.0, -20.0)), ("TÚNEL", (0.0, 4.0, 20.0))]


def centro(c, r):
    return -60.0 + 2 * c + 1, -50.0 + 2 * r + 1


def area_de(c, r, sub):
    for nome, c0, r0, c1, r1 in (AREAS_SUB if sub else AREAS_SUP):
        if c0 <= c <= c1 and r0 <= r <= r1:
            return nome
    return None


# --- conferências: simetria, becos sem saída, cruzamentos e caminhos entre bases e túnel
assinalados = 0
for r in range(H):
    for c in range(W):
        if g[r][c] != g[H - 1 - r][W - 1 - c] or Z[r][c] != Z[H - 1 - r][W - 1 - c]:
            assinalados += 1
print("assimetrias (grade ou zona):", assinalados)

passavel = [[g[r][c] != "#" and g[r][c] != "p" for c in range(W)] for r in range(H)]


def vizinhos(c, r):
    for dc, dr in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        x, y = c + dc, r + dr
        if 0 <= x < W and 0 <= y < H and passavel[y][x]:
            yield x, y


def distancias(origem):
    dist = {origem: 0}
    fila = deque([origem])
    while fila:
        c, r = fila.popleft()
        for x, y in vizinhos(c, r):
            if (x, y) not in dist:
                dist[(x, y)] = dist[(c, r)] + 1
                fila.append((x, y))
    return dist


def cel(p):
    return int((p[0] + 60) // 2), int((p[2] + 50) // 2)


ini = (10, 40)
dist_a = distancias(ini)
sup = [(c, r) for r in range(H) for c in range(W) if passavel[r][c] and Z[r][c] != "U"]
print("células de superfície alcançáveis a partir da Base A:", sum(1 for p in sup if p in dist_a), "de", len(sup))
print("caminho Base A -> Base B:", dist_a.get((49, 9)), "células")
print("caminho Base A -> entrada norte do túnel:", dist_a.get((29, 13)), "células")
print("caminho Base A -> centro do túnel:", dist_a.get((29, 25)), "células (passa pela entrada)")
becos = cruzamentos = 0
for c, r in sup:
    n = sum(1 for _ in vizinhos(c, r))
    if n == 1:
        becos += 1
    elif n >= 3:
        cruzamentos += 1
print("becos sem saída (células):", becos, " cruzamentos (células com 3 ou mais saídas):", cruzamentos)

# --- nomes por célula: a subárea vence a região; subáreas com nomes diferentes não podem se sobrepor
def dentro(c, r, rect):
    _, c0, r0, c1, r1 = rect
    return c0 <= c <= c1 and r0 <= r <= r1


def sobrepoe(a, b):
    return a[1] <= b[3] and b[1] <= a[3] and a[2] <= b[4] and b[2] <= a[4]


for i, a in enumerate(SUBAREAS_SUP):
    for b in SUBAREAS_SUP[i + 1:]:
        if a[0] != b[0] and sobrepoe(a, b):
            raise SystemExit("conflito de subáreas: %s x %s" % (a[0], b[0]))


def nome_sup(c, r):
    for rect in SUBAREAS_SUP + AREAS_SUP:
        if dentro(c, r, rect):
            return rect[0]
    return ""


def nome_sub(c, r):
    for rect in AREAS_SUB:
        if dentro(c, r, rect):
            return rect[0]
    return nome_sup(c, r)      # rampas (zona V) valem nos dois níveis: usam o nome da superfície


NOMES = [""]               # índice 0 = sem nome
for rect in SUBAREAS_SUP + AREAS_SUP + AREAS_SUB:
    if rect[0] not in NOMES:
        NOMES.append(rect[0])
CELULAS_SUP = [[NOMES.index(nome_sup(c, r)) for c in range(W)] for r in range(H)]
CELULAS_SUB = [[NOMES.index(nome_sub(c, r)) for c in range(W)] for r in range(H)]
print("nomes de lugares:", len(NOMES) - 1, " células andáveis sem nome:",
      sum(1 for r in range(H) for c in range(W) if passavel[r][c] and CELULAS_SUP[r][c] == 0))

# --- objetivos A e B (as duas bases): a entrada principal de cada base leva a cor do time e o nome da subárea.
# Só células andáveis; é decoração no chão, sem colisão.
OBJETIVOS = [("Base A", "Base A · Entrada Principal"), ("Base B", "Base B · Entrada Oeste")]
MARCAS_ENTRADA = []
for base, sub in OBJETIVOS:
    cels = [(c, r) for r in range(H) for c in range(W) if passavel[r][c] and nome_sup(c, r) == sub]
    if not cels:
        raise SystemExit("objetivo sem células de entrada: %s" % sub)
    MARCAS_ENTRADA.append((base, sub, cels))
print("entradas dos objetivos:", [(base, len(cels)) for base, _, cels in MARCAS_ENTRADA])

# --- identidade de cada base (decoração, sem colisão): faixa da cor do time no rodapé das paredes de azulejo que dão
# para o chão da base, janelas nos trechos longos, uma porta no maior trecho. Trecho = paredes 'T' encostadas em linha,
# com a mesma direção (a normal aponta da parede para o chão).
DIRECOES = [(1, 0), (-1, 0), (0, 1), (0, -1)]


def faces_da_base(nome_base):
    faces = set()
    for c in range(W):
        for r in range(H):
            if not passavel[r][c] or not nome_sup(c, r).startswith(nome_base):
                continue
            for dc, dr in DIRECOES:
                wc, wr = c + dc, r + dr
                if 0 <= wc < W and 0 <= wr < H and g[wr][wc] == "#" and Z[wr][wc] == "T":
                    faces.add((wc, wr, -dc, -dr))
    return faces


def trechos(faces):
    """Agrupa as faces de mesma normal, em linha e encostadas: [((nc, nr), linha, [índices])]."""
    out = []
    for nc, nr in sorted({(f[2], f[3]) for f in faces}):
        linhas = {}
        for wc, wr, a, b in faces:
            if (a, b) != (nc, nr):
                continue
            if nc != 0:
                linhas.setdefault(wc, []).append(wr)
            else:
                linhas.setdefault(wr, []).append(wc)
        for linha in sorted(linhas):
            idxs = sorted(linhas[linha])
            corrida = [idxs[0]]
            for i in idxs[1:]:
                if i == corrida[-1] + 1:
                    corrida.append(i)
                else:
                    out.append(((nc, nr), linha, corrida))
                    corrida = [i]
            out.append(((nc, nr), linha, corrida))
    return out


def ponto_na_face(normal, linha, i):
    """Ponto (x, z) na face da parede, no meio da célula i de um trecho."""
    nc, nr = normal
    if nc != 0:
        return (-60.0 + 2 * linha + 1 + nc, -50.0 + 2 * i + 1)
    return (-60.0 + 2 * i + 1, -50.0 + 2 * linha + 1 + nr)


TRILHOS = []    # [base, x, z, normal_x, normal_z, comprimento]
JANELAS = []    # [base, x, z, normal_x, normal_z]
PORTAS = []     # [base, x, z, normal_x, normal_z]
for base, _sub, _cels in MARCAS_ENTRADA:
    trechos_base = trechos(faces_da_base(base))
    if not trechos_base:
        raise SystemExit("base sem parede de azulejo voltada para o chão: %s" % base)
    porta = max(trechos_base, key=lambda t: len(t[2]))      # o maior trecho recebe a porta
    if len(porta[2]) < 3:
        raise SystemExit("base sem trecho de 3 células para a porta: %s" % base)
    for normal, linha, idxs in trechos_base:
        n = len(idxs)
        a = ponto_na_face(normal, linha, idxs[0])
        b = ponto_na_face(normal, linha, idxs[-1])
        meio = ((a[0] + b[0]) / 2, (a[1] + b[1]) / 2)
        TRILHOS.append((base, meio[0], meio[1], normal[0], normal[1], 2.0 * n))
        if (normal, linha, idxs) == porta:
            p = ponto_na_face(normal, linha, idxs[n // 2])
            PORTAS.append((base, p[0], p[1], normal[0], normal[1]))
            continue
        if n < 3:
            continue
        escolhidos = [idxs[n // 4], idxs[(3 * n) // 4]] if n >= 6 else [idxs[n // 2]]
        for i in escolhidos:
            p = ponto_na_face(normal, linha, i)
            JANELAS.append((base, p[0], p[1], normal[0], normal[1]))
print("identidade das bases: trilhos", len(TRILHOS), "janelas", len(JANELAS), "portas", len(PORTAS))

# --- saídas
with open(os.path.join(AQUI, "grade.txt"), "w") as f:
    for row in g:
        f.write("".join(row) + "\n")
with open(os.path.join(AQUI, "zonas.txt"), "w") as f:
    for row in Z:
        f.write("".join(z if z else "#" for z in row) + "\n")


def gd_lista(linhas, nome):
    out = ["const %s := [" % nome]
    out += ['\t"%s",' % linha for linha in linhas]
    out.append("]")
    return out


def gd_areas():
    out = ["const AREAS := ["]
    for nome, c0, r0, c1, r1 in AREAS_SUP:
        out.append('\t["%s", %d, %d, %d, %d, false],' % (nome, c0, r0, c1, r1))
    for nome, c0, r0, c1, r1 in AREAS_SUB:
        out.append('\t["%s", %d, %d, %d, %d, true],' % (nome, c0, r0, c1, r1))
    out.append("]")
    return out


linhas = ['## Gerado por tools/dust2/desenho.py. Não editar à mão: rode o script e copie a saída.',
          "extends RefCounted", ""]
linhas += gd_lista(["".join(row) for row in g], "GRADE") + [""]
linhas += gd_lista(["".join(z if z else "#" for z in row) for row in Z], "ZONAS") + [""]
linhas += gd_areas() + [""]
linhas += ["## Nome de cada célula (índice em NOMES; 0 = sem nome). CELULAS_SUB vale no subterrâneo (y < -1).", "const NOMES := ["]
linhas += ['\t"%s",' % n for n in NOMES] + ["]", ""]
linhas += ["const CELULAS_SUP := ["] + ["\t[%s]," % ", ".join(str(v) for v in row) for row in CELULAS_SUP] + ["]", ""]
linhas += ["const CELULAS_SUB := ["] + ["\t[%s]," % ", ".join(str(v) for v in row) for row in CELULAS_SUB] + ["]", ""]
linhas += ["const BASES := [Vector3(%.1f, %.1f, %.1f), Vector3(%.1f, %.1f, %.1f)]" % (BASE_A + BASE_B), ""]
linhas += ["const LUZES := ["] + ["\tVector3(%.1f, %.1f, %.1f)," % p for p in LUZES] + ["]", ""]
linhas += ["const PLACAS := ["] + ['\t["%s", Vector3(%.1f, %.1f, %.1f)],' % (t, *p) for t, p in PLACAS] + ["]", ""]
linhas += ["## Objetivos A e B: [time, nome da entrada, células [c, r]] (decoração no chão, sem colisão)."]
linhas += ["const MARCAS_ENTRADA := ["]
for base, sub, cels in MARCAS_ENTRADA:
    linhas += ['\t["%s", "%s", [%s]],' % (base, sub, ", ".join("[%d, %d]" % (c, r) for c, r in cels))]
linhas += ["]", ""]
linhas += ["## Identidade das bases (decoração, sem colisão). Trilho: [base, x, z, normal_x, normal_z, comprimento];",
           "## janela e porta: [base, x, z, normal_x, normal_z]. A normal aponta da parede para o chão da base."]
linhas += ["const TRILHOS := ["] + ['\t["%s", %.2f, %.2f, %d, %d, %.1f],' % (b, x, z, nx, nz, comp)
                                     for b, x, z, nx, nz, comp in TRILHOS] + ["]", ""]
linhas += ["const JANELAS := ["] + ['\t["%s", %.2f, %.2f, %d, %d],' % (b, x, z, nx, nz) for b, x, z, nx, nz in JANELAS] + ["]", ""]
linhas += ["const PORTAS := ["] + ['\t["%s", %.2f, %.2f, %d, %d],' % (b, x, z, nx, nz) for b, x, z, nx, nz in PORTAS] + ["]", ""]
with open(os.path.join(SCRIPTS, "dust2_dados.gd"), "w") as f:
    f.write("\n".join(linhas) + "\n")

for r in range(H):
    print("%2d %s   %s" % (r, "".join(g[r]), "".join(z if z else "#" for z in Z[r])))
