"""Constrói a geometria do mapa a partir de grade.txt e exporta um .glb para o Godot.

Rodar (Blender 4.x, sem janela):
  blender -b -P construir_glb.py -- <saida.glb>

Convenção: a grade (desenho.py) tem x = oeste->leste e z = norte->sul (z = -50 no norte).
No Blender, X = x da grade, Y = -z (para que o exportador glTF, que troca Y e Z, deixe o norte em -Z no Godot)
e Z = altura. Categorias (nomes dos objetos no .glb): piso_normal, piso_site_a, piso_site_b, paredes, caixas, pilares.
"""
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

TAM = 2.0          # metros por célula
ALT_PAREDE = 3.5
ALT_CAIXA = 1.2
ALT_PILAR = 3.5
CHAO_ESP = 0.2     # espessura do piso (topo em y = 0)
BISEL = 0.06       # chanfro das caixas e pilares (m)

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
SAIDA = ARGS[0] if ARGS else os.path.join(os.path.dirname(os.path.abspath(__file__)), "dust2.glb")
GRADE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "grade.txt")

with open(GRADE) as f:
    linhas = [l.rstrip("\n") for l in f if l.strip()]
H = len(linhas)
W = len(linhas[0])


def centro(c, r):
    x = -60.0 + TAM * c + TAM / 2.0
    z = -50.0 + TAM * r + TAM / 2.0
    return x, z


def ch(c, r):
    if 0 <= c < W and 0 <= r < H:
        return linhas[r][c]
    return "#"


PISO = set(".SFcp")       # células de chão comum (inclui spawns e itens sobre o chão)
SITES = {"a": "piso_site_a", "b": "piso_site_b"}


def caixa(bm, x0, x1, y0, y1, z0, z1):
    """Adiciona um bloco alinhado aos eixos (coordenadas do Blender)."""
    cubo = bmesh.ops.create_cube(bm, size=1.0)
    verts = cubo["verts"]
    escala = Matrix.Diagonal((x1 - x0, y1 - y0, z1 - z0, 1.0))
    mover = Matrix.Translation(Vector(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)))
    bmesh.ops.transform(bm, matrix=mover @ escala, verts=verts)
    novos = set(verts)
    return [e for e in bm.edges if e.verts[0] in novos and e.verts[1] in novos]


def para_objeto(nome, bm):
    me = bpy.data.meshes.new(nome)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(nome, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


# limpa a cena padrão
bpy.ops.wm.read_factory_settings(use_empty=True)

# --- pisos: faixas horizontais do mesmo tipo viram um bloco só
pisos = {"piso_normal": bmesh.new(), "piso_site_a": bmesh.new(), "piso_site_b": bmesh.new()}
for r in range(H):
    c = 0
    while c < W:
        tipo = ch(c, r)
        if tipo not in PISO and tipo not in SITES:
            c += 1
            continue
        nome = SITES.get(tipo, "piso_normal")
        c1 = c
        while c1 + 1 < W and (ch(c1 + 1, r) in SITES and SITES[ch(c1 + 1, r)] == nome or
                              (nome == "piso_normal" and ch(c1 + 1, r) in PISO)):
            c1 += 1
        xa, za = centro(c, r)
        xb, _ = centro(c1, r)
        # faixa de uma célula de altura no eixo do Blender: Y = -z
        x0, x1 = xa - TAM / 2, xb + TAM / 2
        y0, y1 = -(za + TAM / 2), -(za - TAM / 2)
        caixa(pisos[nome], x0, x1, y0, y1, -CHAO_ESP, 0.0)
        c = c1 + 1

for nome, bm in pisos.items():
    para_objeto(nome, bm)

# --- paredes: células '#' que encostam em chão; faixas horizontais viram blocos
bm_par = bmesh.new()
def e_chao(c, r):
    return ch(c, r) in PISO or ch(c, r) in SITES

for r in range(H):
    c = 0
    while c < W:
        if ch(c, r) != "#" or not any(e_chao(c + dc, r + dr) for dc, dr in ((1, 0), (-1, 0), (0, 1), (0, -1))):
            c += 1
            continue
        c1 = c
        while c1 + 1 < W and ch(c1 + 1, r) == "#" and any(e_chao(c1 + 1 + dc, r + dr) for dc, dr in ((1, 0), (-1, 0), (0, 1), (0, -1))):
            c1 += 1
        xa, za = centro(c, r)
        xb, _ = centro(c1, r)
        caixa(bm_par, xa - TAM / 2, xb + TAM / 2, -(za + TAM / 2), -(za - TAM / 2), 0.0, ALT_PAREDE)
        c = c1 + 1
para_objeto("paredes", bm_par)

# --- caixas e pilares: cada um com chanfro nas arestas
def bloco_chanfrado(bm, c, r, altura):
    x, z = centro(c, r)
    arestas = caixa(bm, x - TAM / 2 + 0.05, x + TAM / 2 - 0.05, -(z + TAM / 2) + 0.05, -(z - TAM / 2) - 0.05, 0.0, altura)
    # só as arestas deste bloco: chanfrar o bmesh inteiro a cada caixa faz a malha crescer sem parar
    bmesh.ops.bevel(bm, geom=arestas, offset=BISEL, offset_type="OFFSET", segments=2, affect="EDGES")


bm_cx = bmesh.new()
bm_pl = bmesh.new()
for r in range(H):
    for c in range(W):
        if ch(c, r) == "c":
            bloco_chanfrado(bm_cx, c, r, ALT_CAIXA)
        elif ch(c, r) == "p":
            bloco_chanfrado(bm_pl, c, r, ALT_PILAR)
para_objeto("caixas", bm_cx)
para_objeto("pilares", bm_pl)

# --- exporta
os.makedirs(os.path.dirname(os.path.abspath(SAIDA)), exist_ok=True)
bpy.ops.export_scene.gltf(filepath=SAIDA, export_format="GLB", use_selection=False, export_apply=True)
print("EXPORTADO", SAIDA, "objetos:", [o.name for o in bpy.data.objects])
