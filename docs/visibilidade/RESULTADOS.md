# Câmera com perspectiva comprimida e visibilidade de inimigos (experimento)

Status: **experimento**. A câmera principal do jogo **não foi alterada**. O valor padrão de `CameraRig.arm_length` (3,2 m) e o FOV (70) continuam os mesmos.

## 1. Auditoria (antes de qualquer mudança)

| Item | Estado atual |
|---|---|
| Câmera | `Camera3D` criada em `CameraRig.setup()`, dentro de um `SpringArm3D` (ombro direito, deslocamento 0,55 m) |
| FOV | 70° vertical (`fov_target`); a mira reduz para 62°, 40°, 22° e 12° (`Player.SIGHT_FOV`) |
| Distância | braço de 3,2 m atrás do jogador, a 1,5 m de altura (`CameraRig.HEIGHT`) |
| Movimento e rotação | `CameraRig.yaw` e `pitch` (limites -70° e +75°), olhadinha (`freelook`), `look_offset` |
| Renderização do jogador | `AnimCharacter` (modelo articulado) visível; a cápsula de colisão é invisível |
| LOD e culling | nenhum LOD configurado; só o culling de frustum padrão do Godot (sem `visibility_range`, sem oclusão). Sombras desligadas por padrão |
| Hitboxes | jogador: cápsula de 0,35 m de raio (`CollisionShape3D`). Alvos e bot: caixas em `Target`, em posições fixas (torso, membros e cabeça), **independentes do modelo visual** |
| Multiplayer | **não existe**: nenhuma rede, nenhum `rpc` nem `MultiplayerSynchronizer`. Não há transformes replicados a preservar |

Consequência para este experimento: escalar o modelo visual **não mexe em nenhuma colisão**, mas cria diferença entre o corpo visível e o hitbox (medida na seção 4).

## 2. Câmera comprimida

Mantém a altura do jogador na tela e aproxima o resto (matemática em `scripts/enemy_visibility.gd`):

- FOV 30° e braço a 8,36 m. Com a mesma altura do jogador (292 px a 720p), o alvo a 100 m passa de 9 px para 23 px.
- Projeção continua em perspectiva. A ortográfica só aparece como referência.
- Movimento e rotação não mudaram. O braço continua sendo encurtado por colisão com paredes.
- Pendente: a mira (FOV 62/40/22/12) ainda não foi recalculada para a câmera comprimida (`EnemyVisibility.compressed_fov` já faz isso).

## 3. Visibilidade com ampliação adaptativa

`scripts/visual_boost.gd` (`VisualBoost`) aumenta só o ramo `Visual` do personagem, com pivô nos pés, até a altura mínima de 4% da tela. Regras:

- Não toca no `CharacterBody3D`, nos hitboxes nem no servidor (não há servidor).
- Só amplia com linha de visão livre até o personagem (ray contra ambiente e muralha). Quem está atrás de parede **não é ampliado**.
- Nunca reduz (mínimo 1x) e tem teto de 2x.

## 4. Medições (altura visível em pixels, tela 1280×720, FOV vertical)

Medição por silhueta: cada personagem recebe uma cor sólida única (sem sombreamento) e conta-se os pixels dessa cor. Na passada de medição o jogador é escondido, porque o corpo largo dele cobre os alvos de 40 m em diante na câmera atual.

| alvo | câmera atual (px) | comprimida 30° (px) | adaptativa (px) | escala | hitbox adaptativa (px) |
|---|---|---|---|---|---|
| 10 m | 71 | 134 | 134 | 1,00 | 131,7 |
| 20 m | 40 | 86 | 86 | 1,00 | 85,3 |
| 40 m | 22 | 50 | 50 | 1,00 | 50,0 |
| 60 m | 14 | 36 | 36 | 1,00 | 35,4 |
| 80 m | 11 | 28 | 29 | 1,07 | 27,4 |
| 100 m | 7 | 23 | 29 | 1,30 | 22,3 |

- Jogador (0 m): 292 px nas duas câmeras (mesmo enquadramento).
- Ortográfica (referência): 292 px em todas as distâncias, por definição (sem perspectiva).
- Medição geométrica (projeção dos pontos da altura) e silhueta diferem em até 2 px.

### Oclusão atrás de muro (muro a 35 m, altura 1,6 m, adaptativa)

| alvo | px visíveis | escala |
|---|---|---|
| 40 m | 5 | 1,00 |
| 60 m | 3 | 1,00 |
| 80 m | 2 | 1,00 |
| 100 m | 1 | 1,00 |

Atrás do muro só aparece a faixa acima dele, e ninguém é ampliado. A câmera não enxerga alvos através de paredes.

## 5. Inconsistência da ampliação (por que não vai para produção)

A 100 m, o corpo visível tem 29,4 px e o hitbox tem 22,3 px: diferença de **1,3×**. Isso significa que a parte visível acima da cabeça do hitbox (cerca de 0,5 m) não registra tiro, e um tiro no contorno visível pode passar. Para colocar a ampliação em produção, o hitbox precisaria acompanhar a escala. Isso altera a colisão, o que não foi autorizado. Por isso a ampliação fica como experimento.

## 6. Recomendação

1. **Perspectiva comprimida (FOV 30°, braço 8,36 m)** é a candidata para a câmera principal. Dá 2,4× mais altura aos alvos de 80–100 m, preserva o enquadramento do jogador e não cria inconsistência com os hitboxes. Falta:
   - recalcular a mira com `EnemyVisibility.compressed_fov`;
   - testar a sensação de jogo no celular (campo de visão estreito muda a percepção de movimento lateral);
   - conferir colisão do braço em corredores estreitos.
2. **Ampliação adaptativa**: não usar em produção enquanto o hitbox não acompanhar a escala.
3. **Ortográfica**: só referência.

Ainda não alterei a câmera principal. Para ativar o perfil, basta usar `CameraRig.arm_length = EnemyVisibility.compressed_arm(30.0)` e `fov_target = 30.0`.

## 7. Arquivos

- `scripts/enemy_visibility.gd`: matemática (distância, FOV, altura em pixels, escala mínima, linha de visão).
- `scripts/visual_boost.gd`: componente de ampliação visual.
- `scripts/camera_rig.gd`: `arm_length` configurável (padrão inalterado).
- `tests/visual/cena_visibilidade.gd`: cena de teste (`--config=atual|comprimida|comprimida20|ortografica|adaptativa`, `--parede=1`).
- `tests/gut/test_visibilidade_gut.gd`: testes automatizados (23 testes no GUT, com os demais).
- Imagens: `comparacao_4_configs.png` e `zoom_horizonte_4_configs.png`.

## Limitações

- Medições em renderer de software (Xvfb). A altura em pixels depende só da geometria e do FOV, então vale para qualquer tela; a resolução de 720p foi usada como referência.
- Não foi testado em aparelho nem com o HUD sobre a cena.
- O jogador esconde alvos de longe na câmera atual (corpo largo): isso acontece também no jogo e não é resolvido pela câmera comprimida sozinha.
