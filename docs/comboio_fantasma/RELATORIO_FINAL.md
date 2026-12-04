# Comboio Fantasma: relatório final

Data: 2026-12-03. Branch local: `teste/godot`. Base: backup `backup/antes-comboio` (commit `344e278`).

**Estado em uma frase:** as nove etapas de sistemas estão implementadas e testadas no headless, a rede foi testada com três processos reais, há uma HUD de toque para o caminhão e para o drone com uma partida local jogável pelo cartão COMBOIO no lobby, e o APK de debug foi exportado. Não é um jogo pronto: não há inimigos, ataques, som, jogador a pé, modelos 3D de verdade, nem nenhuma prova de desempenho ou de toque em aparelho Android. A lista completa do que falta está no item 10 e na tabela de checklist.

---

## 0. Retrabalho da etapa 12 (estado atual)

Data: 2026-12-04. Pedido do usuário: personagens a pé em vez de um caminhão controlado por tela; duas bases com um carro quebrado cada; cinco peças para um carro só; um carro 3D real, grátis e CC0, com suspensão, rodas giratórias e entrada no carro; e uma estrada de asfalto plana até a base.

**Rodada atual: abate com o drone, animação de explosão e replay da detonação**

- **Pedido.** Quando o drone do jogador mata alguém, aparecer a palavra ABATE com o nome de quem morreu, para saber se foi o drone; uma animação de explosão; e, quando o drone explodir, um replay de como foi a explosão.
- **Abate** (`comboio_jogo.gd`, `bot_morreu` e `_mostrar_abate`). Só conta a morte causada pela explosão do drone do jogador: tiro e explosão de carro não contam. `ComboioExplosao.aplicar` passa quem explodiu (`receber_dano_de(dano, origem)`), e o bot guarda essa origem no instante do dano. O aviso fica 3 s na tela, com "ABATE" e, embaixo, "Bot 3 · pelo drone · abates: N". O contador `abates_drone` soma a partida.
- **Animação de explosão** (`fx_explosao.gd`, `ComboioFxExplosao`). Clarão que se apaga, bola de fogo que cresce e some, anel de choque que se expande e 14 fagulhas. Dura 1,4 s e se apaga sozinha. Aparece na explosão do carro e na do drone quando não há replay.
- **Replay** (`replay.gd`, `ComboioReplay`). A cada quadro grava a posição do drone, do jogador e dos bots, e guarda só os últimos 2 s. Quando o drone explode, mostra esse voo em câmera lenta (metade da velocidade), com o rastro do drone; depois, a explosão (1,2 s em tempo real). A câmera gira em volta do ponto da explosão. Enquanto o replay roda, a partida fica pausada e os corpos reais ficam escondidos; no fim, a câmera volta a quem está jogando, e os bots vivos reaparecem. Dura até cerca de 5,2 s. Lançar um drone novo apaga o voo gravado.
- **Testes.** `comboio_abate_replay_test` 17/17: tiro e explosão de carro não contam como abate; a animação aparece e se apaga sozinha; um drone a 0,5 m acima de um bot conta como abate e o aviso mostra o nome; o replay pausa, tem os marcadores, termina, despausa, devolve a câmera, mostra de novo os corpos vivos e apaga os próprios nós; o aviso continua depois do replay. Suíte completa: 18 testes e a rede, zero erros de script. Ajuste achado pela suíte: lançar um drone durante o replay apagava o voo no meio e o replay travava a cada quadro. Agora `limpar()` espera o replay acabar, e o teste de controle do drone espera o replay antes de lançar outro, como no jogo.
- **Não feito / a conferir.** Não medido em aparelho. Abate e replay existem só na partida local (`comboio_jogo.gd`), não na partida de rede. A explosão do carro tem animação, mas não replay. Um bot que reaparece durante o replay pode aparecer antes do fim; é só visual e raro, e foi aceito.

**Rodada anterior: bots no time B, carros mais rápidos e carro que desvira sozinho**

- **Pedido.** Bots no time B (o inimigo) que tentam matar o jogador e pegar peças para o carro deles; bots que pensam e agem como pessoas, cada um com a sua personalidade; carros mais rápidos; carro que vira desvira sozinho; drones matam; só o jogador tem drone.
- **Bots** (`scripts/comboio/bot.gd`, `ComboioBot`). Quatro bots no time B (ids 10 a 13), montados pela partida local. Cada um tem coragem, reação e precisão sorteadas na criação (`bot_cerebro.gd`, `personalidade`). O que fazer sai de um cérebro de prioridades (`ComboioBotCerebro.decidir`, função pura, sem nó): ferido com o inimigo à vista, se abriga; motorista com o carro ligado, dirige; carro com as cinco peças, o motorista liga e os outros protegem; inimigo à vista e coragem suficiente, ataca; carrega peça, leva ao carro; inimigo perto do carro, defende; peça livre no chão, pega; lembra ou ouviu o inimigo, procura; senão, patrulha perto da base. Sentidos: cone de 130° e linha de visão. Antes de atirar, espera a reação e a mira estabilizar; a rajada tem chance que cai com a distância.
- **Memória do time** (`equipe_bots.gd`, `ComboioEquipeBots`). Guarda o último avistamento (12 s) e o último som (tiro, explosão). Dois bots não vão atrás da mesma peça (reserva). Com as cinco peças e o carro desligado, o motorista é o bot livre mais perto do carro.
- **Andar a pé** (`navegacao_pe.gd`, `ComboioNavegacaoPe`). Grade de 4 m (128 × 128 células), construída em partes (700 células por quadro). Uma célula é livre se a declividade fica até 0,6 e não há obstáculo sólido (consulta de física, com o carro e as peças fora da conta). A* com heap, suavização por linha de visão e limite de 9000 expansões. O rio não bloqueia: é um vale sem água, e a estrada cruza nele.
- **Motorista automático** (`motorista_bot.gd`, `ComboioMotoristaBot`). O carro do bot segue a estrada até a base A, com o mesmo comando do jogador (acelerador, volante e freio). Freia nas curvas e perto do destino, e dá ré quando fica entalado. Medido: chega em 29 s, no máximo a 6,2 m da estrada.
- **Partida** (`partida.gd`). `entrar(..., bot)` marca o bot; `lancar_drone` recusa bot; quando o bot morre, a peça que ele carrega volta ao chão (`largar_peca`).
- **Morte e explosão.** O bot tem 70 de vida (o jogador tem 200). Explosões de drone e de carro ferem bots; um drone que estoura a até cerca de 0,9 m dos pés mata. O bot morto some, larga a peça e reaparece na base depois de 10 s.
- **Cobertura da explosão** (`explosao.gd`). A própria hitbox do alvo não conta como parede. Antes, um drone acima de um bot tinha o dano reduzido a 30% pela própria cabeça dele.
- **Carros mais rápidos** (`veiculo.gd`). Força do motor de 1000 para 1600 e amortecimento linear zero. Medido: o limite era o motor com a resistência do rolamento, não o amortecimento. A velocidade máxima foi de ~18 para ~27 m/s.
- **Carro que desvira sozinho** (`veiculo.gd`). De cabeça para baixo ou de lado, um impulso para cima por 0,6 s e torque até ficar de pé. Medido: de cabeça para baixo volta em cerca de 2,6 s, sem teleporte; de lado também.
- **Erros achados pelos testes e corrigidos.** (1) A instalação do bot falhava: ele parava a 3 m só no plano, e o carro mede em 3D, até o centro, que fica mais alto que os pés do bot. Agora o raio de parada desconta a altura. (2) A grade ficava dividida pelo rio: a região da base B tinha 2849 células alcançáveis e a base A não era alcançável. Sem a regra do rio, são 7404 alcançáveis e a base A é alcançável. (3) A cobertura da explosão, descrita acima.
- **Testes.** `comboio_bots_test` 51/51: cérebro, personalidade, reserva e memória do time, drone negado a bot, peça do bot morto, quatro bots no time B, explosão, reaparecer, instalação de ponta a ponta e tiro do time B num jogador a 9 m. `comboio_carro_rapido_test` 8/8: velocidade, amortecimento, desvirar de cabeça para baixo e de lado, e o motorista na estrada. Suíte completa: 17 testes e a rede, zero erros de script.
- **Não feito / a conferir.** Não medido em aparelho. Os bots existem só na partida local: o servidor de rede não simula bots. Não há teste de uma partida inteira de 15 min com bots; os testes cobrem cada parte e a instalação de ponta a ponta. Os bots andam a 2,8 m/s, então as peças longe demoram. A grade é feita uma vez no início e não muda com a destruição.

**Rodada anterior: texturas reais, gramado, rochas e três níveis de gráficos**

- **Pedido.** Texturas reais no terreno (pedra com shader que destaca, grama, terra e asfalto); gramado espetado realista, sem cilindros; modelos 3D CC0 para o gramado e para as montanhas; uma opção de Gráficos com Baixo (igual ao jogo de antes), Médio (texturas e modelos, sem shader, para não cair o FPS) e Ultra (tudo, chão molhado e o mais pesado).
- **Texturas.** Quatro materiais do Poly Haven (CC0, 1K, JPG): `aerial_grass_rock` (grama), `rock_face_03` (rocha), `brown_mud_02` (terra) e `asphalt_02` (asfalto). Empacotados no formato do HTerrain (albedo + altura, normal OpenGL + rugosidade) em WebP: 512 px para o Médio (~1,4 MB) e 1024 px para o Ultra (~5,4 MB). Gerados por `tools/comboio_terreno/empacota_pbr.py`.
- **Modelos.** Cinco do Poly Haven, reduzidos no Blender (`tools/comboio_terreno/reduz_modelos.py`): `grass_medium_01` (600 tri), `grass_medium_02` (450 tri), `rock_07` (1100 tri), `rock_09` (1100 tri), `stone_01` (1400 tri), e `tree_stump_01` (900 tri) para as toras. Em `assets/terreno_cc0/modelos/`. Os modelos vêm com a escala do arquivo original (rochas de 3 a 15 cm), e o código escala cada um.
- **Níveis** (`scripts/comboio/qualidade.gd`, `ComboioQualidade`):
  - **Baixo:** igual ao jogo de antes. Texturas procedurais, pedras e toras como esferas e cilindros, shader padrão, sombra da vegetação ligada, sem gramado nem rochas novas.
  - **Médio:** texturas de 512 px, shader padrão do HTerrain (`Classic4Lite`), gramado (0,10 tufos por m² de grama, some a 55 m), rochas nas montanhas (0,005 por m² de rocha, até 160 m), pedras viram rochas CC0 e toras viram tocos CC0, sombra da vegetação desligada.
  - **Ultra:** texturas de 1024 px, shader próprio (`shaders/terreno_ultra.gdshader`, baseado no `simple4` do HTerrain) com chão molhado (poças lisas nas partes planas) e pedra destacada (mais contraste onde a rocha domina), gramado 0,20 por m² até 110 m, rochas 0,010 por m² até 260 m, sombra da vegetação ligada.
- **Gramado e rochas** (`scripts/comboio/gramado.gd`, `ComboioGramado`). O sorteio usa o splatmap: tufos onde o peso de grama é ≥ 0,45, rochas onde o peso de rocha é ≥ 0,6, e as mesmas regras de área livre da vegetação (estrada, cidade, bases, rio, trincheiras, passagem). Cada setor de 64 m tem um MultiMeshInstance3D por modelo, com origem no centro do setor, e o alcance (`visibility_range_end`) corta o gramado de longe. Folhas opacas (o material original era de mistura, mas sem canal alfa).
- **Configuração.** Aba GRÁFICOS da tela de ajustes: seletor Baixo/Médio/Ultra, salvo em `user://settings.cfg` na seção `[graficos]`. Padrão: Médio em aparelhos com 4 núcleos ou mais, Baixo nos demais. O nível vale na próxima partida (é lido ao montar o cenário), não no meio dela.
- **Sem SSR e sem ray tracing.** O pedido de Ultra pedia reflexo de tela (SSR) e ray tracing. Nenhum dos dois existe aqui: o projeto usa o renderizador **mobile**, que não tem SSR (SSR é do Forward+), e o Godot 4.6 não tem ray tracing no renderizador principal (confirmado por consulta às classes e às propriedades do Environment). O chão molhado do Ultra é um shader: as poças são lisas e escuras, e refletem só o céu, sem reflexo de cena. Para SSR de verdade seria preciso um build desktop em Forward+, que não roda no mobile do jeito que está.
- **Testes.** `comboio_qualidade_test` (reescrito para três níveis) 15/15; `comboio_graficos_test` (novo) 20/20: texturas por nível, shader, contagens de tufos e rochas (um tufo por instância), alcance e origem por setor, folhas opacas, configuração salva e lida. `comboio_vegetacao_realista_test` e `comboio_estrada_test` ajustados ao novo nome do helper `area_livre` e ao fim do corte por fração (as árvores são as mesmas em todos os níveis). Suíte completa: 15 testes e a rede, todos passaram, zero erros de script.
- **Capturas (Xvfb, fora de `res://build`).** `scratchpad/capturas_terreno/`: `baixo_grama.png`, `medio_grama.png`, `ultra_grama.png`, e as de rocha de cada nível, mais `ajustes_graficos.png` (a aba GRÁFICOS). Conferido: o Baixo é igual ao de antes; o Médio mostra as texturas reais e o gramado; o Ultra escurece o chão molhado (de 13% a 26% menos luz média que o Médio, conforme a área: 13 a 16% no gramado e 18 a 26% na rocha) e tem mais tufos e rochas.
- **Ajustes de visual feitos nas capturas.** O chão molhado saiu forte demais na primeira versão (quase todo o plano virou espelho e a cena ficou esbranquiçada, com névoa nas encostas): a poça ficou restrita às partes planas e a especularidade caiu de 0,9 para 0,6. A nota da aba GRÁFICOS passou de três linhas e cobria o checkbox de sombras.
- **Não feito / a conferir.** Não medido em aparelho: o FPS do Médio e do Ultra só foi conferido em contagem de instâncias e triângulos (`ComboioQualidade.triangulos_visiveis`), que ainda não corta por tela. As pedras e toras no Baixo continuam cilindros e esferas, como o pedido ("Baixo igual a agora"). O vento não balança o gramado (precisaria de shader no Médio, que o pedido proíbe). O APK de debug ficou com 127 MB (contra cerca de 60 MB antes desta rodada). A maior parte vem das texturas importadas, que passaram de 28 MB para 90 MB: os dois conjuntos de terreno (512 px para o Médio e 1024 px para o Ultra) entram no pacote, e os modelos CC0 e as cenas importadas somam o resto. Reduzir isso (por exemplo, um só conjunto de texturas ou resolução menor) é uma escolha de produto e não foi feito. `comboio_jogo_test` e `comboio_cenario_test` continuam usando o Baixo por padrão, e o teste de toque `settings_touch_test` já falhava antes desta rodada (confirmado no commit `d0b3a95`, em worktree).

**Rodada anterior: drone de um analógico, câmera embaixo, alcance de 3 km, marcação e drone parado**

- **Controle.** Um analógico só (`voo`, no lugar de `acelerador` e `atitude`): para cima e para baixo sobe e desce; para os lados desliza, no referencial da câmera. Para frente há o botão FRENTE, segurado, e para marcar há o botão MARCAR. Os dois são escolhas minhas: o pedido não trazia nenhum comando de avanço, e sem ele o drone não anda para frente. Arrastar na tela, fora dos controles, gira a câmera; o corpo do drone gira até o rumo dela (`drone.gd`, `girar_camera`, `_seguir_camera`). Também escolha minha: o pedido tirou o analógico da direita sem dizer como girar a câmera.
- **Voo.** O drone agora é estabilizado: a velocidade segue o comando (6 m/s na vertical, 10 m/s para os lados, 25 m/s para frente), com aceleração limitada a 15 m/s². Sem comando, ele paira. O modo acro saiu junto com os dois analógicos antigos.
- **Câmera embaixo.** `POSICAO_CAMERA` foi para (0; -0,06; 0,12): embaixo do plano das hélices, que ficam 0,09 m acima do centro do corpo. Assim as duas hélices da frente, a 60° do nariz, entram no quadro, na parte de cima. Na primeira posição tentada (-0,12 m, 0,05 m) elas ficavam a ~54° acima do eixo, fora do campo vertical de 40°; o teste geométrico pegou isso.
- **Alcance de 3 km.** Sinal cheio até 2 km (`SINAL_BOM_M`) e zero a 3 km (`SINAL_LIMITE_M`). O vídeo usa o mesmo limite (`DISTANCIA_LIMITE`). Atenção: o mapa tem 512 m, então o drone sai do mapa; não há limite de área.
- **Marcação.** MARCAR escolhe o oponente mais no centro da câmera (até cerca de 29° do eixo), a até 3 km, com a linha de visão livre (sem terreno, prédio ou árvore no meio). O carro do time B entrou no grupo `oponentes`, e é o único oponente real: o time B não tem jogador nesta tela. A HUD desenha colchetes laranja com a distância; a captura confirmou (`02_oponente_marcado.png`). Até 8 marcas por drone.
- **Parado.** Depois de uma explosão, o drone lançado de novo nasce congelado no lugar, com o aviso "PARADO · aperte um controle para voar". Um comando (analógico, FRENTE ou arrasto) tira ele de parado. O primeiro lançamento da partida não nasce parado: foi a minha leitura do pedido.
- **Testes.** `comboio_drone_test` 40/40 (reescrito para a nova API, com alcance, deslizar, frente, câmera, marcação e parado); `comboio_drone_controle_test` 19/19 (novo, no nível do jogo: analógico, FRENTE, arrasto, MARCAR, explosão e relançamento); `comboio_fpv_test` 32/32; `comboio_hud_test` 36/36; `comboio_trincheira_test` 24/24; `comboio_jogo_test` 24/24. Suíte completa: 14 testes e a rede, zero erros de script.
- **Capturas (Xvfb, fora de `res://build`).** `scratchpad/capturas_drone/01_visao_drone_camera_embaixo.png`, `02_oponente_marcado.png` e `03_drone_parado_depois_da_explosao.png`. Na 02, o alvo de teste ficou a 40 m porque um prédio a ~56 m bloqueava a linha de visão, o que mostra que o bloqueio funciona.
- **Não feito / a conferir.** A bateria continua infinita (`BATERIA_INFINITA_PADRAO = true`); com 60 s de bateria e 25 m/s, o alcance seria de ~1,5 km, então a regra de 60 s precisa de decisão sua. As toras caídas continuam cilindros. Não testado em aparelho.

**Rodada anterior: alcance do drone, árvores que abrem caminho, arbustos reais e madeira mais grossa**

- **Alcance do drone.** O sinal ficou cheio até 200 m (antes, até 120 m) e vai a zero em 400 m (antes, 320 m). O vídeo usa o mesmo limite (`video_fpv.gd`, `DISTANCIA_LIMITE`). Obstrução e zona de interferência continuam valendo. `comboio_fpv_test`: 200 m com sinal cheio, 300 m com metade, 400 m sem sinal.
- **Árvores que abrem caminho.** Cada árvore tem uma área de toque no tronco (`vegetacao.gd`, `_ao_tocar`, `derrubar`). Quando o personagem ou o carro encosta, a árvore tomba para longe de quem encostou (0,8 s) e some depois de 1,2 s; o tronco deixa de bloquear. O drone e as peças não derrubam. A área só enxerga a camada do personagem (2) e a do carro (1); sem a camada 2 na máscara, o toque não funcionava, e o teste de física pegou isso. A qualidade gráfica não faz a árvore caída reaparecer (`qualidade.gd`).
- **Arbustos reais.** As esferas de arbusto saíram. Entraram três modelos CC0 do Poly Haven (Shrub 02, Shrub 03 e Wild Rooibos Bush), reduzidos no Blender a 1500 triângulos cada e juntados numa malha só, em `assets/vegetacao/arbustos_cc0/` (licença em `LICENCA.txt`). Continuam sem colisão, como antes. No mapa de teste são 404 arbustos.
- **Madeira mais grossa.** Tronco e galhos ficam 1,5 vez mais largos em XZ (`FATOR_MADEIRA`), numa malha gerada uma vez por variante; folhas e galhos finos não mudam. A colisão do tronco foi de 0,16 m para 0,24 m de raio. Teste: a razão entre o raio da madeira nova e o da original é 1,5.
- **Números.** 254 árvores (antes 227: o sorteio mudou porque agora cada arbusto puxa um sorteio a mais). Triângulos da vegetação no Ultra: cerca de 4,2 milhões, somando árvores e arbustos (medido no teste).
- **Fontes.** O Kenney (kenney.nl) foi bloqueado pelo proxy (403) e não foi usado: a política do proxy não permite contornar a negativa. A API do Poly Haven não traz o campo de licença; os assets são CC0 segundo o site, a conferir.
- **Testes.** `comboio_vegetacao_realista_test`: 19/19, com um corpo na camada do personagem derrubando a árvore pela física. `comboio_fpv_test`: 32/32. Suíte completa: ver o commit.
- **Não feito / a conferir.** As toras caídas ainda são cilindros (`CylinderMesh`, em `Toras`); não foram trocadas. A queda pelo carro não foi testada com física, só pela máscara. Não testado em aparelho. Capturas no Xvfb em `scratchpad/capturas_arbustos`: arbustos, árvore de pé, tombando e caída.

**Rodada anterior: botão DRONE a pé e trincheiras com suporte de drone**

- **Botão DRONE a pé.** Aparece no HUD a pé. Um toque lança o drone de cima do personagem (2,5 m) e abre a visão em primeira pessoa no lugar do HUD a pé; o personagem fica parado enquanto o drone voa. VOLTAR devolve o HUD a pé, e o drone segue no ar. DRONE de novo reabre a visão do drone que já voa, sem criar outro: só existe um drone por vez. Código: `comboio_jogo.gd` (`_usar_drone`, `_abrir_visao_drone`, `_fechar_visao_drone`, `_voltar_a_pe`) e o botão `drone` em `hud.gd`.
- **Trincheiras.** Duas por base, quatro no mapa (`trincheira.gd`, `ComboioTrincheira`; colocadas em `cenario.gd`). Cada uma é um anel de terra de 2 m de altura, com raio interno de 2,2 m e uma abertura de cerca de 1 m virada para a base. No centro, um suporte de 0,8 m de altura, de onde o drone nasce dentro do anel. Os lugares são planos (a borda do anel não varia mais de 0,35 m em relação ao centro), ficam fora do asfalto (com 10 m de folga do eixo), da cidade, do rio e do túnel, e a 14 m uns dos outros. A vegetação não nasce a até 9 m do centro de cada trincheira.
- **Rádio dentro da trincheira.** O controle sai da altura da cabeça (1,5 m). Com o drone baixo, o anel bloqueia o sinal; ao subir acima da borda, o sinal volta. O teste confere o bloqueio com um raio contra o anel.
- **Correções feitas durante o trabalho.** (1) A regra de distância da estrada usava o acostamento de 30 m; como a estrada nasce no centro de cada base, ela proibia as bases inteiras. A regra virou "fora do asfalto, com 10 m de folga". (2) As paredes e a plataforma do suporte não tinham colisão: o colisor estava dentro de um nó intermediário, e a física não o via. Agora a forma é filha direta do corpo.
- **Testes.** `tests/comboio_trincheira_test.gd`: 24/24. Suíte completa: todos os testes passam, inclusive a rede (três processos), e nenhum log tem erro de script. Os sinalizadores de uso infinito e bateria infinita do drone seguem ligados para teste (`lancador_drone.gd`, `drone.gd`).
- **Capturas (Xvfb, não é aparelho).** Em `scratchpad/capturas_trincheira`: o drone a pé, fora da trincheira; o drone no suporte, dentro dela; e o HUD a pé com o drone no ar.
- **Não feito / a conferir.** Não testado em aparelho. Na captura do drone dentro da trincheira aparece um volume rosa no canto superior esquerdo, provavelmente parte do personagem; não investigado. Medido só headless e nas capturas.

**Rodada de antes: drone com modelo CC0 e vídeo FPV**

- **Modelo.** Hexacóptero de pulverização de Kayque Rotondo (repositório `kayquer/scitizia-agro-64`, CC0 1.0, `modelos/drone_de_pulverizacao.glb`), em `assets/drones/hexacoptero_cc0/` com `LICENCA.txt`. A malha original é uma peça só; as seis hélices foram separadas em nós `helice_0` a `helice_5` (origem no motor), por ilhas de vértices conectadas. Nenhum triângulo foi criado ou removido (844 no total). Escala 0,2, cerca de 0,6 m de envergadura; o nariz do modelo fica virado para a frente do jogo.
- **Câmera.** Primeira pessoa, acima do quadro e um pouco atrás das hélices da frente, FOV 80 na vertical. A posição veio da geometria do modelo e foi conferida nas capturas. Pelo teste, as duas hélices da frente caem dentro do quadro em 16:9 e em 2340x1080, na metade de baixo e fora do centro.
- **Hélices.** Giram em torno do motor, de 30 a 55 rad/s conforme o acelerador. Vizinhas giram em sentidos opostos. Sem controle, param de acelerar.
- **Vídeo (`shaders/video_analogico.gdshader`, uma passada).** Desfoque leve (0,6 px com sinal bom, até 2 px sem sinal), barril de lente grande-angular, vinheta, contraste e saturação, tom ciano-quente, linhas de varredura, chuvisco, piscadas e tremor. Os números vêm de `ComboioVideoFpv.parametros()` (`scripts/comboio/video_fpv.gd`), uma função pura.
- **Preto e branco.** Liga com sinal abaixo de 0,4 ou com luz do cenário abaixo de 0,35. O cenário não tem ciclo de dia e noite: `LUZ_CENARIO` fica em 1,0 como gancho. Na prática, o P&B só aparece com sinal fraco.
- **Sinal dinâmico.** O chuvisco cresce com a distância (até 320 m). Zona de interferência na cidade, centro em (330, 300): cheia até 55 m do centro, zero a partir de 85 m, com borda suave, e corta metade do sinal. Obstáculo continua cortando para 35%. Choque com qualquer corpo acende um pulso (`registrar_impacto`) que decai em uns 0,4 s e faz o vídeo tremer e chiar.
- **OSD.** O HUD do drone já tinha bateria, sinal (barras e %), vínculo e altitude. Acrescentei a distância até o controle, logo abaixo do vínculo. Valores reais numa captura: bateria 100%, altura 24,3 m, velocidade 13,0 m/s, distância 267 m, sinal 26%, vínculo 30/30.
- **Testes.** `tests/comboio_fpv_test.gd`: 29/29 (modelo e seis hélices, duas da frente no quadro, giro em sentidos opostos, sinal e zona de interferência, faixas dos parâmetros, uniformes do shader, pulso de choque). Suíte `tests/comboio_suite.sh`: os 12 testes de script e o teste de rede passaram, sem erro de script. Por teste: terreno 13/13, cenário 15/15, estrada 13/13, veículo 9/9, drone 27/27, partida 32/32, qualidade 6/6, HUD 36/36, jogo 24/24, movimento 6/6, vegetação 8/8, FPV 29/29.
- **Capturas (Xvfb, renderização por software; não é aparelho).** Fora do projeto, em `scratchpad/capturas_fpv/`: sinal bom com e sem HUD, acelerando, sinal fraco (261 m), choque e zona da cidade.

**Limites desta rodada**

- Nada medido em aparelho. O custo do shader (cinco amostras de desfoque, barril, ruído) e o FPS são desconhecidos; o requisito de leveza não foi medido.
- Na captura da zona da cidade o controle não saiu do lugar (o teleporte do jogador não pegou), então ela mostra só o caso sem sinal. O sinal parcial com zona de interferência está no teste: a 67 m do controle, com zona cheia, o sinal cai a 0,5.
- Na captura de sinal fraco e nas seguintes, o HUD a pé aparece por cima porque o script de captura religou um painel. É artefato da captura, não do jogo.
- As hélices da frente aparecem nas laterais, meio para baixo, e não exatamente nos cantos; parte das pás sai do quadro.
- Sem ciclo de dia e noite, o P&B por pouca luz existe só como gancho (`LUZ_CENARIO`).

**Rodada seguinte (2026-12-04): escada, parede, drone, rádio, carro e árvores**

- **Escada.** O personagem sobe degraus de até 0,3 m (`player.gd`). Teste com escada de cinco degraus de 0,2 m e plataforma de 1 m.
- **Parede.** A corrida automática para ao bater de frente numa parede, e o personagem deixa de correr "de costas".
- **Drone para teste.** Uso infinito e bateria que não descarrega (`USO_INFINITO_PADRAO` e `BATERIA_INFINITA_PADRAO` em `true`). Com as flags em `false`, valem as regras: um drone por jogador por partida e 60 s de bateria.
- **Rádio de 5.8 GHz.** Sinal cheio até 120 m do controle e zero a partir de 320 m; 35% atrás de terreno ou tronco. Sem sinal por 3 s, o drone perde o controle e cai. Vídeo analógico em `shaders/video_analogico.gdshader`, com chuvisco e falhas conforme o sinal, e "SEM SINAL" com sinal zero. O HUD mostra a bateria em % no lugar do timer.
- **Carro.** Carroceria com textura CC0 (Poly Haven, Blue Metal Plate, em `assets/texturas/chapa_azul/`), projeção triplanar; as rodas mantêm o material original.
- **Árvores.** Searsia lucida (Poly Haven, CC0), em `assets/vegetacao/arvores_realistas/`. O modelo original tinha 17,9 MB e sete variantes, com até 113 mil triângulos cada; o recorte usado tem três variantes, 1,9 MB e 41 mil triângulos, escaladas para cerca de 5 m. São 227 árvores em nós individuais com LOD automático (MultiMesh não tem LOD), cada uma com tronco de colisão em cilindro e folhas e galhos com vento (`shaders/vento_folhas.gdshader`). O pinheiro (`pine_sapling_small`) foi baixado e descartado: cerca de 130 mil triângulos por árvore.
- **Qualidade.** O corte de vegetação agora controla as árvores individuais. No Ultra, a soma dos triângulos LOD0 das árvores visíveis dá 3,2 milhões; o LOD reduz isso a distância, mas não foi medido em aparelho.
- **Capturas (Xvfb, não é aparelho).** Ficaram fora do projeto: `res://build` era importado pelo Godot e inflava o APK em cerca de 10 MB.

**Testes desta rodada**

Suíte `tests/comboio_suite.sh`: 12 de 12 passaram, sem erro de script.

| Teste | Resultado |
|---|---|
| `comboio_terreno_test` | 13/13 |
| `comboio_cenario_test` | 15/15 |
| `comboio_estrada_test` | 13/13 |
| `comboio_veiculo_test` | 9/9 |
| `comboio_drone_test` | 27/27 |
| `comboio_partida_test` | 32/32 |
| `comboio_qualidade_test` | 6/6 |
| `comboio_hud_test` | 36/36 |
| `comboio_jogo_test` | 24/24 |
| `player_movimento_test` (novo na suíte) | 6/6 |
| `comboio_vegetacao_realista_test` (novo) | 8/8 |
| `comboio_rede` (três processos) | passou |

**Limites desta rodada**

- Nada foi medido em aparelho: custo das árvores, do vento e do vídeo analógico é desconhecido.
- Os 3,2 milhões de triângulos do Ultra são um teto (LOD0 de todas as visíveis), não a carga real.
- Só três variantes de uma espécie, todas com cerca de 5 m. Não há derrubada de árvore.
- Colisão do drone com árvore detona a carga, como com o terreno.

**APK desta rodada:** `build/prototipo.apk`, 69.917.360 bytes, debug, exportado com `--export-debug`. O APK anterior (67.380.207 bytes) foi exportado antes dessa limpeza; não conferi se ele também levava capturas. O erro "No project icon specified" continua, por ser pré-existente. Não foi instalado nem executado em aparelho.

**O que existe agora**

- **Personagem a pé.** O personagem do treinamento (`Player`, com os mesmos controles e a mesma HUD do 8v8, com os botões PEGAR, INSTALAR e ENTRAR) anda armado pelo mapa. Na tela local, o jogador é o time A.
- **Duas bases, dois carros.** A base A e a base B têm cada uma um carro quebrado. Cada carro é montado virado para a base inimiga.
- **Cinco peças.** Bateria, bobina, combustível, alternador e radiador, espalhadas com semente fixa (1234). O primeiro time que instala as cinco define o carro, e o outro time não pode usar as peças. Ligar exige as cinco no carro do time. Vence quem leva o carro ligado até 14 m da base inimiga. Sem vencedor em 900 s, empate.
- **Carro.** Modelo `assets/veiculos/suv_kenney.glb`, do Kenney Car Kit, CC0 (licença em `assets/veiculos/LICENCA_kenney_car_kit.txt`). **É um SUV, não um Jeep.** Física: `RigidBody3D` com quatro suspensões por raio (mola 24000, amortecedor 3000), rodas que giram com o chão, massa de 1100 kg e centro de massa baixo. Para entrar, o personagem anda até a porta em 0,7 s e some, e o carro passa a ser controlado. Não há animação de entrada própria.
- **Estrada.** Asfalto plano de 518 m, de (96, 96) a (416, 416), com 4 m de meia-largura (`scripts/comboio/estrada.gd`). Os acostamentos têm 30 m, com inclinação limitada a 0,6. Medido: até 0,76 nos primeiros 10 m do acostamento. Mais longe, o terreno natural não é controlado (1,86 medido longe da estrada). Vegetação e cidade ficam fora da faixa.
- **Minimapa.** Mostra a estrada, as bases A e B, os carros com a direção e o jogador local (`scripts/comboio/minimapa.gd`).

**Testes da etapa 12**

Suíte `tests/comboio_suite.sh`: todos passaram, sem erro de script.

| Teste | Resultado |
|---|---|
| `comboio_terreno_test` | 13/13 |
| `comboio_cenario_test` | 15/15 |
| `comboio_estrada_test` (novo) | 13/13 |
| `comboio_veiculo_test` | 9/9 |
| `comboio_drone_test` | 20/20 |
| `comboio_partida_test` | 32/32 |
| `comboio_qualidade_test` | 6/6 |
| `comboio_hud_test` | 36/36 |
| `comboio_jogo_test` (personagem, minimapa, troca de carro) | 24/24 |
| `comboio_rede` (três processos) | passou |

Rede: o cliente A (motorista) pega e instala as cinco peças, liga o carro e o leva até a base B, vencendo com o carro a 8,77 m/s. O cliente B recebe as recusas do servidor: pegar longe, ligar sem peças e dirigir sem ser o motorista. Silêncio do servidor conta como falha, não como recusa.

**Correções feitas nesta etapa**

- O teste de rede tinha peças a 2,4–2,75 m do motorista, fora do alcance de pegar (2,5 m, em 3D). O motorista nunca conseguia montar o carro. As cinco peças agora ficam a até 1,9 m. Foi acrescentada uma sexta peça, a "isca", a 6 m, só para testar a recusa; ela não é obrigatória.
- As recusas do cliente B eram checadas depois do fim da partida e passavam por timeout, sem resposta do servidor. Agora são feitas no começo da partida e exigem resposta com `ok = false`.

**Limites**

- Não há tela online para jogadores a pé: o protocolo de rede existe, a tela não.
- O time B não tem humano na tela local, e não há bots.
- O servidor não simula o movimento a pé: a posição é a que o cliente informa, limitada a 12 m/s.
- Física e rota foram medidas só em headless. No teste de rede, o carro percorre os últimos 30 m até a base B. A estrada inteira não foi dirigida numa partida.
- Nada foi testado em aparelho, nem o toque.
- O carro é um SUV, não um Jeep.
- Numa captura de cima apareceu uma faixa escura no sentido norte–sul, perto de x≈293, z≈307–385. Não foi verificada.
- A licença Kenney não entra no APK, porque o export não inclui arquivos `.txt`. Ela está no repositório. CC0 não exige atribuição.
- Diagnóstico, fora da suíte: `tests/comboio_carro_medicao.gd` e `tests/comboio_carro_assento.gd`.

**APK**

`build/prototipo.apk`, 67.380.207 bytes, debug, exportado com `--export-debug`. O erro "No project icon specified" continua, por ser pré-existente. Não foi instalado nem executado em aparelho.

---

## 1. O que foi implementado (até a etapa 11)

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
| 11. HUD de toque e partida local | Parcial | ver último commit de `teste/godot` | HUD do caminhão e do drone (`hud_comboio.gd`), analógicos com zona morta (`controle_toque.gd`), partida local ligada à HUD (`comboio_jogo.gd`, `scenes/comboio.tscn`) e cartão COMBOIO no lobby. Toque não testado em aparelho |

## 2. Arquivos criados

Comparado com o backup `344e278`: **391 arquivos novos e nenhum existente alterado até a etapa 10.** Na etapa 11 foram alterados `scripts/lobby.gd` e `tests/lobby_test.gd` (cartão COMBOIO), e acrescentados `scenes/comboio.tscn`, `scripts/comboio/comboio_jogo.gd`, `controle_toque.gd` e `hud_comboio.gd` (com seus `.uid`), e `tests/comboio_hud_test.gd`, `tests/comboio_jogo_test.gd` e `tests/comboio_hud_captura.gd`.

- `addons/zylann.hterrain/`: 330 arquivos (HTerrain, MIT, com `LICENSE.md`).
- `scripts/comboio/`: 28 arquivos (14 scripts `.gd` e seus `.uid`): `cenario`, `cidade`, `drone`, `explosao`, `lancador_drone`, `partida`, `peca`, `qualidade`, `rede`, `terreno_comboio`, `terreno_gerador`, `tunel`, `vegetacao`, `veiculo`.
- `tests/`: 12 arquivos do Comboio (`comboio_*_test.gd`, `comboio_rede_servidor.gd`, `comboio_rede_cliente.gd`, `comboio_rede.sh`, `comboio_qualidade_medicao.gd`, `comboio_*_captura.gd`), mais `comboio_suite.sh` (criado nesta etapa).
- `tests/deitado_tiro_test.gd.uid`: arquivo de importação do Godot de um teste que já existia. Entrou no histórico do Comboio por engano. Não tem efeito; deixei como está.
- `docs/comboio_fantasma/`: auditoria, pesquisa, progresso, três sondas de pesquisa e este relatório.

## 3. Arquivos modificados

Na etapa 10 nenhum arquivo que já existia foi modificado. Na etapa 11 foram modificados `scripts/lobby.gd` (lista de modos e cartão COMBOIO) e `tests/lobby_test.gd` (um teste a mais para o modo comboio). Dentro dos arquivos do Comboio, mudaram também `drone.gd` (câmera em primeira pessoa), `partida.gd` (consulta da peça carregada, usada pela HUD) e `veiculo.gd` (soltar o reparo quando o jogador tira o dedo). `project.godot`, `export_presets.cfg` e `.gitignore` continuam iguais ao backup.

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

Assets do próprio jogo: as texturas PBR, árvores, prédios e o terreno são gerados pelo código do projeto. Desde a etapa 12, o carro é um modelo importado (Kenney Car Kit, CC0, ver seção 0). Não há som nem textura importados.

Pendência herdada: `assets/characters/superhero_male` e `superhero_female` não têm licença registrada.

## 8. Testes executados (tabela da etapa 11; os valores atuais estão na seção 0)

Todos rodados nesta etapa, em 2026-12-03, pelo runner `tests/comboio_suite.sh`:

| Teste | Tipo | Resultado |
|---|---|---|
| `comboio_terreno_test` | headless (SceneTree) | 13/13 |
| `comboio_cenario_test` | headless | 15/15 |
| `comboio_veiculo_test` | headless | 29/29 |
| `comboio_drone_test` | headless | 20/20 |
| `comboio_partida_test` | headless | 18/18 (depois de remover avisos de RID vazado ao sair) |
| `comboio_qualidade_test` | headless | 6/6 |
| `comboio_hud_test` | headless | 36/36 (formatação, analógico, layout das duas telas, sinais dos toques) |
| `comboio_jogo_test` | headless | 25/25 (partida local: peças, ignição, direção, freio, drone, reparo e vitória) |
| `comboio_rede.sh` | três processos: servidor e dois clientes, em 127.0.0.1 | Passou. Cliente A: 10 verificações OK, 0 falhas. Cliente B: 8 verificações OK, 0 falhas. Servidor: vencedor = time A, placar {0: 1, 1: 0} |
| Importação do projeto inteiro | `--headless --import` | Saída 0, sem erro de script |

Resultado do runner na etapa 11: **TODOS OS TESTES PASSARAM** (oito testes headless, mais a rede com três processos), e nenhum log tem `SCRIPT ERROR` ou `Parse Error`. O `lobby_test` também passou (12 verificações). A etapa 10 tinha seis testes headless; os dois novos são da HUD e da partida local.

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
- **APK:** 67 MB (67.284.763 bytes) na etapa 11, versão 0.1.0, pacote `com.devfraco.prototipo`, modo debug. A tabela acima é da etapa 9, medida antes da HUD; a HUD nova não foi medida em desempenho.

## 10. Problemas que ainda precisam de atenção (lista da etapa 11; a seção 0 traz o que mudou)

### Checklist do prompt

| Item | Estado |
|---|---|
| Veículo dirigível | Feito: teste por código e controle de toque (analógico) na HUD |
| Dano acumulado | Feito (4 zonas de dano) |
| Explosão | Feito (raio, dano linear, cobertura) |
| Peças ejetadas | Feito |
| Marcadores no mapa | **Não feito** |
| Recuperação após explosão | **Não feito**: caminhão destruído não é reconstruído |
| Reparo apenas com veículo parado | Feito (testado no servidor e no teste de veículo) |
| Extração e vitória imediata | Feito no servidor (teste de três processos) |
| Drone: um uso por jogador por partida | Feito |
| Drone: bateria de 60 s | Feito |
| Drone: câmera FPV | Feita. Capturada no Xvfb sem a faixa escura do corpo; não verificada em aparelho |
| Drone: controle mobile | Feito na HUD (analógicos de acelerador e atitude, DETONAR, VOLTAR). Toque real não testado |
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
| Controles mobile | HUD de toque para caminhão e drone, com analógicos e botões. Testada por código e por captura; toque real em aparelho não testado |
| Desempenho medido | Parcial: só renderização por software |
| Exportação Android testada | Parcial: o APK foi gerado de novo na etapa 11 e contém os scripts e a cena do Comboio, mas **não foi instalado nem executado** em aparelho |

### Jogo e mapa

- **Partida local (etapa 11)**: o jogador não anda a pé: fica sempre dentro do caminhão e só pega peça a até 2,5 m dele. O time B existe nas regras, mas não tem jogadores. O JOGAR do lobby ainda entra no último modo escolhido (começa em treinamento). Quando o vínculo do drone acaba, ele cai e pode explodir se bater rápido.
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

- **Enviado.** A branch `teste/godot` foi enviada para `origin` (`Dev-Fraco/Godot-Mobile`), a pedido do usuário, como avanço direto de `344e278` até `0d1becc`. A etapa 11 está no último commit da branch.
- A sessão tem como branch de desenvolvimento `ccr-dfbe53e0-sfag3m`, do repositório `Dev-Fraco/Jogo-caminhoes`. Esse repositório não recebeu nada: o envio foi para `teste/godot` do `Dev-Fraco/Godot-Mobile`, conforme o pedido.
- Nenhum pull request foi criado.

---

## Como reproduzir

```
GODOT=<caminho do binário Godot 4.6> bash tests/comboio_suite.sh
GODOT=<caminho do binário Godot 4.6> godot --headless --path . --export-debug "Android" build/prototipo.apk
xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-method gl_compatibility -s res://tests/comboio_qualidade_medicao.gd
```

Logs da última execução do runner: `build/comboio_logs/`. O APK fica em `build/prototipo.apk`, que é ignorado pelo git.
