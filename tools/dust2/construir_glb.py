"""Constrói a geometria do mapa a partir de grade.txt e zonas.txt e exporta um .glb para o Godot.

Rodar (Blender 4.x, sem janela):
  blender -b -P construir_glb.py -- <saida.glb>

Convenção: x = oeste->leste; no Blender, X = x, Y = -z (o exportador glTF troca Y e Z, então o norte fica em -Z no
Godot), Z = altura. Altura 0 = chão da superfície. O túnel fica abaixo: chão em -3,2 m, teto (terra) em -0,2 a 0.
Toda parede vai até -3,4 m: não há vão por baixo de paredes ao lado de rampas e do túnel (era o que fazia cair).

Objetos exportados (o nome vira o nó no Godot e define o material):
  chao (grama, terra, concreto, rachado e rampas), piso_subterraneo, teto_subterraneo, solo_subterraneo,
  parede_concreto (alta), parede_azulejo, parede_enfeitada, parede_tijolo, parede_baixa, enfeites (pilastras e
  cornijas), portal (verga das passagens), pilares (cilíndricos), parede_curva (barreira em arco na praça).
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
PROF_BASE = -3.4     # base de todas as paredes e das rampas (sem vão por baixo)
ALTURA = {"K": 4.0, "T": 3.5, "E": 3.5, "B": 3.0, "L": 1.2}
NOME_PAREDE = {"K": "parede_concreto", "T": "parede_azulejo", "E": "parede_enfeitada",
               "B": "parede_tijolo", "L": "parede_baixa"}
PILAR_RAIO = 0.9
PILAR_ALT = 3.5
BISEL = 0.0          # sem chanfro: o mapa usa paredes retas e pilares cilíndricos

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PASTA = os.path.dirname(os.path.abspath(__file__))
SAIDA = ARGS[0] if ARGS else os.path.join(PASTA, "dust2.glb")

with open(os.path.join(PASTA, "grade.txt")) as f:
    GRADE = [l.rstrip("\n") for l in f if l.strip()]
with open(os.path.join(PASTA, "zonas.txt")) as f:
    ZONAS = [l.rstrip("\n") for l in f if l.strip()]
H = len(GRADE)
W = len(GRADE[0])


def centro(c, r):
    """Centro da célula em metros (x, z)."""
    return -60.0 + TAM * c + TAM / 2.0, -50.0 + TAM * r + TAM / 2.0


def grade(c, r):
    return GRADE[r][c] if 0 <= c < W and 0 <= r < H else "#"


def zona(c, r):
    return ZONAS[r][c] if 0 <= c < W and 0 <= r < H else "#"


def superficie(c, r):
    """Célula por onde se anda na superfície (chão comum, site, spawn ou rampa)."""
    return grade(c, r) != "#" and zona(c, r) not in ("U", "S")


VIZ = ((1, 0), (-1, 0), (0, 1), (0, -1))


def caixa(bm, x0, x1, y0, y1, z0, z1):
    """Bloco alinhado aos eixos (coordenadas do Blender). Devolve os vértices novos."""
    cubo = bmesh.ops.create_cube(bm, size=1.0)
    verts = cubo["verts"]
    escala = Matrix.Diagonal((x1 - x0, y1 - y0, z1 - z0, 1.0))
    mover = Matrix.Translation(Vector(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)))
    bmesh.ops.transform(bm, matrix=mover @ escala, verts=verts)
    return list(verts)


def rampa(bm, x0, x1, y0, y1, subindo):
    """Rampa: bloco cuja face de cima é uma reta de y inicial a y final ao longo de x. Só mexe nos vértices novos."""
    antes = set(bm.verts)
    caixa(bm, x0, x1, y0, y1, PROF_BASE, 0.0)
    ini, fim = (PROF_TUNEL, 0.0) if subindo else (0.0, PROF_TUNEL)
    for v in bm.verts:
        if v not in antes and abs(v.co.z) < 1e-6:
            t = (v.co.x - x0) / (x1 - x0)
            v.co.z = ini + (fim - ini) * t


def arco(bm, cx, cy, raio, a0, a1, altura, espessura, n=28):
    """Parede em arco (coordenadas do Blender) de a0 a a1 graus, com espessura e altura."""
    ro, ri = raio + espessura / 2, raio - espessura / 2
    bo, bi, to, ti = [], [], [], []
    for i in range(n + 1):
        a = math.radians(a0 + (a1 - a0) * i / n)
        ux, uy = math.cos(a), math.sin(a)
        bo.append(bm.verts.new((cx + ro * ux, cy + ro * uy, 0.0)))
        bi.append(bm.verts.new((cx + ri * ux, cy + ri * uy, 0.0)))
        to.append(bm.verts.new((cx + ro * ux, cy + ro * uy, altura)))
        ti.append(bm.verts.new((cx + ri * ux, cy + ri * uy, altura)))
    for i in range(n):
        bm.faces.new((bo[i], bo[i + 1], to[i + 1], to[i]))
        bm.faces.new((bi[i], ti[i], ti[i + 1], bi[i + 1]))
        bm.faces.new((to[i], to[i + 1], ti[i + 1], ti[i]))
    bm.faces.new((bo[0], to[0], ti[0], bi[0]))
    bm.faces.new((bo[n], bi[n], ti[n], to[n]))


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


def faixa_x(c0, c1, r):
    """Limites em x (metros) de uma faixa de células na linha r, e o z do centro da linha."""
    xa = -60.0 + TAM * c0
    xb = -60.0 + TAM * (c1 + 1)
    _, z = centro(c0, r)
    return xa, xb, z


# --- chão da superfície (G, D, C, R) e rampas (V): uma malha só, o shader mistura as texturas
NOME_CHAO = {"G", "D", "C", "R"}
for r in range(H):
    c = 0
    while c < W:
        z_ = zona(c, r)
        if z_ not in NOME_CHAO or grade(c, r) == "#":
            c += 1
            continue
        c1 = c
        while c1 + 1 < W and zona(c1 + 1, r) == z_ and grade(c1 + 1, r) != "#":
            c1 += 1
        xa, xb, z = faixa_x(c, c1, r)
        caixa(bm_de("chao"), xa, xb, -(z + TAM / 2), -(z - TAM / 2), -CHAO_ESP, 0.0)
        c = c1 + 1

# --- piso do túnel (U) e teto de terra por cima dele
for r in range(H):
    c = 0
    while c < W:
        if zona(c, r) != "U" or grade(c, r) == "#":
            c += 1
            continue
        c1 = c
        while c1 + 1 < W and zona(c1 + 1, r) == "U" and grade(c1 + 1, r) != "#":
            c1 += 1
        xa, xb, z = faixa_x(c, c1, r)
        caixa(bm_de("piso_subterraneo"), xa, xb, -(z + TAM / 2), -(z - TAM / 2), PROF_BASE, PROF_TUNEL)
        caixa(bm_de("teto_subterraneo"), xa, xb, -(z + TAM / 2), -(z - TAM / 2), -0.2, 0.0)
        c = c1 + 1

# --- rampas (V) e a verga (portal) por cima da passagem
for r in range(H):
    c = 0
    while c < W:
        if zona(c, r) != "V":
            c += 1
            continue
        c1 = c
        while c1 + 1 < W and zona(c1 + 1, r) == "V":
            c1 += 1
        xa, xb, z = faixa_x(c, c1, r)
        subindo = zona(c - 1, r) == "U"
        rampa(bm_de("chao"), xa, xb, -(z + TAM / 2), -(z - TAM / 2), subindo)
        caixa(bm_de("portal"), xa, xb, -(z + TAM / 2), -(z - TAM / 2), 2.6, 3.5)
        c = c1 + 1

# --- paredes: células '#' que encostam em algo. Vão até PROF_BASE (ou o teto do túnel, se for terra subterrânea).
def altura_parede(c, r):
    tipo = zona(c, r)
    if tipo == "S":
        return None
    return ALTURA.get(tipo, ALTURA["K"])


def paredes_chave(c, r):
    """(nome do objeto, base, topo) da parede da célula (c, r), ou None se não é para construir."""
    if grade(c, r) != "#":
        return None
    if not any(grade(c + dc, r + dr) != "#" for dc, dr in VIZ):
        return None
    tipo = zona(c, r)
    if tipo == "S":
        if any(superficie(c + dc, r + dr) for dc, dr in VIZ):
            return ("solo_subterraneo", PROF_BASE, ALTURA["K"])
        return ("solo_subterraneo", PROF_TUNEL, 0.0)
    return (NOME_PAREDE.get(tipo, NOME_PAREDE["K"]), PROF_BASE, altura_parede(c, r))


for r in range(H):
    c = 0
    while c < W:
        chave = paredes_chave(c, r)
        if chave is None:
            c += 1
            continue
        c1 = c
        while c1 + 1 < W and paredes_chave(c1 + 1, r) == chave:
            c1 += 1
        nome, base, topo = chave
        xa, xb, z = faixa_x(c, c1, r)
        caixa(bm_de(nome), xa, xb, -(z + TAM / 2), -(z - TAM / 2), base, topo)
        if zona(c, r) == "E":
            # pilastras de relevo (a cada 4 m) para o lado do chão, e cornija e faixa no meio da parede
            caixa(bm_de("enfeites"), xa - 0.1, xb + 0.1, -(z + 1.15), -(z - 1.15), 3.25, 3.5)
            caixa(bm_de("enfeites"), xa - 0.1, xb + 0.1, -(z + 1.15), -(z - 1.15), 1.55, 1.75)
        c = c1 + 1

# pilastras isoladas das paredes enfeitadas: uma a cada 4 m, saindo para o lado com chão
for r in range(H):
    for c in range(W):
        if grade(c, r) != "#" or zona(c, r) != "E" or c % 2:
            continue
        lados = [(dc, dr) for dc, dr in VIZ if grade(c + dc, r + dr) != "#"]
        if not lados:
            continue
        dc, dr = lados[0]
        xc, zc = centro(c, r)
        espessura, meia = 0.3, 0.3
        if dc == 1:
            x0, x1, z0, z1 = xc + 1.0, xc + 1.0 + espessura, zc - meia, zc + meia
        elif dc == -1:
            x0, x1, z0, z1 = xc - 1.0 - espessura, xc - 1.0, zc - meia, zc + meia
        elif dr == 1:
            x0, x1, z0, z1 = xc - meia, xc + meia, zc + 1.0, zc + 1.0 + espessura
        else:
            x0, x1, z0, z1 = xc - meia, xc + meia, zc - 1.0 - espessura, zc - 1.0
        caixa(bm_de("enfeites"), x0, x1, -z1, -z0, 0.0, ALTURA["E"])

# --- pilares cilíndricos
for r in range(H):
    for c in range(W):
        if grade(c, r) == "p":
            x, z = centro(c, r)
            cilindro(bm_de("pilares"), x, z, PILAR_RAIO, PILAR_ALT)

# --- barreira em arco na praça central (muro curvo, em cima da praça)
arco(bm_de("parede_curva"), -10.0, 2.0, 3.5, 0.0, 180.0, 1.2, 0.5)

# --- objetos e exportação
for nome, bm in bms.items():
    para_objeto(nome, bm)
os.makedirs(os.path.dirname(os.path.abspath(SAIDA)), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=SAIDA, export_format="GLB", use_selection=False, export_apply=True)
print("EXPORTADO", SAIDA, "objetos:", sorted(o.name for o in bpy.data.objects))
