"""Constrói a geometria do mapa a partir de grade.txt e zonas.txt e exporta um .glb para o Godot.

Rodar (Blender 4.x, sem janela):
  blender -b -P construir_glb.py -- <saida.glb>

Convenção: x = oeste->leste; no Blender, X = x, Y = -z (o exportador glTF troca Y e Z), Z = altura.
Altura 0 = chão da superfície. O túnel fica abaixo: chão em -3,2 m, teto de duas chapas (concreto em cima,
preto embaixo). A rocha em volta do túnel (zona Q) é preta por baixo e tem chão de concreto em cima, então
quem anda na praça pisa numa superfície única e a parte preta só aparece dentro do túnel.

Objetos exportados (o nome vira o nó no Godot e define o material):
  chao (concreto, grama, terra, piso rachado, rampas e chapa de cima do teto), piso_subterraneo (chão do túnel),
  teto_subterraneo (fundo preto do teto), solo_subterraneo (rocha preta sob o chão da praça),
  parede_tunel (boca do túnel, preta), parede_concreto, parede_azulejo, parede_enfeitada, parede_tijolo,
  parede_baixa, enfeites (pilastras e cornijas), portal (verga das bocas), pilares (cilíndricos),
  varanda (lajes, pilares e rampas das duas varandas de 7 m, e a ponte entre elas; as paredes são parede_concreto).
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

TAM = 2.0            # metros por célula
CHAO_ESP = 0.2       # espessura do piso da superfície (topo em y = 0)
PROF_TUNEL = -3.2    # chão do túnel
PROF_BASE = -3.4     # base de paredes, rocha e rampas (sem vão por baixo)
TETO_CHAPA = -0.12   # chapa de concreto do teto (topo em 0)
TETO_FUNDO = -0.2    # fundo preto do teto
ALTURA = {"K": 4.0, "T": 3.5, "E": 3.5, "B": 3.0, "L": 1.2, "P": 3.0}
NOME_PAREDE = {"K": "parede_concreto", "T": "parede_azulejo", "E": "parede_enfeitada",
               "B": "parede_tijolo", "L": "parede_baixa", "P": "parede_tunel"}
PILAR_RAIO = 0.9
PILAR_ALT = 3.5
PORTAL = (2.6, 3.5)  # verga das bocas do túnel
PISO_DE_CHAO = set("GDCRQ")   # zonas com chão de superfície comum

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PASTA = os.path.dirname(os.path.abspath(__file__))
SAIDA = ARGS[0] if ARGS else os.path.join(PASTA, "dust2.glb")

with open(os.path.join(PASTA, "grade.txt")) as f:
    GRADE = [l.rstrip("\n") for l in f if l.strip()]
with open(os.path.join(PASTA, "zonas.txt")) as f:
    ZONAS = [l.rstrip("\n") for l in f if l.strip()]
H = len(GRADE)
W = len(GRADE[0])


def grade(c, r):
    return GRADE[r][c] if 0 <= c < W and 0 <= r < H else "#"


def zona(c, r):
    return ZONAS[r][c] if 0 <= c < W and 0 <= r < H else "#"


def caixa(bm, x0, x1, y0, y1, z0, z1):
    """Bloco alinhado aos eixos (coordenadas do Blender). Devolve os vértices novos."""
    cubo = bmesh.ops.create_cube(bm, size=1.0)
    verts = cubo["verts"]
    escala = Matrix.Diagonal((x1 - x0, y1 - y0, z1 - z0, 1.0))
    mover = Matrix.Translation(Vector(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)))
    bmesh.ops.transform(bm, matrix=mover @ escala, verts=verts)
    return list(verts)


def cilindro(bm, x, z, raio, altura, segs=16):
    """Pilar cilíndrico em (x, z) do mapa, de y 0 até altura."""
    antes = set(bm.verts)
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segs, radius1=raio, radius2=raio,
                          depth=altura)
    novos = [v for v in bm.verts if v not in antes]
    m = Matrix.Translation(Vector((x, -z, altura / 2.0)))
    bmesh.ops.transform(bm, matrix=m, verts=novos)


def para_objeto(nome, bm):
    if len(bm.faces) == 0:
        bm.free()
        return None
    me = bpy.data.meshes.new(nome)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(nome, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


bpy.ops.wm.read_factory_settings(use_empty=True)
bms = {}


def bm_de(nome):
    if nome not in bms:
        bms[nome] = bmesh.new()
    return bms[nome]


def caixa_cel(nome, c0, r0, c1, r1, h0, h1, folga=0.0):
    """Caixa que cobre as células de (c0, r0) a (c1, r1), de altura h0 a h1 (folga em metros para as bordas)."""
    x0 = -60.0 + TAM * c0 - folga
    x1 = -60.0 + TAM * (c1 + 1) + folga
    z0 = -50.0 + TAM * r0 - folga
    z1 = -50.0 + TAM * (r1 + 1) + folga
    caixa(bm_de(nome), x0, x1, -z1, -z0, h0, h1)


def altura_rampa(z, norte):
    """Altura do topo da rampa no ponto z (metros). Norte: desce de z=-26 (superfície) a z=-18 (túnel)."""
    if norte:
        return PROF_TUNEL * (z + 26.0) / 8.0
    return PROF_TUNEL * (26.0 - z) / 8.0


def rampa(c0, r0, c1, r1, norte):
    """Rampa de entrada: bloco com o topo inclinado ao longo do eixo z."""
    antes = set(bm_de("chao").verts)
    caixa_cel("chao", c0, r0, c1, r1, PROF_BASE, 0.0)
    for v in bm_de("chao").verts:
        if v not in antes and abs(v.co.z) < 1e-6:
            z = -v.co.y
            v.co.z = altura_rampa(z, norte)


# --- chão da superfície, rocha do túnel e o túnel (uma caixa por célula; o Blender une os vértices)
for r in range(H):
    for c in range(W):
        g_ = grade(c, r)
        z_ = zona(c, r)
        if g_ == "#" or z_ == "V":
            continue
        if z_ == "U":
            caixa_cel("chao", c, r, c, r, TETO_CHAPA, 0.0)                    # chapa de cima do teto (concreto)
            caixa_cel("teto_subterraneo", c, r, c, r, TETO_FUNDO, TETO_CHAPA)  # fundo do teto (preto)
            caixa_cel("piso_subterraneo", c, r, c, r, PROF_BASE, PROF_TUNEL)   # chão do túnel (preto)
        elif z_ in PISO_DE_CHAO:
            caixa_cel("chao", c, r, c, r, -CHAO_ESP, 0.0)
            if z_ == "Q":
                caixa_cel("solo_subterraneo", c, r, c, r, PROF_BASE, -CHAO_ESP)  # rocha preta sob a praça

# --- rampas: a do norte e a do sul descem da praça até o túnel
for r0, r1, norte in [(12, 15, True), (34, 37, False)]:
    rampa(29, r0, 30, r1, norte)

# --- varandas: piso a 7 m com uma rampa perto de cada base e paredes altas nas bordas (ninguém cai de lá).
# O mapa é simétrico: a varanda B é a A girada 180 graus (espelho: x e z trocam de sinal).
VARANDA_ALT = 7.0      # altura do piso da varanda
VARANDA_PAREDE = 3.0   # altura das paredes da borda, acima do piso
VARANDA_GUARDA = 1.0   # altura da guarda ao longo da rampa, acima da rampa


def bloco_mundo(nome, x0, x1, z0, z1, h0, h1, espelho):
    """Caixa em coordenadas do mundo (x, z) e altura; com espelho, gira 180 graus."""
    if espelho:
        x0, x1, z0, z1 = -x1, -x0, -z1, -z0
    caixa(bm_de(nome), x0, x1, -z1, -z0, h0, h1)


def rampa_mundo(nome, x0, x1, zb, zt, hb, ht, espelho):
    """Bloco com o topo inclinado de (zb, hb) até (zt, ht); a base vai até PROF_BASE. Com espelho, gira 180 graus."""
    if espelho:
        x0, x1, zb, zt = -x1, -x0, -zb, -zt
    novos = caixa(bm_de(nome), x0, x1, -max(zb, zt), -min(zb, zt), PROF_BASE, max(hb, ht))
    for v in novos:
        if abs(v.co.z - max(hb, ht)) < 1e-6:
            t = min(1.0, max(0.0, (-v.co.y - zb) / (zt - zb)))
            v.co.z = hb + (ht - hb) * t


for espelho in (False, True):
    # piso (laje de 1 m) e quatro pilares nos cantos, do chão até a laje
    bloco_mundo("varanda", -48.0, -34.0, -14.0, 8.0, VARANDA_ALT - 1.0, VARANDA_ALT, espelho)
    for x0, z0 in [(-47.0, -13.0), (-36.0, -13.0), (-36.0, 6.0), (-47.0, 6.0)]:
        bloco_mundo("varanda", x0, x0 + 1.0, z0, z0 + 1.0, 0.0, VARANDA_ALT - 1.0, espelho)
    # rampa perto da base (sobe 7 m em 14 m, de z 22 até z 8) e as guardas dos dois lados. A rampa A fica em
    # x -42 a -38: a prateleira de armas da Base A (x -46,95 a -46,05, z 24,7 a 27,3) não pode bloquear a entrada.
    rampa_mundo("varanda", -42.0, -38.0, 22.0, 8.0, 0.0, VARANDA_ALT, espelho)
    rampa_mundo("parede_concreto", -42.3, -42.0, 22.0, 8.0, VARANDA_GUARDA, VARANDA_ALT + VARANDA_GUARDA, espelho)
    rampa_mundo("parede_concreto", -38.0, -37.7, 22.0, 8.0, VARANDA_GUARDA, VARANDA_ALT + VARANDA_GUARDA, espelho)
    # paredes altas nas bordas; a entrada da rampa (x de -42 a -38, na borda sul) fica aberta
    topo = VARANDA_ALT + VARANDA_PAREDE
    bloco_mundo("parede_concreto", -48.0, -34.0, -14.0, -13.7, VARANDA_ALT, topo, espelho)    # norte
    # leste: deixa o vão z -4..4 aberto para a ponte (a ponte entra nesse vão)
    bloco_mundo("parede_concreto", -34.3, -34.0, -14.0, -4.0, VARANDA_ALT, topo, espelho)
    bloco_mundo("parede_concreto", -34.3, -34.0, 4.0, 8.0, VARANDA_ALT, topo, espelho)
    bloco_mundo("parede_concreto", -48.0, -47.7, -14.0, 8.0, VARANDA_ALT, topo, espelho)      # oeste
    bloco_mundo("parede_concreto", -47.7, -42.0, 7.7, 8.0, VARANDA_ALT, topo, espelho)        # sul, oeste da entrada
    bloco_mundo("parede_concreto", -38.0, -34.0, 7.7, 8.0, VARANDA_ALT, topo, espelho)        # sul, leste da entrada

# --- ponte: liga as duas varandas a 7 m, sobre o centro (passagens e praça), 8 m de largura (z -4 a 4).
# Nas laterais tem nichos e salas de emboscada, como os do túnel: bolsos para fora da ponte, com parede dos lados e
# do fundo, abertos para a ponte. Os pilares ficam nas bordas da passagem para não tapar o chão.
PONTE_X = (-34.5, 34.5)                 # entra 0,5 m em cada varanda, sem emenda
PONTE_Z = (-4.0, 4.0)
NICHOS_X = [-18.0, -6.0, 6.0, 18.0]    # centros dos nichos, nas duas laterais (vão de 2 m, 1,6 m para fora)
PILARES_PONTE_X = [-24.0, -8.0, 8.0, 24.0]
TOPO_PONTE = VARANDA_ALT + VARANDA_PAREDE


def parede_com_vaos(z0, z1, x0, x1, vaos, h0, h1):
    """Parede de x0 a x1 com vãos (xa, xb) sem parede; um bloco por trecho."""
    atual = x0
    for a, b in sorted(vaos):
        if a > atual:
            bloco_mundo("parede_concreto", atual, a, z0, z1, h0, h1, False)
        atual = b
    if atual < x1:
        bloco_mundo("parede_concreto", atual, x1, z0, z1, h0, h1, False)


def bolso(xc, meia, saida, sinal):
    """Bolso para fora da ponte, no lado sinal (+1 norte, -1 sul): piso de 6 a 7 m, parede dos dois lados e fundo."""
    z_in = PONTE_Z[1] if sinal > 0 else PONTE_Z[0]
    z_fora = z_in + sinal * saida
    zlo, zhi = min(z_in, z_fora), max(z_in, z_fora)
    bloco_mundo("varanda", xc - meia, xc + meia, zlo, zhi, VARANDA_ALT - 1.0, VARANDA_ALT, False)
    bloco_mundo("parede_concreto", xc - meia, xc - meia + 0.2, zlo, zhi, VARANDA_ALT, TOPO_PONTE, False)
    bloco_mundo("parede_concreto", xc + meia - 0.2, xc + meia, zlo, zhi, VARANDA_ALT, TOPO_PONTE, False)
    if sinal > 0:
        bloco_mundo("parede_concreto", xc - meia, xc + meia, z_fora - 0.2, z_fora, VARANDA_ALT, TOPO_PONTE, False)
    else:
        bloco_mundo("parede_concreto", xc - meia, xc + meia, z_fora, z_fora + 0.2, VARANDA_ALT, TOPO_PONTE, False)


# piso da ponte (laje de 1 m sob o piso) e pilares; as bordas têm um vão de 2 m por nicho e um de 8 m na sala
bloco_mundo("varanda", PONTE_X[0], PONTE_X[1], PONTE_Z[0], PONTE_Z[1], VARANDA_ALT - 1.0, VARANDA_ALT, False)
for x in PILARES_PONTE_X:
    for z in (-4.5, 3.5):
        bloco_mundo("varanda", x - 0.5, x + 0.5, z, z + 1.0, 0.0, VARANDA_ALT - 1.0, False)
VAOS_BORDA = [(x - 1.0, x + 1.0) for x in NICHOS_X] + [(-4.0, 4.0)]
for z0, z1 in [(3.7, 4.0), (-4.0, -3.7)]:
    parede_com_vaos(z0, z1, PONTE_X[0], PONTE_X[1], VAOS_BORDA, VARANDA_ALT, TOPO_PONTE)
for x in NICHOS_X:
    bolso(x, 1.2, 1.6, +1)
    bolso(x, 1.2, 1.6, -1)
bolso(0.0, 4.0, 4.0, +1)     # sala de emboscada, central, nas duas laterais
bolso(0.0, 4.0, 4.0, -1)

# --- paredes: uma caixa por célula; a altura e o material vêm da zona
for r in range(H):
    for c in range(W):
        if grade(c, r) != "#":
            continue
        z_ = zona(c, r)
        if z_ not in ALTURA:
            continue
        nome = NOME_PAREDE[z_]
        caixa_cel(nome, c, r, c, r, PROF_BASE, ALTURA[z_])
        if z_ == "E":
            # cornija no topo e faixa no meio, um pouco para fora da parede
            caixa_cel("enfeites", c, r, c, r, 3.25, 3.5, folga=0.1)
            caixa_cel("enfeites", c, r, c, r, 1.55, 1.75, folga=0.1)
        # pilastras de relevo (a cada 4 m) para o lado do chão
        if z_ == "E" and c % 2 == 0:
            lados = [(dc, dr) for dc, dr in ((1, 0), (-1, 0), (0, 1), (0, -1)) if grade(c + dc, r + dr) != "#"]
            if lados:
                dc, dr = lados[0]
                xc = -60.0 + TAM * c + TAM / 2.0
                zc = -50.0 + TAM * r + TAM / 2.0
                meia, prof = 0.3, 0.3
                if dc == 1:
                    x0, x1, z0, z1 = xc + 1.0, xc + 1.0 + prof, zc - meia, zc + meia
                elif dc == -1:
                    x0, x1, z0, z1 = xc - 1.0 - prof, xc - 1.0, zc - meia, zc + meia
                elif dr == 1:
                    x0, x1, z0, z1 = xc - meia, xc + meia, zc + 1.0, zc + 1.0 + prof
                else:
                    x0, x1, z0, z1 = xc - meia, xc + meia, zc - 1.0 - prof, zc - 1.0
                caixa(bm_de("enfeites"), x0, x1, -z1, -z0, 0.0, ALTURA["E"])

# --- verga das bocas do túnel (portal), por cima da passagem entre as paredes pretas
for r0, r1 in [(14, 15), (34, 35)]:
    caixa_cel("portal", 28, r0, 31, r1, PORTAL[0], PORTAL[1])

# --- pilares cilíndricos
for r in range(H):
    for c in range(W):
        if grade(c, r) == "p":
            x = -60.0 + TAM * c + TAM / 2.0
            z = -50.0 + TAM * r + TAM / 2.0
            cilindro(bm_de("pilares"), x, z, PILAR_RAIO, PILAR_ALT)

# --- objetos e exportação
for nome, bm in bms.items():
    para_objeto(nome, bm)
os.makedirs(os.path.dirname(os.path.abspath(SAIDA)), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=SAIDA, export_format="GLB", use_selection=False, export_apply=True)
print("EXPORTADO", SAIDA, "objetos:", sorted(o.name for o in bpy.data.objects))
