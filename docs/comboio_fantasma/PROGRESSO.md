# Comboio Fantasma — progresso

Fonte de verdade do andamento. Atualizar ao fim de cada etapa.
Branch: `teste/godot`. Backup antes das mudanças grandes: tag local `backup/antes-comboio` (em `344e278`).

| Etapa | Estado | Commit | Observação |
|---|---|---|---|
| 1. Auditoria | Concluída | — | `01_auditoria.md` |
| 2. Pesquisa de repositórios | Concluída (parcial nas categorias B e F) | 1f5e9b7 | `02_pesquisa_repositorios.md`. Testados no 4.6: HTerrain, truck_town (física), starter multiplayer (conexão), building-generator, driftcaves. Lacunas: vegetação e drone (sem candidato permissivo). |
| 3. Terreno 8 x 8 e PBR | Concluída (com pendências) | e1fb166 | Addon HTerrain (MIT) em `addons/zylann.hterrain/`. Mapa de 512 m (8 x 8 setores de 64 m), montanhas nas bordas, colinas, vale com rio, platôs planos nas bases A e B, 4 materiais PBR procedurais e tileáveis (albedo+altura, normal+rugosidade). Teste `tests/comboio_terreno_test.gd`: 16/16 no headless, sem erro de script. Pendências: sem estradas (a rede viária é da etapa 4); fora do mapa é cinza liso, sem cenário; cristas ainda irregulares (ruído de cristas, sem erosão); asfalto escuro com ondulação forte do normal map; camada de grama (`hterrain_detail_layer`) não testada; colisão contra a função analítica erra até 0,64 m em cristas íngremes (a física bate com os dados do terreno, mediana 0,002 m). Medidas só headless. |
| 4. Cidade, floresta e túneis | Parcial | (este commit) | Cidade: até 13 lotes numa grade de 16 m, 11 prédios nesta semente (7 em ruína). Cada um tem porta livre, parede sólida, escada externa de 17 degraus até o telhado (acesso pelo patamar), parapeito, janelas visuais e caixas dentro. Ruas em asfalto pelo splat. Vegetação: 829 árvores (tronco e copa em MultiMesh), arbustos, pedras e toras, sem colisão nas árvores; nada na cidade, nas bases, no rio ou na faixa da passagem. Passagem coberta entre x = 136 e 204 m: trincheira de 4 m, piso a 10 m, teto a 12,5 m. O HTerrain não tem furos, então não há túnel sob a montanha. Teste `tests/comboio_cenario_test.gd`: 15 verificações, todas passando no headless. Não feito: entrada secreta (camuflagem e interação), caverna ligada ao mapa pela lógica do driftcaves, estradas até as bases, ponte, rio com água, prédios de mais de um andar, luzes internas, colisão de tronco. A geometria da cidade é própria: o building-generator não foi integrado. Medidas só headless. |
| 5. Veículo | Pendente | — | |
| 6. Drone FPV | Pendente | — | |
| 7. Regras 8 x 8 e extração | Pendente | — | |
| 8. Multiplayer autoritativo | Pendente | — | |
| 9. Otimização e tiers | Pendente | — | medições só em headless/Xvfb |
| 10. Testes, APK e relatório | Pendente | — | |
