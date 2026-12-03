# Relatório de equilíbrio do mapa 8x8 (Dust 2 próprio)

Gerado por `tools/dust2/analise_equilibrio.py` a partir de `grade.txt`, `zonas.txt` e `dust2_dados.gd`.
Este relatório só mede o layout atual. Nenhum dado do mapa foi alterado.

## Premissas

- Grade de 60 x 50 células de 2 m. Caminhada 4 m/s, corrida 7 m/s.
- **Spawns = bases.** Base A e Base B são, ao mesmo tempo, o ponto de renascer e os sites A e B.
  Por isso a distância de cada spawn ao seu próprio site é zero. Este relatório mede a Base A e a Base B
  uma em relação à outra e em relação à Praça Central e ao túnel. Ver a seção de recomendações.
- Visão útil: 20 m. Cobertura: obstáculo a até 6 m. Gargalo: célula que, se removida, desconecta A de B na superfície.

## 1. Distâncias e tempo

| Trajeto | Distância (m) | Caminhando (s) | Correndo (s) |
|---|---:|---:|---:|
| Base A -> Base B (superfície) | 85.7 | 21.4 | 12.2 |
| Base A -> Praça Central | 14.0 | 3.5 | 2.0 |
| Base B -> Praça Central | 14.0 | 3.5 | 2.0 |
| Base A -> centro do túnel | 52.8 | 13.2 | 7.5 |
| Base B -> centro do túnel | 54.0 | 13.5 | 7.7 |

Trajeto mais curto A->B: só na superfície.
Simetria da grade: 0 células de terreno e 0 de zona diferem da cópia girada 180 graus.

## 2. Rotas

- Rotas independentes entre as bases (sem célula em comum): **16**.
- Rotas principais (custo até 15% acima do mais curto): **6**.
- Rotas alternativas (custo de 15% a 60% acima do mais curto): **10**.
- A superfície liga as bases sem usar o túnel: **sim**.

## 3. Corredores estreitos, becos e cruzamentos

- Células de passagem de até 4 m de largura: **18**, em **2** passagens com 3 ou mais células.
  - 4 células perto de Entrada Norte do Túnel (ex.: célula 29,14).
  - 4 células perto de Entrada Sul do Túnel (ex.: célula 29,35).
- Becos sem saída (célula com uma única vizinha livre): **0**.
- Cruzamentos dentro de passagens estreitas: **16**.
  (Cruzamentos em praça aberta não entram aqui: em área aberta toda célula tem 4 vizinhas.)

## 4. Visão e cobertura

- Células de superfície que enxergam 95% ou mais do máximo de visão (vantagem de visão): **90**.
  - Praça Central: 90 células.
- Células sem cobertura a 6 m (campo aberto): **498** de 1796 (28%).
  - Praça Central: 156 células expostas.
  - Corredor Norte: 59 células expostas.
  - Corredor Sul: 59 células expostas.
  - Praça Norte: 46 células expostas.
  - Praça Sul: 46 células expostas.
  - Canto Noroeste: 23 células expostas.
  - Canto Sudeste: 23 células expostas.
  - Corredor Oeste: 22 células expostas.

## 5. Gargalos

- Células do caminho A->B que, se bloqueadas, cortam a ligação na superfície: **0**.
  - Nenhum: há pelo menos duas rotas disjuntas entre as bases.

## 6. Pontos de atenção (pelos números acima)

- Rotas independentes: 16. Abaixo de 3, uma bomba de rota (um jogador bloqueando um corredor) corta o acesso inteiro.
- Becos: 0. Becos dão vantagem a quem está dentro, porque a saída é uma só.
- Exposição: 28% da superfície sem cobertura num raio de 6 m.

