---
name: sem-limites-godot-developer
description: Desenvolvedor especialista em Godot 4.6 (GDScript) para o jogo mobile Sem Limites (battle royale, terceira pessoa, Android). Use ao programar, testar, depurar ou revisar qualquer parte deste projeto: física, câmera touch, animação, personagem, armas, combate, HUD, multiplayer, otimização e testes.
---

# Sem Limites — desenvolvedor Godot 4.6

Leia `CLAUDE.md` na raiz antes de mudar qualquer coisa. Este arquivo traz o conhecimento técnico do projeto.

## Mapa do projeto

| Área | Arquivo (`scripts/`) | Observação |
|---|---|---|
| Cena principal | `scenes/main.tscn` + `main.gd` | campo de treino: chão, muros, cobertura, bot parado (`Dummy`), jogador e HUD |
| Jogador | `player.gd` (+ `player.tscn`) | movimento, postura, tiro, armas, kit, muralha, `on_button` |
| Câmera | `camera_rig.gd` | ombro direito (SpringArm3D), olhadinha (freelook), inclinação -70° a +75° |
| Personagem | `anim_character.gd`, `humanoid.gd` | modelo Superhero (CC0) com clipes UAL1; `muzzle_position()` na arma |
| Bot parado | `dummy.gd` | `Target` com o boneco do jogador; só recebe tiro |
| Alvos | `target.gd`, `enemy.gd`, `ally.gd` | `Target` tem hitboxes por região; `Enemy` atira; `Ally` é colega (fora da cena atual) |
| Muralha | `muralha.gd` | U com janela; janela fecha/abre com duas folhas; prévia em `player.gd` |
| Gel | `gel_wall.gd` | parede de gel antiga; sem uso no fluxo atual |
| Rastro | `tracer.gd` | traço da bala, some em 0,09 s |
| HUD | `hud.gd` | `BUTTONS` (id, x, y, raio, rótulo) em frações; layout em `hud_layout_v2.cfg` |
| Configurações | `settings.gd`, `settings_menu.gd` | sensibilidade, FPS, sombras |
| Pickups | `pickup.gd` | capacete e colete (camada 32) |
| Config. de arma | `weapon_config.gd`, `resources/*.tres`, `posture_config.gd` | dados de arma e postura |

## Física e colisão

Camadas de colisão (use os números, não nomes soltos):

- **1** — ambiente (chão, muros, coberturas).
- **2** — jogador.
- **4** — hitbox de torso/membros (`TORSO_LAYER`).
- **8** — hitbox de cabeça (`HEAD_LAYER`).
- **16** — muralha e gel (`has_meta("muralha")` ou `has_meta("gel")` bloqueiam o tiro).
- **32** — pickups.

Regras:
- Tiro: `PhysicsRayQueryParameters3D` com máscara `1 | 4 | 8 | 16`, excluindo o próprio corpo. Quem bate tem `meta("target")` e `meta("region")`.
- Checagem de lugar livre da muralha: `PhysicsShapeQueryParameters3D.intersect_shape` com máscara `1 | 2 | 16`.
- `CharacterBody3D` do jogador: a cápsula é só colisão; o corpo visível é o `AnimCharacter`.

## Câmera mobile

- Ombro direito: a câmera fica à direita e atrás (teste em `smoke_test.gd`). Não mude isso sem pedido.
- Arrasto à direita da tela gira a câmera; o botão de atirar com arrasto também gira (`on_fire_drag`).
- Travamento magnético no torso: cone de 2,5°, atrito para o arrasto para cima.
- Sensibilidade vem de `Settings` (escala `deg_per_px`).

## Animação e personagem

- `AnimCharacter` monta um `AnimationTree` por código: `stand` (blend de velocidade), `crouch`, `air`, `down`, camada de mira com filtro de ossos superiores (`UPPER_BONES`).
- Clipes vêm de `assets/animations/UAL1.glb` (Universal Animation Library 1, CC0, sem root motion, mesmo esqueleto do Superhero) e o nome `_Loop` é removido pelo importador (`_clip` aceita os dois).
- O modelo olha para +Z; o corpo do jogador olha para -Z (rotação Y de PI).
- Arma na mão: `BoneAttachment3D` em `hand_r`; a arma fica na frente do corpo (`_process`).

## Armas e combate

- `Player.weapons` é um array de `WeaponConfig`; `select_weapon(i)` troca e guarda a munição; `swap_weapon()` cicla.
- Dano: `weapon.damage` vezes o multiplicador da região (`torso_multiplier`, `head_multiplier`, `limb_multiplier`).
- Recarga: `start_reload()` (automática ao esvaziar o pente).
- Armadura: capacete reduz dano na cabeça, colete no corpo, até acabar a durabilidade (`take_damage`).

## Interface touchscreen (HUD)

- Posições e raios são frações da tela (altura para o raio). Qualquer resolução funciona.
- Um toque por botão (`_pointer_button[idx]`); analógico e arrasto de câmera separados.
- Botão sem arte: disco com rótulo. Com arte: `assets/hud/<id>.png` (sem arte, cai no disco).
- Ao mudar `BUTTONS`, rode `hud_touch_test.gd` e `tests/gut/test_layout_hud_gut.gd` (checa sobreposição no formato 2340x1080).
- Contagens (kit, munição) vêm do jogo; a arte não traz números.

## Multiplayer

Ainda não há rede. Quando for necessário: `MultiplayerSpawner` e `MultiplayerSynchronizer`, autoridade no servidor para tiro e dano, e o cliente só mostra. Não adicione rede sem pedido.

## Otimização Android

- Renderer `mobile`; sombras desligadas por padrão; FPS alvo 60.
- Nada de `new()` de material ou malha dentro de `_process` ou `_physics_process`. Crie uma vez e reutilize.
- Efeitos curtos (rastro, pop-up de dano) usam `create_timer` e `queue_free`.
- Para muita geometria repetida (grama, muros), prefira `MultiMesh`.
- Meça com `Performance.get_monitor(Performance.TIME_FPS)` numa captura com Xvfb antes e depois.

## Testes e depuração

Ferramentas MCP disponíveis (servidor `godot`, configurado em `.mcp.json`): `test_run` roda o GUT; `game_run` roda a cena; `game_scene_tree` lê a árvore em execução; `game_performance` mede FPS (headless, não é o celular); `game_screenshot` captura a tela; `script_check` valida GDScript. Com o editor aberto no projeto, também `scene_tree`, `node_get` e `node_set_properties`.

- Headless por cena: `godot --headless --path . -s res://tests/<nome>.gd` (saída com `OK`/`FALHA` e `TODOS OS TESTES PASSARAM`).
- GUT (`tests/gut/`): `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests/gut -ginclude_subdirs -gexit`.
- `shot_test.gd` precisa de tela: `xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-method gl_compatibility -s res://tests/shot_test.gd`.
- Erros comuns:
  - `Could not find type "X"`: rode `godot --headless --path . --import` (cache de `class_name`).
  - `Parameter "m" is null` / `mesh_get_surface_count`: ruído do renderer headless; ignore.
  - Teste que deixa arquivo de layout (`user://hud_layout_v2.cfg`): apague antes de rodar o teste do HUD.
- Prefira testes que comparam estado (posição, munição, flags), não pixels.

## Checklist antes de entregar

1. `--import` sem `SCRIPT ERROR`.
2. Todos os testes headless e GUT passam.
3. Captura do HUD ou da cena conferida visualmente, quando a tela mudou.
4. Commit só na `teste/godot`, com as linhas de atribuição; sem PR sem pedido.
