# Comboio Fantasma — 1. Auditoria do projeto

Data: 2026-12-03. Branch de trabalho: `teste/godot`. Ponto de partida: commit `344e278`.
Backup antes das mudanças grandes: tag local `backup/antes-comboio` apontando para `344e278` (não enviada ao remoto).

## 1.1 O que existe hoje

| Parte | Arquivo(s) | Situação |
|---|---|---|
| Lobby, com dois modos ativos | `scripts/lobby.gd` (233 linhas), `scenes/lobby.tscn` | Treinamento e 8X8 funcionam; os outros botões mostram "em breve". |
| Treinamento | `scripts/main.gd` (140), `scenes/main.tscn` | Campo plano com muros, um bot parado e o jogador. |
| 8X8 (Dust2) | `scripts/dust2.gd` (583, estende `main.gd`), `scripts/dust2_dados.gd` (323, gerado), `tools/dust2/` | Mapa de 120 x 100 m gerado por pipeline Python → Blender → `.glb`; colisão trimesh; companheiros e inimigos em posições fixas; minimapa; 15 000 lâminas de grama; processamento desligado além de 60 m (`LOD_M`). |
| Jogador | `scripts/player.gd` (1033), `CharacterBody3D` | Movimento, corrida, pulo/vault, agachar, deitar, armas, muralha, kit médico, inalador, EP, gel. Lê a entrada direto (`on_button`, `move_vec`) e simula o movimento no próprio cliente. |
| Personagem animado | `scripts/anim_character.gd` (369), `arma_mola.gd`, `torso_pitch.gd` | AnimationTree com UAL1; postura em pé, agachado e deitado. |
| Câmera | `scripts/camera_rig.gd` (127) | SpringArm3D; ombro e braço livres de parede; altura segue o boneco (inclusive no pulo e na queda). |
| HUD | `scripts/hud.gd` (964) | Desenho manual; layout editável; radar; minimapa; mira; botões. |
| Configurações | `scripts/settings.gd` (113, autoload `Settings`), `settings_menu.gd` (298) | Sensibilidade e HUD. **Não há nenhuma opção de qualidade gráfica.** |
| Alvos e aliados | `target.gd` (123), `enemy.gd` (80), `dummy.gd` (47), `ally.gd` (121) | `Target` tem `take_damage(dmg)` e hitboxes por região (corpo/cabeça). |
| Muralha | `scripts/muralha.gd` (326) | Parede destrutível de pedras e madeira; sinal `destruida`. |
| Coleta | `scripts/pickup.gd` (68) | `Area3D` com `try_take` e respawn. |
| Exportação | `export_presets.cfg`, `.github/workflows/apk.yml` | Preset 0 "Android", arm64-v8a, assinatura debug; CI gera APK em push para `teste/godot`. |
| Testes | `tests/` (99 arquivos), `tests/gut/` (GUT) | Testes headless em `SceneTree`. Última rodada completa: `scratchpad/regressao_completa.txt`. |

Renderer `mobile`, Godot 4.6, física 3D padrão do Godot (sem Jolt). Camadas de física: 1 ambiente, 2 jogador, 3 hitbox do corpo, 4 hitbox da cabeça, 5 parede de gel, 6 coletáveis.

## 1.2 O que NÃO existe (verificado por busca no código)

- **Rede e multiplayer:** nenhuma ocorrência de `multiplayer`, `ENetMultiplayerPeer` ou `rpc(` em `scripts/` e `scenes/`. O jogo é 100% local.
- **Veículo, componentes, ignição, explosão, peças ejetadas, reparo.**
- **Drone FPV.**
- **Regras de partida:** equipes, pontuação, vitória por extração, tempo limite.
- **Tiers de qualidade** (Baixo / Médio / Alto / Ultra).
- **Terreno com relevo:** o mapa atual é plano (ou um plano de 120 x 100 m com muros).

## 1.3 O que pode ser reaproveitado

| Sistema existente | Como serve ao novo modo | Cuidado |
|---|---|---|
| `Target` (dano por região) | Modelo de dano de pessoas e de peças que levam dano. | Veículo tem zonas próprias; não forçar o `Target` a ser veículo. |
| `Muralha` (`take_damage`, sinal `destruida`) | Padrão para peças destrutíveis e para avisar o restante do jogo. | Não reutilizar a classe; copiar o padrão de sinal. |
| `Pickup` (`try_take`) | Padrão de coleta de componentes. | Componente não respawna; precisa de estado por partida. |
| `Player` (`take_damage`, `_projetil`) | Dano de tiro já tem região e distância; o explosivo do drone pode usar o mesmo caminho. | `player.gd` tem 1033 linhas: novas regras vão em scripts próprios, com poucas linhas de ligação dentro do jogador. |
| `AnimCharacter` | Personagem sentado no veículo (se o UAL1 tiver o clipe). | A verificar na Etapa 5. |
| `Hud` | Base de desenho. | Não inflar `hud.gd`; HUD de missão e de drone em camadas próprias. |
| `Settings` (autoload) | Lugar da escolha de qualidade (tier). | Adicionar campo novo, sem mudar os existentes. |
| Pipeline Dust2 | Não será reaproveitado para o novo mapa. | Terreno será gerado em código GDScript (ver 1.5). |

## 1.4 Riscos e limitações encontrados

1. **Servidor autoritativo completo exige separar entrada e simulação.** Hoje `player.gd` simula o próprio movimento a partir da entrada local. Uma refatoração total do jogador afetaria todo o combate atual, o que o prompt proíbe ("não substitua o projeto inteiro"). **Decisão:** o servidor passa a ser autoritativo sobre os **eventos críticos** (dano, coleta, instalação, ignição, extração, explosão, bateria do drone, vitória) e valida a posição e a velocidade que o cliente informa (limite de velocidade e de teletransporte). A simulação de movimento continua no cliente. Isso será dito com clareza no relatório final, porque não é autoridade total sobre o movimento.
2. **Medição de desempenho.** Não há aparelho Android conectado a este ambiente. As medições serão feitas em headless e em Xvfb (renderização por software), o que **não representa** o FPS de um celular. Os números serão reportados com essa ressalva.
3. **Licenças dos personagens.** `assets/characters/superhero_male` e `superhero_female` não têm registro de licença no repositório (`assets/guns` tem `CREDITOS.md`; `assets/animations` tem `CREDITOS.md` e `LICENSE_UAL1.txt`). Não será adicionado nenhum asset novo com licença indefinida. A pendência dos personagens existentes fica registrada para o dono do projeto.
4. **Nome do mapa.** "Dust 2" é um mapa comercial. O novo mapa não usa esse nome nem a planta dele; o nome de trabalho é **Comboio Fantasma**.
5. **Branch.** O CLAUDE.md manda trabalhar em `teste/godot` e nunca em `main`. O prompt pede branch ou backup antes de mudanças grandes: o backup é a tag local acima; o trabalho continua em `teste/godot`. Não há PR.
6. **Falhas pré-existentes (não tocadas nesta etapa):** `settings_touch_test` (cena "nenhuma" no HEAD), `shot_test` (precisa de tela; timeout em headless), `hud_real_touch_test` (5 falhas já no HEAD), `deslize_test` (linha de deitado com 0 quadros, igual ao HEAD).
7. **Arquivos fora do controle de versão:** `.mcp.json` (caminhos desta máquina; não deve ser commitado) e `tests/deitado_tiro_test.gd.uid` (deve ser commitado, como os outros `.uid`).

## 1.5 Decisões de projeto (base para as próximas etapas)

- **Interpretação de "8x8":** mundo em grade de **8 x 8 setores de 50 m** (400 x 400 m jogáveis), com montanhas e bordas de relevo. Não é mundo aberto: há rotas definidas, cidade, floresta e túneis.
- **Terreno:** heightmap procedural em GDScript (`FastNoiseLite`), um `ArrayMesh` e um `HeightMapShape3D` por setor. Sem addon de terreno: os addons encontrados em pesquisa dependem de código nativo (compilação para Android), o que foge do escopo e não foi verificado ainda (ver Etapa 2).
- **PBR:** `StandardMaterial3D` com roughness e metallic, e texturas **procedurais** (`NoiseTexture2D`) para albedo e normal. Nenhuma textura externa é adicionada.
- **Multiplayer:** `ENetMultiplayerPeer` (nativo do Godot, sem addon). Teste com dois processos headless (servidor e cliente) em localhost.
- **Sistemas novos em arquivos próprios:** `scripts/comboio/` (terreno, cidade, veículo, drone, missão, rede, qualidade). Ligações mínimas nos scripts existentes.

## 1.6 Plano por etapas

| Etapa | Entrega | Critério de conclusão |
|---|---|---|
| 2 | Pesquisa de repositórios: licenças, clone, teste, tabela de comparação | Só marcado como baixado/testado o que foi clonado e executado |
| 3 | Terreno 8 x 8 com relevo, montanhas e PBR | Teste headless: altura e colisão nos setores; captura de tela |
| 4 | Cidade abandonada com prédios entráveis, floresta (MultiMesh), túneis secretos | Teste: entrar em prédio e em túnel; saída do túnel no mapa |
| 5 | Veículo: componentes, instalação, ignição, dano por zona, explosão, peças ejetadas, reparo parado | Testes de física e dano; explosão e peças |
| 6 | Drone FPV: 60 s, um por jogador por partida, carga com raio configurável, controle vulnerável, controles de toque | Testes de bateria, de raio e de vulnerabilidade |
| 7 | Regras 8 x 8: equipes de 8, veículo compartilhado, sem pontuação de abates, vitória por extração | Teste de regras e de vitória |
| 8 | Multiplayer ENet com servidor autoritativo nos eventos críticos | Dois processos headless: eventos validados e rejeitados quando inválidos |
| 9 | Otimização: LOD, culling, MultiMesh, tiers Baixo/Médio/Alto/Ultra | Medições reais no que for possível, com a ressalva do item 1.4.2 |
| 10 | Testes finais, APK, relatório | Relatório com o que foi feito, o que não foi e por quê |

Registro de progresso durável: `docs/comboio_fantasma/PROGRESSO.md`.
