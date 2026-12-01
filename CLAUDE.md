# CLAUDE.md — Sem Limites (Godot 4.6, mobile)

Projeto: protótipo tático/battle royale de terceira pessoa para celular Android, em **Godot 4.6 com GDScript**. O nome interno em `project.godot` é "Prototipo Tatico"; o jogo é "Sem Limites – Battle Royale". Não renomeie o projeto sem pedido explícito.

A skill `sem-limites-godot-developer` (em `.claude/skills/`) tem o detalhe técnico: física, câmera, HUD, armas, testes e otimização. Leia-a antes de programar.

## Regras de trabalho

1. **Analisar antes de programar.** Leia os scripts e cenas envolvidos antes de mudar. Use `scene_tree` mental (`scenes/main.tscn`) e os `class_name` existentes.
2. **Reutilizar sistemas existentes.** Antes de criar uma classe, procure uma parecida (`Target`, `Enemy`, `Ally`, `Muralha`, `Hud`, `AnimCharacter`). Estenda ou componha; não duplique.
3. **Não quebrar funcionalidades.** Toda mudança passa pelos testes (ver abaixo). Não remova entradas de `Hud.BUTTONS` ou ações de `Player.on_button` sem substituir.
4. **Backup antes de mudança grande.** Antes de reescrever um arquivo inteiro ou um sistema (HUD, física, câmera), crie um commit ou uma cópia em `user://` ou em `scratchpad`. Nunca commite na `main`.
5. **Testar.** Depois de cada mudança:
   - `godot --headless --path . --import` quando criar ou renomear `class_name`;
   - os testes headless: `godot --headless --path . -s res://tests/<nome>.gd` (todos, exceto `shot_test.gd`, que precisa de tela);
   - os testes GUT: `godot --headless --path . -s res://addons/gut/gut_cmdln.gd -gdir=res://tests/gut -ginclude_subdirs -gexit`.
6. **Verificar erros no Godot.** A saída deve estar sem `SCRIPT ERROR` e sem `Parse Error`. O erro `Parameter "m" is null` / `mesh_get_surface_count` é do renderer headless e pode ser ignorado.
7. **Analisar o resultado visual.** Para qualquer mudança de tela, faça uma captura com Xvfb (`xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-method gl_compatibility -s <script>`), abra a imagem e confira o layout, o texto e a sobreposição de botões.
8. **Priorizar desempenho Android.** Evite alocar nós ou materiais por quadro, evite sombras por padrão (já desligadas), prefira `MultiMesh` para muita geometria repetida, mantenha o `RenderingServer` em `mobile`/`gl_compatibility`, e meça antes de otimizar.
9. **Não alterar o gameplay durante configuração ou refatoração.** Mudança de comportamento só quando pedida.

## Ativos e licença

- Só use arte, modelos, sons e fontes com origem e licença verificadas (CC0, licença do autor ou arte criada para o projeto).
- Não importe arquivos com nomes de assets de jogos comerciais (ex.: convenções `SK_WEP_`, `M_WEP_`, texturas `_RMA`) sem confirmação de licença. O README do projeto diz "sem ativos proprietários".
- Ícones de HUD em `assets/hud/` vêm de uma imagem gerada por IA e recortada pelo dono do projeto. Não usar a foto de mapa dela.

## Plataforma

- Alvo: Android (celular em paisagem). Layout sempre em frações da tela (ver `Hud`).
- Touch: um dedo por botão (multitoque), analógico à esquerda, câmera por arrasto à direita.
- Renderer: `mobile` no projeto. Textura ETC2/ASTC ativa (ver `project.godot`).

## Ferramentas

- **Godot MCP (OREBRON):** instalado em `addons/godot_mcp` (plugin ativo em `project.godot`) e configurado no `.mcp.json` com caminhos absolutos. O servidor é o binário `godot-mcp` (compilado a partir de `github.com/OREBRON/godot-mcp`). Ferramentas úteis: `project_info`, `test_run` (GUT), `game_run` / `game_scene_tree` / `game_screenshot` / `game_performance` / `game_stop` (sem editor), e as de cena (`scene_tree`, `node_*`) com o editor aberto. O `.mcp.json` não é versionado (caminhos da máquina); para recriar: `godot-mcp config --project <repo> --godot <caminho do Godot 4.6>`.
- **GUT:** instalado em `addons/gut` (versão 9.6.1, que declara suporte ao Godot 4.6). A 9.3.1 não roda no 4.6 (classe `Logger` conflita com a nativa).
- **Godot 4.6-stable** é o binário de referência. Se não houver `godot` no PATH, baixe `Godot_v4.6-stable_linux.x86_64.zip` das releases oficiais.

## Git

- Trabalho na branch `teste/godot`. Commits com as linhas de atribuição do ambiente.
- Não criar PR sem pedido. Não fazer push sem autorização da branch.
- Não commitar `.godot/`, `build/` nem chaves (`*.keystore`, `*.jks`).
