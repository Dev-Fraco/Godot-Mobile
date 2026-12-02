"""Desenha a grade do mapa (uma célula = 2 m) no estilo do Dust 2, com um layout próprio.

Legenda:
  #  parede (3,5 m)         .  chão            a  área do site A      b  área do site B
  S  spawn dos Terroristas  F  spawn dos Contra-Terroristas          c  caixa (1,2 m)   p  pilar (3,5 m)

Eixos: coluna = x (oeste -> leste), linha = z (norte -> sul). Célula (c, r) tem centro
x = -60 + 2c + 1 e z = -50 + 2r + 1 (metros).
Rodar: python3 desenho.py  -> grava grade.txt e imprime o desenho.
"""
W, H = 60, 50
g = [["#"] * W for _ in range(H)]


def pinta(c0, r0, c1, r1, ch="."):
    for r in range(r0, r1 + 1):
        for c in range(c0, c1 + 1):
            g[r][c] = ch


def pontos(lista, ch):
    for c, r in lista:
        g[r][c] = ch


# --- CT: sala dos Contra-Terroristas (nordeste) e o corredor que leva ao site A (norte)
pinta(38, 2, 56, 9)                 # sala CT
pinta(42, 2, 46, 3, "F")            # spawn CT
pinta(17, 2, 37, 3)                 # corredor norte: site A <-> sala CT
pinta(44, 10, 48, 19)               # corredor sul da sala CT -> meio

# --- Site A (noroeste) e as ligações dele
pinta(5, 2, 16, 13, "a")            # site A
pinta(16, 8, 18, 9)                 # ligação com o corredor curto
pinta(18, 4, 23, 16)                # corredor curto do A
pinta(8, 14, 12, 15)                # saída sul do site A (vai para a Long A)

# --- Long A: corredor longo do T até o A (oeste)
pinta(6, 14, 13, 40)
pinta(14, 20, 14, 27)               # ligação da Long A com o meio

# --- Meio: praça central, ligando A, CT e B
pinta(15, 20, 40, 27)
pinta(18, 17, 23, 19)               # ligação do corredor curto com o meio
pinta(41, 20, 50, 27)               # extensão leste do meio
pinta(44, 28, 48, 32)               # meio -> norte do site B

# --- Spawn T (sudoeste) e túneis do B (sul)
pinta(6, 41, 14, 47)
pontos([(8, 43), (10, 43), (12, 43), (8, 44), (10, 44), (12, 44)], "S")
pinta(15, 42, 30, 47)               # corredor sul (túneis)
pinta(28, 33, 34, 41)               # subida dos túneis
pinta(30, 32, 40, 40)               # sala dos túneis
pinta(41, 35, 42, 38)               # túnel -> site B

# --- Site B (sudeste)
pinta(43, 33, 56, 45, "b")

# --- Caixas e pilares (cobertura)
for c, r in [(7, 4), (13, 5), (9, 9), (14, 11),            # site A
             (46, 36), (52, 40), (49, 43), (45, 38),        # site B
             (22, 22), (27, 25), (34, 21), (33, 26),        # meio
             (8, 28), (11, 33), (7, 36),                    # Long A
             (33, 36), (37, 39),                            # túneis
             (41, 6), (52, 7), (47, 4),                     # sala CT
             (20, 8), (22, 13),                             # corredor curto
             (19, 44), (25, 46), (13, 46)]:                 # sul e spawn T
    g[r][c] = "c"
for c, r in [(30, 22), (30, 25), (44, 23), (50, 8)]:
    g[r][c] = "p"

with open("grade.txt", "w") as f:
    for row in g:
        f.write("".join(row) + "\n")

for r, row in enumerate(g):
    print("%2d %s" % (r, "".join(row)))
