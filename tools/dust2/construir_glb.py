"""Constrói a geometria do mapa a partir de grade.txt e zonas.txt e exporta um .glb para o Godot.

Rodar (Blender 4.x, sem janela):
  blender -b -P construir_glb.py -- <saida.glb>

Convenção: x = oeste->leste; no Blender, X = x, Y = -z (o exportador glTF troca Y e Z, então o norte fica em -Z no
Godot), Z = altura. Altura 0 = chão da superfície. O túnel fica abaixo: chão em -3,2 m, teto (terra) em -0,2 a 0.

Objetos exportados (o nome vira o nome do nó no Godot e define o material):
  chao (grama, terra, concreto, rachado e rampas), piso_subterraneo,
  parede_azulejo, parede_concreto, parede_enfeitada, enfeites, solo_subterraneo, teto_subterraneo,
  caixas, pilares
"""
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

TAM = 2.0            # metros por célula
ALT_PAREDE = 3.5
ALT_CAIXA = 1.2
ALT_PILAR = 3.5
CHAO_ESP = 0.2       # espessura do piso da superfície (topo em y = 0)
PROF_TUNEL = -3.2    # chão do túnel
PROF_BASE = -3.4     # base do chão do túnel e das rampas
BISEL = 0.06         # chanfro das caixas e pilares (m)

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
    return -60.0 + TAM * c + TAM / 2.0, -50.0 + TAM * r + TAM / 2.0


def grade(c, r):
    return GRADE[r][c] if 0 <= c < W and 0 <= r < H else "#"


def zona(c, r):
    return ZONAS[r][c] if 0 <= c < W and 0 <= r < H else "#"


def superficie(c, r):
    """Célula por onde se anda na superfície (chão comum, site, spawn, rampa ou túnel-aberto)."""
    return grade(c, r) != "#" and zona(c, r) not in ("U", "S")


VIZ = ((1, 0), (-1, 0), (0, 1), (0, -1))

# ---------------------------------------------------------------------------------------------
# primitivas

def caixa(bm, x0, x1, y0, y1, z0, z1):
    """Bloco alinhado aos eixos. Devolve as arestas dele (para o chanfro)."""
    cubo = bmesh.ops.create_cube(bm, size=1.0)
    verts = cubo["verts"]
    escala = Matrix.Diagonal((x1 - x0, y1 - y0, z1 - z0, 1.0))
    mover = Matrix.Translation(Vector(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)))
    bmesh.ops.transform(bm, matrix=mover @ escala, verts=verts)
    novos = set(verts)
    return [e for e in bm.edges if e.verts[0] in novos and e.verts[1] in novos]


def rampa(bm, x0, x1, y0, y1, subindo, z0, z1):
    """Rampa: bloco cuja face de cima é uma reta de y_inicial até y_final ao longo de x (em Y do Blender)."""
    antes = set(bm.verts)
    caixa(bm, x0, x1, y0, y1, PROF_BASE, 0.0)
    # só os vértices desta rampa: a face de cima fica em z = 0 e ganha a inclinação
    ini, fim = (PROF_TUNEL, 0.0) if subindo else (0.0, PROF_TUNEL)
    for v in bm.verts:
        if v not in antes and abs(v.co.z) < 1e-6:
            t = (v.co.x - x0) / (x1 - x0)
            v.co.z = ini + (fim - ini) * t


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


def chanfrado(bm, c, r, altura):
    x, z = centro(c, r)
    arestas = caixa(bm, x - TAM / 2 + 0.05, x + TAM / 2 - 0.05, -(z + TAM / 2) + 0.05, -(z - TAM / 2) - 0.05, 0.0, altura)
    bmesh.ops.bevel(bm, geom=arestas, offset=BISEL, offset_type="OFFSET", segments=2, affect="EDGES")


def faixa_x(c0, c1, r):
    """Limites (x em metros, z do centro da linha) de uma faixa horizontal de células."""
    xa = -60.0 + TAM * c0
    xb = -60.0 + TAM * (c1 + 1)
    _, z = centro(c0, r)
    return xa, xb, z


bpy.ops.wm.read_factory_settings(use_empty=True)
bms = {}


def bm_de(nome):
    if nome not in bms:
        bms[nome] = bmesh.new()
    return bms[nome]


# --- pisos da superfície (G, D, C, R) e do túnel (U), por faixas do mesmo material
# o chão da superfície (grama, terra, concreto, rachado) é uma malha só: o shader mistura as texturas pelo mapa de pesos
NOME_PISO = {"G": "chao", "D": "chao", "C": "chao", "R": "chao", "U": "piso_subterraneo"}
for r in range(H):
    c = 0
    while c < W:
        z_ = zona(c, r)
        if z_ not in NOME_PISO or grade(c, r) == "#":
            c += 1
            continue
        c1 = c
        while c1 + 1 < W and zona(c1 + 1, r) == z_ and grade(c1 + 1, r) != "#":
            c1 += 1
        xa, xb, z = faixa_x(c, c1, r)
        if z_ == "U":
            caixa(bm_de(NOME_PISO[z_]), xa, xb, -(z + TAM / 2), -(z - TAM / 2), PROF_BASE, PROF_TUNEL)
        else:
            caixa(bm_de(NOME_PISO[z_]), xa, xb, -(z + TAM / 2), -(z - TAM / 2), -CHAO_ESP, 0.0)
        c = c1 + 1

# --- teto do túnel: terra por cima das células subterrâneas (topo na superfície)
for r in range(H):
    c = 0
    while c < W:
        if zona(c, r) != "U" or grade(c, r) == "#":
            c += 1
            continue
        c1 = c
        while c1 + 1 < W and zona(c1 + 1, r) == "U":
            c1 += 1
        xa, xb, z = faixa_x(c, c1, r)
        caixa(bm_de("teto_subterraneo"), xa, xb, -(z + TAM / 2), -(z - TAM / 2), -0.2, 0.0)
        c = c1 + 1

# --- rampas: cada faixa de células V; sobe se o vizinho à esquerda é túnel, senão desce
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
        rampa(bm_de("chao"), xa, xb, -(z + TAM / 2), -(z - TAM / 2), subindo, 0, 0)
        c = c1 + 1

# --- paredes: células '#' que encostam em algo. Acima da superfície (T, K, E) ou terra (S).
PAREDE_NOME = {"T": "parede_azulejo", "K": "parede_concreto", "E": "parede_enfeitada"}
for r in range(H):
    c = 0
    while c < W:
        if grade(c, r) != "#":
            c += 1
            continue
        tipo = zona(c, r)
        if tipo == "S":
            toca_superficie = any(superficie(c + dc, r + dr) for dc, dr in VIZ)
            y1 = ALT_PAREDE if toca_superficie else 0.0
            nome = "solo_subterraneo"
        elif tipo in PAREDE_NOME:
            if not any(grade(c + dc, r + dr) != "#" for dc, dr in VIZ):
                c += 1
                continue
            y1 = ALT_PAREDE
            nome = PAREDE_NOME[tipo]
        else:
            c += 1
            continue
        c1 = c
        while c1 + 1 < W and grade(c1 + 1, r) == "#" and zona(c1 + 1, r) == tipo:
            prox = c1 + 1
            if tipo == "S":
                if (any(superficie(prox + dc, r + dr) for dc, dr in VIZ)) != (y1 == ALT_PAREDE):
                    break
            elif not any(grade(prox + dc, r + dr) != "#" for dc, dr in VIZ):
                break
            c1 += 1
        xa, xb, z = faixa_x(c, c1, r)
        y0 = PROF_TUNEL if tipo == "S" else 0.0
        caixa(bm_de(nome), xa, xb, -(z + TAM / 2), -(z - TAM / 2), y0, y1)
        if tipo == "E":
            # enfeites: cornija no alto e faixa no meio, um pouco mais largas que a parede (saem para os dois lados)
            caixa(bm_de("enfeites"), xa - 0.1, xb + 0.1, -(z + 1.15), -(z - 1.15), 3.25, 3.5)
            caixa(bm_de("enfeites"), xa - 0.1, xb + 0.1, -(z + 1.15), -(z - 1.15), 1.55, 1.75)
        c = c1 + 1

# --- caixas e pilares com chanfro
for r in range(H):
    for c in range(W):
        if grade(c, r) == "c":
            chanfrado(bm_de("caixas"), c, r, ALT_CAIXA)
        elif grade(c, r) == "p":
            chanfrado(bm_de("pilares"), c, r, ALT_PILAR)

# --- objetos e exportação
for nome, bm in bms.items():
    para_objeto(nome, bm)
os.makedirs(os.path.dirname(os.path.abspath(SAIDA)), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=SAIDA, export_format="GLB", use_selection=False, export_apply=True)
print("EXPORTADO", SAIDA, "objetos:", sorted(o.name for o in bpy.data.objects))
