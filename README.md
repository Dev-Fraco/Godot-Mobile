# Protótipo tático em Godot 4.6

Protótipo de terceira pessoa para testes no celular. Escrito do zero, sem ativos proprietários.

## Estado atual (primeira entrega)

Feito:
- Jogador (`scripts/player.gd`): movimento relativo à câmera, corrida (pelo joystick acima do limiar ou pelo botão), pular, agachar (cápsula ~35% menor), deitar, kit médico (5 s parado, +75 HP), EP que vira HP, recarga automática ao esvaziar o pente.
- Câmera (`scripts/camera_rig.gd`): ombro direito (SpringArm3D), olhadinha (olho: gira livremente e volta ao corpo ao soltar), limite de inclinação de -70° a +75°.
- Mira: tiro pelo centro da câmera; travamento magnético no torso num cone de 2,5°; o arrasto para cima é retido (atrito) e só sobe até a cabeça com arrasto rápido.
- Modos de precisão em `Settings.precision_mode`: 0 Padrão, 1 Preciso na mira, 2 Controle total.
- Parede de gel (`scripts/gel_wall.gd`): até 3 ativas, durabilidade e tempo limite.
- Alvos (`scripts/target.gd`): cabeça e corpo em camadas separadas (`hitbox_head`, `hitbox_body`), dano por região (cabeça 2,5x, torso 1x, membros 0,75x), números de dano em vermelho (cabeça) e amarelo (corpo). Alvos parados e em patrulha.
- HUD tátil (`scripts/hud.gd`): analógico, botões com vários toques, área de arrasto para a câmera.
- Configurações (`scripts/settings.gd`, `scripts/settings_menu.gd`): 60 FPS, sombras desligadas por padrão, sensibilidades 0 a 200 (base 180, 170, 155, 145, 95 e 130), modo de precisão da mira e botão de sombras.
- Editor do HUD: botão CONFIG (canto superior direito) → EDITAR HUD. Arraste cada controle (inclusive o analógico), ajuste tamanho e opacidade e toque em SALVAR. O layout fica em `user://hud_layout.cfg`.

Pendente (próximas etapas):
- Personagem: articulado por código (`scripts/humanoid.gd`), feito de caixas e esferas originais. Pernas e tronco/braços em camadas separadas: andar, correr, pular (pernas para trás), agachar, deitar e mira (braços à frente, cano para cima na corrida). O jogador usa o modelo Superhero (CC0) com clipes da Universal Animation Library (CC0) em `AnimationTree` (`scripts/anim_character.gd`).
- Minimapa, lista de esquadrão e nocaute.
- Parede de gel curva (hoje é plana).

## Como gerar o APK (pelo GitHub)

Cada push na branch `teste/godot` dispara o workflow `APK Godot`. O APK sai em **Actions > (execução) > Artifacts > apk-prototipo**. Baixe no celular e instale (é preciso permitir instalação de fontes desconhecidas).

O APK é de depuração, assinado com a chave de debug gerada no próprio workflow. Não há chave de loja aqui.

## Testes

No computador, com o Godot 4.6:
- `godot --headless --path . -s res://tests/smoke_test.gd` roda a checagem de câmera, tiro, parede de gel e agachar.
- `godot --headless --path . -s res://tests/settings_test.gd` roda a checagem das configurações e do layout do HUD.
- `godot --headless --path . -s res://tests/pickup_test.gd` checa os pickups de capacete e colete (troca, espera de respawn).
- `godot --headless --path . -s res://tests/ally_test.gd` checa o aliado: ponto de seguir, escolha de alvo, tiro com intervalo, visão bloqueada por parede e seguir o jogador.
- `godot --headless --path . -s res://tests/enemy_test.gd` checa o inimigo que revida: atraso inicial, intervalo entre tiros, visão bloqueada, alcance, abatido e armadura.
- `godot --headless --path . -s res://tests/character_test.gd` checa os modelos Superhero (CC0): carregam com esqueleto e malhas. Ainda sem animações: o glTF enviado não tem clipes.
- `godot --headless --path . -s res://tests/anim_test.gd` checa o personagem animado: clipes da Universal Animation Library (CC0), estados parado, correndo, agachado, no ar e caído, e a camada de mira só na parte de cima.
- `godot --headless --path . -s res://tests/hud_touch_test.gd` toca em cada um dos 13 botões do HUD no tamanho de celular e confere o efeito no jogador.
- Mirar: o botão MIRAR liga a mira; depois de 0,1 s a câmera vai para a primeira pessoa e a mira aparece, com só MIRAR, ATIRAR e o analógico na tela. Soltar volta para a terceira pessoa. CORRER liga e desliga a cada toque.
- `xvfb-run -a godot --path . --rendering-method gl_compatibility -s res://tests/shot_test.gd` salva capturas do personagem parado, correndo, pulando e agachado.

## Regras do repositório

- Não commite chaves de assinatura (`*.keystore`, `*.jks`); o `.gitignore` já bloqueia.
- `export_presets.cfg` não tem senhas; a chave de debug fica no workflow.

- Troca rápida: rifle e pistola de treino, cada uma com o próprio pente e reserva.
