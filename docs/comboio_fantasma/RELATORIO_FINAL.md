# Comboio Fantasma: relatório final

Data: 2026-12-03. Branch local: `teste/godot`. Base: backup `backup/antes-comboio` (commit `344e278`).

**Estado em uma frase:** as nove etapas de sistemas estão implementadas e testadas no headless, a rede foi testada com três processos reais, e o APK de debug foi exportado. Não é um jogo pronto: não há inimigos, controles de toque, som, modelos 3D de verdade, nem nenhuma prova de desempenho em aparelho Android. A lista completa do que falta está no item 10 e na tabela de checklist.

---

## 1. O que foi implementado

| Etapa | Estado | Commit | O que existe hoje |
|---|---|---|---|
| 1. Auditoria | Concluída | 05c82de | `docs/comboio_fantasma/01_auditoria.md` |
| 2. Pesquisa de repositórios | Concluída (parcial em vegetação e drone) | 1f5e9b7 | `02_pesquisa_repositorios.md`, com licenças e testes |
| 3. Terreno 8 x 8 e PBR | Concluída com pendências | e1fb166 | Mapa de 512 m (8 x 8 setores de 64 m) com HTerrain; montanhas nas bordas; vale com rio; platôs planos nas bases A e B; 4 materiais PBR procedurais |
| 4. Cidade, floresta e túneis | Parcial | e229946 | Até 13 lotes (11 prédios nesta semente, 7 em ruína), com porta, escada externa até o telhado e caixas internas; 829 árvores e arbustos, pedras e toras em MultiMesh; passagem coberta de 68 m |
| 5. Veículo | Concluída com pendências | 764beee | Caminhão `VehicleBody3D` de 20 kg, 4 rodas; ignição que exige bateria, bobina e combustível; 4 zonas de dano; peças soltas; explosão ao zerar o combustível; reparo só com o motor desligado e o caminhão parado |
| 6. Drone FPV | Parcial | 60f089d | `RigidBody3D` em modo acro, bateria de 60 s, câmera em primeira pessoa; um drone por jogador por partida; detonação por impacto ou comando; raio configurável; cobertura por parede reduz o dano a 30%; vínculo de 30 de vida |
| 7. Regras 8 x 8 e extração | Parcial | e5a96aa | Dois times de até 8; caminhão compartilhado; pegar, instalar e ligar com alcance; extração com o caminhão ligado a até 10 m de (330, 300); vence quem ligou; 15 min; empate se o tempo acaba |
| 8. Multiplayer autoritativo | Parcial | ed6495f | Servidor ENet; o cliente só pede e o servidor valida; estado enviado 10 vezes por segundo; limite de passo de 12 m/s; só quem ligou dirige; teste com três processos |
| 9. Otimização e tiers | Parcial | a1b2e04 | Níveis Baixo, Médio, Alto e Ultra (fração da vegetação, sombra e escala de resolução); medições só em renderização por software |
| 10. Testes, APK e relatório | Concluída com pendências | último commit de `teste/godot` | `tests/comboio_suite.sh`, APK de debug exportado, este relatório |

## 2. Arquivos criados

Comparado com o backup `344e278`: **391 arquivos novos, 0 arquivos existentes alterados.**

- `addons/zylann.hterrain/`: 330 arquivos (HTerrain, MIT, com `LICENSE.md`).
- `scripts/comboio/`: 28 arquivos (14 scripts `.gd` e seus `.uid`): `cenario`, `cidade`, `drone`, `explosao`, `lancador_drone`, `partida`, `peca`, `qualidade`, `rede`, `terreno_comboio`, `terreno_gerador`, `tunel`, `vegetacao`, `veiculo`.
- `tests/`: 12 arquivos do Comboio (`comboio_*_test.gd`, `comboio_rede_servidor.gd`, `comboio_rede_cliente.gd`, `comboio_rede.sh`, `comboio_qualidade_medicao.gd`, `comboio_*_captura.gd`), mais `comboio_suite.sh` (criado nesta etapa).
- `tests/deitado_tiro_test.gd.uid`: arquivo de importação do Godot de um teste que já existia. Entrou no histórico do Comboio por engano. Não tem efeito; deixei como está.
- `docs/comboio_fantasma/`: auditoria, pesquisa, progresso, três sondas de pesquisa e este relatório.

## 3. Arquivos modificados

Nenhum arquivo que já existia foi modificado. `project.godot`, `export_presets.cfg` e `.gitignore` estão iguais ao backup.

## 4. Repositórios baixados

Clonados para leitura e teste, fora do repositório do jogo, conforme a pesquisa:

| Repositório | Situação |
|---|---|
| Zylann/godot_heightmap_plugin (HTerrain) | **Integrado** em `addons/zylann.hterrain/` |
| godotengine/godot-demo-projects, pasta `3d/truck_town` | Testado. Usado só como referência de valores (um amortecimento de suspensão). Nenhum código nem modelo copiado |
| CodingQuests/godot-multiplayer-starter | Conexão ENet testada em dois processos. **Não integrado**: a rede do Comboio foi escrita do zero sobre ENet. A pesquisa previa usá-lo como base; isso não aconteceu |
| Oli4k/building-generator | Scripts de verificação rodaram. **Não integrado**: a cidade é código próprio |
| hxyng/driftcaves | Suíte própria passou (35 de 35). **Lógica não portada**: os túneis são código próprio |
| Dechode/godot-simple-vehicle | Clonado e avaliado. Descartado |

Ainda não baixados e não avaliados: `HaileNegash/godot4-vehicle-framework`, `tngklp/godot-multiplayer-lobby-system`, `PGComai/Infinite-Heightmap-Terrain`.

## 5. Bibliotecas integradas

- **HTerrain** (Zylann), licença MIT, em `addons/zylann.hterrain/`, com `LICENSE.md` preservado. Código GDScript puro, sem binário nativo. Versão: último commit de 2026-11-13, conforme a pesquisa.
- Nenhuma outra biblioteca de terceiros entrou. O restante usa recursos nativos do Godot 4.6: `VehicleBody3D`, `MultiMeshInstance3D`, ENet, consultas de raio da física.
- Os addons que já existiam (`gut`, `godot_mcp`) não foram alterados nem revisados nesta etapa.

## 6. Repositórios descartados e por quê

| Repositório | Motivo |
|---|---|
| patakuti/vfpv, RushGrok/ForgeFPV, 0x1bd/zone-patches | Sem licença: direitos reservados, não podem ser usados como código |
| OneWeekendAI/lothal, josephnef/propwash, sokolplus74-collab/drone-simulator | GPL-3.0: incorporar obrigaria licenciar o projeto inteiro como GPL, o que não foi decidido. O sokolplus também é Godot 3.6.2 |
| tokyogeometry/nani-raycast-wheel | Licença não identificada pelo GitHub |
| m-valgran/Godot-VehicleBody3D-JoltPhysics | MIT, mas depende do motor Jolt, que este projeto não usa |
| Dechode/godot-simple-vehicle | MIT, mas no formato do Godot 3 (`config_version=4`, `onready var`, `export (float)`); reescrever não compensou |
| Zylann/godot_voxel, TokisanGames/Terrain3D | Não avaliados: são módulo ou GDExtension com código nativo, o que exige compilação para Android. O HTerrain cobre o relevo |

Lacunas de vegetação e de drone não tiveram candidato permissivo verificado. Ambas foram feitas com código próprio.

## 7. Licenças verificadas

Conferidas no arquivo de licença de cada repositório (`LICENSE` ou `LICENSE.md`), e não só pelo campo da API do GitHub. Isso não é parecer jurídico.

| Repositório | Licença verificada | Uso no projeto |
|---|---|---|
| HTerrain | MIT | Integrado |
| godot-demo-projects / truck_town | Código MIT. Árvore e poste CC-BY-4.0. Ícones CC0. Modelos de caminhão: nenhuma licença própria encontrada | Referência. Nenhum asset usado |
| godot-multiplayer-starter | MIT | Testado, não integrado |
| building-generator | MIT | Testado, não integrado |
| driftcaves | MIT | Testado, não integrado |
| godot-simple-vehicle | MIT | Descartado (formato antigo) |
| m-valgran (Jolt) | MIT | Descartado (dependência) |
| lothal, propwash, sokolplus | GPL-3.0 | Não usados |
| patakuti, RushGrok, 0x1bd | Sem licença | Não usados |
| nani-raycast-wheel | Não identificada | Não usado |

Assets do próprio jogo: as texturas PBR, árvores, prédios e o terreno são gerados pelo código do projeto. Não há som, modelo nem textura importados.

Pendência herdada: `assets/characters/superhero_male` e `superhero_female` não têm licença registrada.

## 8. Testes executados

Todos rodados nesta etapa, em 2026-12-03, pelo runner `tests/comboio_suite.sh`:

| Teste | Tipo | Resultado |
|---|---|---|
| `comboio_terreno_test` | headless (SceneTree) | 13/13 |
| `comboio_cenario_test` | headless | 15/15 |
| `comboio_veiculo_test` | headless | 29/29 |
| `comboio_drone_test` | headless | 20/20 |
| `comboio_partida_test` | headless | 18/18 (depois de remover avisos de RID vazado ao sair) |
| `comboio_qualidade_test` | headless | 6/6 |
| `comboio_rede.sh` | três processos: servidor e dois clientes, em 127.0.0.1 | Passou. Cliente A: 10 verificações OK, 0 falhas. Cliente B: 8 verificações OK, 0 falhas. Servidor: vencedor = time A, placar {0: 1, 1: 0} |
| Importação do projeto inteiro | `--headless --import` | Saída 0, sem erro de script |

Resultado do runner: **TODOS OS TESTES PASSARAM**, e nenhum log tem `SCRIPT ERROR` ou `Parse Error`.

Correção feita nesta etapa: o teste da partida terminava com RIDs vazados (avisos de saída do Godot). Agora libera a cena e o caminhão que estava fora da árvore. O teste continua com 18/18 e sem avisos.

Não rodei nesta etapa: a suíte antiga do jogo (testes de antes do Comboio) nem os testes GUT. As falhas conhecidas de antes, que não reexecutei, são `hud_real_touch_test`, `settings_touch_test`, `shot_test` e `deslize_test`.

Os testes do Comboio são scripts `SceneTree`, não estão no formato GUT.

## 9. Resultados dos testes de desempenho

Medição desta etapa: `tests/comboio_qualidade_medicao.gd`, com renderização por software (Xvfb, sem GPU). **Não é medida de aparelho Android.** Cada nível mede 300 quadros depois de 60 de aquecimento.

| Nível | Quadro médio | p95 | Chamadas de desenho | Instâncias de vegetação | Triângulos de vegetação |
|---|---|---|---|---|---|
| Baixo | 47,0 ms | 55,6 ms | 452 | 1.002 | 320.576 |
| Médio | 78,6 ms | 97,4 ms | 456 | 1.752 | 560.780 |
| Alto | 94,8 ms | 121,5 ms | 457 | 2.498 | 799.696 |
| Ultra | 92,8 ms | 119,7 ms | 457 | 2.498 | 799.696 |

Leitura honesta:

- **Não há evidência de 60 FPS em nenhum nível.** Nesta máquina, nenhum nível fica abaixo de 40 ms por quadro. Isso não diz o que aconteceria num celular, mas também não permite afirmar desempenho adequado para Android.
- **Variação entre execuções:** a medição anterior, desta mesma etapa, deu 42, 75, 89 e 90 ms. A diferença é de cerca de 10%.
- **Alto e Ultra são idênticos hoje.** Os dois usam a mesma fração de vegetação (100%), a mesma sombra e a mesma escala de resolução (1,0). O Ultra não acrescenta nada. Isso é uma lacuna, não um recurso.
- **Chamadas de desenho em torno de 450** em todos os níveis: a vegetação são 5 chamadas, e o resto vem das caixas da cidade (cada caixa é um nó) e do terreno.
- **Rede:** nenhuma medição. Só foi testada em localhost, sem latência nem perda de pacotes.
- **APK:** 64 MB (63.965.001 bytes), versão 0.1.0, pacote `com.devfraco.prototipo`, modo debug.

## 10. Problemas que ainda precisam de atenção

### Checklist do prompt

| Item | Estado |
|---|---|
| Veículo dirigível | Feito no teste (volante e acelerador por código). Sem controle de toque |
| Dano acumulado | Feito (4 zonas de dano) |
| Explosão | Feito (raio, dano linear, cobertura) |
| Peças ejetadas | Feito |
| Marcadores no mapa | **Não feito** |
| Recuperação após explosão | **Não feito**: caminhão destruído não é reconstruído |
| Reparo apenas com veículo parado | Feito (testado no servidor e no teste de veículo) |
| Extração e vitória imediata | Feito no servidor (teste de três processos) |
| Drone: um uso por jogador por partida | Feito |
| Drone: bateria de 60 s | Feito |
| Drone: câmera FPV | Feita em código. Não verificada visualmente |
| Drone: controle mobile | **Não feito** |
| Drone: som de hélices | **Não feito** |
| Drone: explosão | Feita |
| Drone: dano letal na área para inimigos | **Não testável**: não há inimigos |
| Drone: dano proporcional em veículos | Parcial: a explosão usa dano proporcional, mas não foi testada contra o caminhão dentro de uma partida |
| Drone: destruição por tiro | **Não feito**: não há arma |
| Drone: vulnerabilidade do controlador | Parcial: interpretei como o vínculo de rádio (30 de vida). **Confirmar com você** se o significado era outro |
| Multiplayer: estado dos objetivos sincronizado | Feito (estado 10 vezes por segundo; o time B viu o resultado) |
| Multiplayer: autoridade do servidor | Parcial: o servidor valida comandos, mas **não simula o movimento**. A posição é a que o cliente informa, limitada a 12 m/s |
| Multiplayer: sem duplicação de itens | Parcial: uma peça por vez por jogador, testado com dois jogadores |
| Multiplayer: sem divergência crítica de física | **Não testado** |
| Controles mobile | **Não feito** |
| Desempenho medido | Parcial: só renderização por software |
| Exportação Android testada | Parcial: o APK foi gerado, mas **não foi instalado nem executado** em aparelho |

### Jogo e mapa

- **Não há ataques nem inimigos.** O prompt pede que as equipes "enfrentem ataques". Isso não foi feito.
- **Sem som**: nem de hélice, nem de explosão, nem áudio espacial.
- **Visual**: o "mapa realista" hoje é terreno procedural com prédios e árvores de caixas e cilindros. Não há modelos, texturas de prédio nem revisão visual. Só há capturas automáticas.
- **Peças não aparecem sozinhas** no mapa: o teste as coloca à mão.
- **Rota até a extração** não foi verificada de ponta a ponta. Só se mediu a inclinação da reta entre a base A e a cidade (máximo 0,52).
- **Túneis**: a passagem coberta tem 68 m. Não há entrada secreta nem caverna ligada ao mapa. O HTerrain não tem canal de furos, então não é possível cortar cavernas no relevo.
- **Cidade**: sem estradas até as bases. Fora da área da cidade, o mapa é cinza liso.
- **Colisão do relevo**: a função analítica erra até 0,64 m em cristas íngremes. A física usa os dados do terreno (mediana de 0,002 m).

### Multiplayer

- Sem lobby nem salas: o servidor aceita até 16 conexões, sem separar partidas.
- Sem reconexão, sem interpolação visual, sem teste de latência ou perda de pacotes.
- Partida 8 contra 8 completa **não foi testada**: o teste usa um jogador por time.
- Só localhost. Nunca foi testado entre máquinas diferentes.

### Android e build

- **O APK é de debug**, assinado com a chave de debug. Para publicar é preciso um export de release com keystore, que não foi criado (`*.keystore` está no `.gitignore`).
- **Erro no export: "No project icon specified".** Pré-existente: o `project.godot` não tem `config/icon`. O APK foi gerado mesmo assim. Para resolver é preciso uma imagem de ícone com licença verificada.
- **Peso da vegetação**: 800 mil triângulos no Alto e no Ultra. Provavelmente pesado para celular. Não há LOD por modelo.
- **Não feitos**: corte de vegetação por distância (precisa de blocos por setor), HLOD, streaming, fusão das caixas da cidade (é o próximo passo para reduzir chamadas de desenho), compressão de textura e mipmaps (não verificadas), ligação com a tela de configurações.

### Pendências herdadas (antes do Comboio)

- O andar analógico anda de costas por cerca de 9 quadros ao virar. Decisão sua pendente.
- `assets/characters/superhero_male` e `superhero_female` sem licença registrada.
- Falhas conhecidas (não reexecutadas nesta etapa): `hud_real_touch_test`, `settings_touch_test`, `shot_test`, `deslize_test`.
- Modelos de caminhão do `truck_town` sem licença (não usados).

### Git e entrega

- **Nada foi enviado (push).** O trabalho está só localmente, na branch `teste/godot`.
- Há uma divergência a decidir: as instruções da sessão indicam a branch `ccr-dfbe53e0-sfag3m`, e o `origin` configurado é `Dev-Fraco/Godot-Mobile`, não o repositório `jogo-caminhoes` citado. Não enviei para nenhum dos dois sem confirmação.
- Nenhum pull request foi criado.

---

## Como reproduzir

```
GODOT=<caminho do binário Godot 4.6> bash tests/comboio_suite.sh
GODOT=<caminho do binário Godot 4.6> godot --headless --path . --export-debug "Android" build/prototipo.apk
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-method gl_compatibility -s res://tests/comboio_qualidade_medicao.gd
```

Logs da última execução do runner: `build/comboio_logs/`. O APK fica em `build/prototipo.apk`, que é ignorado pelo git.
