"""Desenha o mapa (uma célula = 2 m) no estilo do Dust 2, com layout próprio, e as zonas de material.

Arquivos gerados:
  grade.txt  geometria e objetos:  #  parede   .  chão   a  site A   b  site B   S  spawn T   F  spawn CT
                                   c  caixa   p  pilar
  zonas.txt  material de cada célula:
             chão:   G grama   D terra   C concreto   R piso rachado   U subterrâneo (chão do túnel)   V rampa
             parede: T azulejo   K concreto   E concreto com enfeites   S terra (parede do túnel, subterrânea)

Eixos: coluna = x (oeste -> leste), linha = z (norte -> sul). Célula (c, r): x = -60 + 2c + 1, z = -50 + 2r + 1.
Rodar: python3 desenho.py  -> grava grade.txt e zonas.txt e imprime os dois desenhos.
"""
W, H = 60, 50
g = [["#"] * W for _ in range(H)]
Z = [[None] * W for _ in range(H)]

# regiões subterrâneas e rampas (retângulos inclusivos: c0, r0, c1, r1)
SUBTERRANEO = [(16, 42, 30, 47), (28, 33, 34, 41), (30, 32, 38, 40)]
RAMPAS = [(12, 45, 15, 46), (39, 36, 42, 37)]


def pinta(c0, r0, c1, r1, ch="."):
    for r in range(r0, r1 + 1):
        for c in range(c0, c1 + 1):
            g[r][c] = ch


def pontos(lista, ch):
    for c, r in lista:
        g[r][c] = ch


def dentro(c, r, rects):
    return any(c0 <= c <= c1 and r0 <= r <= r1 for c0, r0, c1, r1 in rects)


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

# --- Spawn T (sudoeste) e túneis subterrâneos do B (sul)
pinta(6, 41, 14, 47)
pontos([(8, 43), (10, 43), (12, 43), (8, 44), (10, 44), (12, 44)], "S")
pinta(16, 42, 30, 47)               # corredor sul subterrâneo
pinta(28, 33, 34, 41)               # subida dos túneis (subterrânea)
pinta(30, 32, 38, 40)               # sala dos túneis (subterrânea)
pinta(12, 45, 15, 46)               # rampa do spawn T até o túnel
pinta(39, 36, 42, 37)               # rampa do túnel até o site B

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
             (19, 44), (25, 46), (10, 46)]:                 # sul e spawn T
    g[r][c] = "c"
for c, r in [(30, 22), (30, 25), (44, 23), (50, 8)]:
    g[r][c] = "p"


def chao(c, r):
    return 0 <= c < W and 0 <= r < H and g[r][c] != "#"


def parede_vizinha(c, r, pred):
    return any(0 <= c + dc < W and 0 <= r + dr < H and pred(c + dc, r + dr)
               for dc, dr in ((1, 0), (-1, 0), (0, 1), (0, -1)))


# --- zonas de material
for r in range(H):
    for c in range(W):
        if g[r][c] != "#":
            if dentro(c, r, SUBTERRANEO):
                Z[r][c] = "U"
            elif dentro(c, r, RAMPAS):
                Z[r][c] = "V"
            elif g[r][c] in "ab":
                Z[r][c] = "R"
            elif 6 <= c <= 14 and 41 <= r <= 47:
                Z[r][c] = "G"                       # grama no spawn T
            elif (6 <= c <= 13 and 14 <= r <= 40) or (18 <= c <= 23 and 4 <= r <= 16):
                Z[r][c] = "D"                       # terra na Long A e no corredor curto
            else:
                Z[r][c] = "C"                       # concreto no resto
for r in range(H):
    for c in range(W):
        if g[r][c] == "#":
            if parede_vizinha(c, r, lambda x, y: dentro(x, y, SUBTERRANEO)):
                Z[r][c] = "S"                       # terra do túnel
            elif parede_vizinha(c, r, lambda x, y: 38 <= x <= 56 and 2 <= y <= 9 and g[y][x] != "#"):
                Z[r][c] = "T"                       # azulejo nas paredes da sala CT
            elif parede_vizinha(c, r, lambda x, y: g[y][x] in "ab"):
                Z[r][c] = "E"                       # enfeites nas paredes dos sites
            else:
                Z[r][c] = "K"                       # concreto

with open("grade.txt", "w") as f:
    for row in g:
        f.write("".join(row) + "\n")
with open("zonas.txt", "w") as f:
    for row in Z:
        f.write("".join(z if z else "#" for z in row) + "\n")

for r in range(H):
    print("%2d %s   %s" % (r, "".join(g[r]), "".join(z if z else "#" for z in Z[r])))
