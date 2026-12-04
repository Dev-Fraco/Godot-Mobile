# Reduz os modelos CC0 (Poly Haven, 1K gltf) do gramado, das rochas e dos tocos, e exporta GLB com as texturas embutidas.
# Uso: blender -b --factory-startup -P tools/comboio_terreno/reduz_modelos.py -- <pasta_dos_gltf> <pasta_de_saida>
# Cada modelo é juntado numa malha só e reduzido ao alvo de triângulos (Decimate, colapso). Grama vira material opaco:
# as folhas são geometria, sem canal alfa. Ver assets/terreno_cc0/LICENCA.txt.
import os
import sys

import bpy

ORIGEM, SAIDA = sys.argv[sys.argv.index("--") + 1:][:2]
# (pasta do Poly Haven, nome de saída, alvo de triângulos, é grama)
ALVOS = [
    ("grass_medium_01", "grama_01", 600, True),
    ("grass_medium_02", "grama_02", 450, True),
    ("rock_07", "rocha_07", 1100, False),
    ("rock_09", "rocha_09", 1100, False),
    ("stone_01", "rocha_stone_01", 1400, False),
    ("tree_stump_01", "toco_01", 900, False),
]


def triangulos(objs):
    return sum(len(p.vertices) - 2 for o in objs for p in o.data.polygons)


for pasta, nome, alvo, grama in ALVOS:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(ORIGEM, pasta, pasta + "_1k.gltf"))
    malhas = [o for o in bpy.data.objects if o.type == 'MESH']
    antes = triangulos(malhas)
    bpy.ops.object.select_all(action='DESELECT')
    for o in malhas:
        o.select_set(True)
    bpy.context.view_layer.objects.active = malhas[0]
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if len(malhas) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    mod = obj.modifiers.new("reducao", 'DECIMATE')
    mod.decimate_type = 'COLLAPSE'
    mod.ratio = min(1.0, alvo / max(1, antes))
    bpy.ops.object.modifier_apply(modifier=mod.name)
    if grama:
        for mat in obj.data.materials:
            if mat is not None:
                mat.blend_method = 'OPAQUE'
    depois = triangulos([obj])
    destino = os.path.join(SAIDA, nome + "_cc0.glb")
    bpy.ops.export_scene.gltf(filepath=destino, export_format='GLB', use_selection=False)
    print("MODELO", nome, "triangulos %d -> %d" % (antes, depois), flush=True)
