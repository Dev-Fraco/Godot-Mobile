"""Gera o mapa de pesos (splat) do chão: para cada ponto do mapa, quanto de cada textura de superfície.

Canais: R = grama, G = terra, B = concreto (também a rampa, a rocha do túnel e o teto), A = piso rachado.
A partir de zonas.txt (uma célula = 2 m), com borda suavizada por desfoque gaussiano, para o degradê.
Saída: assets/mapas/dust2/zonas_chao.png (2 px por metro; origem em x = -60, z = -50).
Rodar: python3 gera_splat.py
"""
import os

import numpy as np
from PIL import Image

PASTA = os.path.dirname(os.path.abspath(__file__))
SAIDA = os.path.join(PASTA, "..", "..", "assets", "mapas", "dust2", "zonas_chao.png")
PX_POR_M = 2
TAM = 2.0
SIGMA_M = 1.3        # largura do degradê, em metros (desvio padrão do desfoque)
# U (teto do túnel) e Q (rocha sob a praça) têm o concreto por cima
CANAL = {"G": 0, "D": 1, "C": 2, "V": 2, "Q": 2, "U": 2, "R": 3}

with open(os.path.join(PASTA, "zonas.txt")) as f:
    zonas = [l.rstrip("\n") for l in f if l.strip()]
H = len(zonas)
W = len(zonas[0])
LARG = int(round(W * TAM * PX_POR_M))
ALT = int(round(H * TAM * PX_POR_M))

pesos = np.zeros((ALT, LARG, 4), dtype=np.float32)
for py in range(ALT):
    r = min(H - 1, int(py / (TAM * PX_POR_M)))
    for px in range(LARG):
        c = min(W - 1, int(px / (TAM * PX_POR_M)))
        ch = zonas[r][c]
        if ch in CANAL:
            pesos[py, px, CANAL[ch]] = 1.0

# desfoque gaussiano separável (linha e coluna), só para as bordas entre materiais
raio = int(3 * SIGMA_M * PX_POR_M)
xs = np.arange(-raio, raio + 1, dtype=np.float32)
nucleo = np.exp(-(xs ** 2) / (2 * (SIGMA_M * PX_POR_M) ** 2))
nucleo /= nucleo.sum()
for canal in range(4):
    a = pesos[:, :, canal]
    a = np.apply_along_axis(lambda v: np.convolve(np.pad(v, raio, mode="edge"), nucleo, mode="valid"), 1, a)
    a = np.apply_along_axis(lambda v: np.convolve(np.pad(v, raio, mode="edge"), nucleo, mode="valid"), 0, a)
    pesos[:, :, canal] = a

# normaliza para somar 1 onde há algum material (fora do chão fica zero)
soma = pesos.sum(axis=2, keepdims=True)
pesos = np.where(soma > 1e-4, pesos / np.maximum(soma, 1e-4), 0.0)

os.makedirs(os.path.dirname(os.path.abspath(SAIDA)), exist_ok=True)
Image.fromarray((np.clip(pesos, 0.0, 1.0) * 255).astype(np.uint8), "RGBA").save(os.path.abspath(SAIDA))
print("SPLAT", os.path.abspath(SAIDA), LARG, "x", ALT)
