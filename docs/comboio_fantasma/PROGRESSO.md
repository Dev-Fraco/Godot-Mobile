# Comboio Fantasma — progresso

Fonte de verdade do andamento. Atualizar ao fim de cada etapa.
Branch: `teste/godot`. Backup antes das mudanças grandes: tag local `backup/antes-comboio` (em `344e278`).

| Etapa | Estado | Commit | Observação |
|---|---|---|---|
| 1. Auditoria | Concluída | — | `01_auditoria.md` |
| 2. Pesquisa de repositórios | Concluída (parcial nas categorias B e F) | 1f5e9b7 | `02_pesquisa_repositorios.md`. Testados no 4.6: HTerrain, truck_town (física), starter multiplayer (conexão), building-generator, driftcaves. Lacunas: vegetação e drone (sem candidato permissivo). |
| 3. Terreno 8 x 8 e PBR | Concluída (com pendências) | (este commit) | Addon HTerrain (MIT) em `addons/zylann.hterrain/`. Mapa de 512 m (8 x 8 setores de 64 m), montanhas nas bordas, colinas, vale com rio, platôs planos nas bases A e B, 4 materiais PBR procedurais e tileáveis (albedo+altura, normal+rugosidade). Teste `tests/comboio_terreno_test.gd`: 16/16 no headless, sem erro de script. Pendências: sem estradas (a rede viária é da etapa 4); fora do mapa é cinza liso, sem cenário; cristas ainda irregulares (ruído de cristas, sem erosão); asfalto escuro com ondulação forte do normal map; camada de grama (`hterrain_detail_layer`) não testada; colisão contra a função analítica erra até 0,64 m em cristas íngremes (a física bate com os dados do terreno, mediana 0,002 m). Medidas só headless. |
| 4. Cidade, floresta e túneis | Pendente | — | |
| 5. Veículo | Pendente | — | |
| 6. Drone FPV | Pendente | — | |
| 7. Regras 8 x 8 e extração | Pendente | — | |
| 8. Multiplayer autoritativo | Pendente | — | |
| 9. Otimização e tiers | Pendente | — | medições só em headless/Xvfb |
| 10. Testes, APK e relatório | Pendente | — | |
