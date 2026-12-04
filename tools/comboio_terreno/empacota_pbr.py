# Empacota os mapas PBR CC0 (Poly Haven, 1K) no formato do HTerrain, em WebP, para o terreno do Comboio Fantasma:
#   <slot>_albedo_altura.webp      RGB = diffuse, alfa = displacement (altura)
#   <slot>_normal_rugosidade.webp  RGB = normal OpenGL, alfa = roughness
# Saída: <saida>/512 e <saida>/1024 (o Médio usa 512; o Ultra, 1024). Ver assets/terreno_cc0/LICENCA.txt.
# Uso: python3 -I tools/comboio_terreno/empacota_pbr.py <pasta_dos_1k> <pasta_de_saida>
# Os 1K esperados têm o nome <material>_diff_1k.jpg, _nor_gl_1k.jpg, _rough_1k.jpg e _disp_1k.jpg.
import os
import sys

from PIL import Image

ORIGEM, SAIDA = sys.argv[1], sys.argv[2]
# slot do HTerrain (ordem dos pesos do splatmap) -> material do Poly Haven
SLOTS = [("grama", "aerial_grass_rock"), ("rocha", "rock_face_03"), ("terra", "brown_mud_02"), ("asfalto", "asphalt_02")]
TAMANHOS = [512, 1024]


def cinza(img):
    return img.convert("L")


for tam in TAMANHOS:
    pasta = os.path.join(SAIDA, str(tam))
    os.makedirs(pasta, exist_ok=True)
    for nome, mat in SLOTS:
        diff = Image.open(os.path.join(ORIGEM, f"{mat}_diff_1k.jpg")).convert("RGB")
        disp = cinza(Image.open(os.path.join(ORIGEM, f"{mat}_disp_1k.jpg")))
        nor = Image.open(os.path.join(ORIGEM, f"{mat}_nor_gl_1k.jpg")).convert("RGB")
        rough = cinza(Image.open(os.path.join(ORIGEM, f"{mat}_rough_1k.jpg")))
        if tam != diff.width:
            diff = diff.resize((tam, tam), Image.LANCZOS)
            disp = disp.resize((tam, tam), Image.LANCZOS)
            nor = nor.resize((tam, tam), Image.LANCZOS)
            rough = rough.resize((tam, tam), Image.LANCZOS)
        ab = diff.copy()
        ab.putalpha(disp)
        ab.save(os.path.join(pasta, f"{nome}_albedo_altura.webp"), "WEBP", quality=90, method=6, alpha_quality=100)
        nr = nor.copy()
        nr.putalpha(rough)
        nr.save(os.path.join(pasta, f"{nome}_normal_rugosidade.webp"), "WEBP", quality=90, method=6, alpha_quality=100)
        print(nome, tam, "ok")
