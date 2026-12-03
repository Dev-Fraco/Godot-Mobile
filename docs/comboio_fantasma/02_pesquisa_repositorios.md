# Comboio Fantasma — 2. Pesquisa de repositórios open source

Data: 2026-12-03. Versão do Godot usada nos testes: **4.6.stable.official.89cea1439** (binário do projeto).

Regra desta pesquisa: só aparece como "baixado" ou "testado" o que foi clonado para a pasta de pesquisa e executado aqui. Os clones ficam **fora** do repositório do jogo, em `/home/user/<dono>/<repo>` (clone raso, `--depth 1`, sem LFS). As sondas de teste que escrevi estão copiadas em `docs/comboio_fantasma/pesquisa/`.

Licenças: conferidas no arquivo de licença de cada repositório (`LICENSE`, `LICENSE.md`), e não só pelo campo da API do GitHub (que marcou alguns como `NOASSERTION` por causa do nome do arquivo).

## 2.1 Tabela

| Repositório | URL | Licença verificada | Categoria | Compatibilidade com Godot 4.6 | Resultado dos testes | Decisão |
|---|---|---|---|---|---|---|
| Zylann/godot_heightmap_plugin (HTerrain) | https://github.com/Zylann/godot_heightmap_plugin | MIT (texto em `LICENSE.md`; último commit 2026-11-13) | A — terreno | Declara 4.6+; **GDScript puro, sem código nativo** (sem compilação para Android) | Importa sem erros. Altura lida pelo terreno: erro máximo 0,0115 m em 200 pontos fracionários. Colisão física: erro máximo 0,006 m em 40 raios. **PASSOU** | **Usar** como base de relevo. Ainda não testado: texturas por pintura (splat), grama (detail layers) e buracos para cavernas |
| godotengine/godot-demo-projects (pasta `3d/truck_town`) | https://github.com/godotengine/godot-demo-projects | Código: MIT. Árvore e poste: **CC-BY-4.0** (exige crédito). Ícones: **CC0** (Kenney). Modelos de caminhão: **sem licença própria encontrada** | E — veículos | `project.godot` declara 4.7; roda no 4.6 com 2 avisos de importação de glTF (material da árvore) | Física com `VehicleBody3D` nativo: acelera a 5,43 m/s em 4 s; vira 59° em 2 s; perde velocidade sem acelerador (4,26 → 3,16 m/s); assenta em **2,88 s** após o spawn. **PASSOU** | **Usar a lógica como referência** do controlador de veículo. **Não copiar** modelos de caminhão (licença não verificada), nem árvore/poste (CC-BY e low poly) |
| Dechode/godot-simple-vehicle | https://github.com/Dechode/godot-simple-vehicle | MIT (2022) | E — veículos | **Incompatível**: `config_version=4` (formato do Godot 3), `onready var`, `export (float)`, `RigidBody`, `RayCast`. Último commit em 2023-01 | Não executado (exigiria reescrita) | **Descartar** o código. Ideia de suspensão por raio com mola e amortecimento fica como referência |
| CodingQuests/godot-multiplayer-starter | https://github.com/CodingQuests/godot-multiplayer-starter | MIT (2026, `LICENSE`) | G — multiplayer | `project.godot` declara 4.7; roda no 4.6 | Conexão ENet real em dois processos headless (servidor + cliente) em 127.0.0.1: servidor hospeda com autoridade 1 e registra 1 peer; cliente fica `CONNECTED` com ID atribuído pelo servidor e sessão ativa; estável por 20 s. **PASSOU** (só conexão; predição e reconciliação não testadas) | **Usar** como base de rede com servidor autoritativo (`autoload/Net.gd`, `PlayerAvatar.gd`). Integrar regras de missão por cima |
| Oli4k/building-generator | https://github.com/Oli4k/building-generator | MIT (2026, `LICENSE`) | C — construções | Addon de editor declarado para 4.7; os scripts de verificação rodam no 4.6 | 5 de 5 scripts de verificação com código 0 (construção, catálogo, contato com o chão, normais e tangentes, seed). LOD medido: alpine seed 7 com **5543 / 415 / 77 triângulos** (LOD0 / LOD1 / LOD2) | **Usar com ressalva**: gera **exteriores** de casas, lojas, igrejas, galpões e postos, com portas e janelas. **Não gera interiores jogáveis**, que precisam ser feitos no projeto. Avaliar na Etapa 4 |
| hxyng/driftcaves | https://github.com/hxyng/driftcaves | MIT (2026, `LICENSE`) | D — túneis e cavernas | `config_version=5`, declara 4.3; roda no 4.6 | Suíte `tests/test_runner.gd`: **35 de 35 passaram**, sem erro de script | **Usar a lógica** (autômato celular, A* e análise de região conectada) para validar que os túneis ligam as entradas. **É um gerador 2D** (grade de `Vector2i`), não 3D |

## 2.2 Repositórios descartados ou não usados

| Repositório | Motivo |
|---|---|
| patakuti/vfpv, RushGrok/ForgeFPV, 0x1bd/zone-patches | **Sem licença** (direitos reservados). Não podem ser usados como código. |
| OneWeekendAI/lothal, josephnef/propwash, sokolplus74-collab/drone-simulator | **GPL-3.0**. Incorporar exigiria licenciar o projeto inteiro como GPL, o que não foi decidido. Não integrado. Também: o sokolplus é Godot 3.6.2. |
| tokyogeometry/nani-raycast-wheel | Licença **não identificada** pelo GitHub (`NOASSERTION`). Não usado. |
| m-valgran/Godot-VehicleBody3D-JoltPhysics | MIT, mas depende do motor **Jolt**, que não é o motor de física deste projeto (usa o Godot Physics). Descartado por dependência. |
| Zylann/godot_voxel, TokisanGames/Terrain3D | **Não avaliados nesta leva.** São módulo/GDExtension com código nativo, o que exige compilação para Android. Fora do escopo desta etapa; o HTerrain cobre o relevo. |

## 2.3 Lacunas (sem candidato verificado)

- **B — Vegetação:** nenhum repositório MIT/BSD/CC0 de vegetação procedural foi encontrado e testado nas buscas. Plano: `MultiMeshInstance3D` nativo, com as árvores geradas por código. O HTerrain também tem camadas de detalhe (grama) que serão avaliadas.
- **F — Drone FPV:** nenhum projeto de drone com licença permissiva foi encontrado (ver 2.2). Plano: física nativa (`RigidBody3D`), câmera e áudio com `AudioStreamPlayer3D`.
- **Ainda não baixados:** `HaileNegash/godot4-vehicle-framework` (MIT, 2026), `tngklp/godot-multiplayer-lobby-system` (MIT), `PGComai/Infinite-Heightmap-Terrain` (MIT). Podem ser avaliados depois, se a implementação própria não cobrir.

## 2.4 Licenças dos assets (modelos, texturas e sons)

- Nenhum asset de terceiros foi copiado para o projeto nesta etapa.
- Assets já existentes no projeto sem registro de licença: `assets/characters/superhero_male` e `superhero_female` (ver `01_auditoria.md`).

## 2.5 Próximo passo

Etapa 3: integrar o **HTerrain** (MIT, com o arquivo `LICENSE.md` preservado) ao projeto, em `addons/zylann.hterrain/`, e construir o relevo do mapa 8x8 sobre ele.
