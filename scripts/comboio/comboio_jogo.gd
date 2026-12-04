class_name ComboioJogo
extends Node3D
## Partida local do Comboio Fantasma no celular. Você é o jogador do time A, que começa na base A. Anda a pé com o
## personagem do treinamento (mesmos controles), pega as peças espalhadas no mapa, instala no carro da sua base, entra
## nele e dirige até a base B. O time B não tem jogador nesta tela: o jogo em rede (rede.gd) ainda não tem tela de jogo.
## As regras são as de ComboioPartida, as mesmas que o servidor usa.

const LOBBY := "res://scenes/lobby.tscn"
const PLAYER_SCENE := preload("res://scenes/player.tscn")
const SEMENTE := 1234
const JOGADOR := 0
const TIME_A := 0
const TIME_B := 1
const MARCADOR_TIME_B := 1
const N_BOTS_B := 4                              # bots do time B (o inimigo); o time A é só o jogador
const ID_BOT_BASE := 10                          # ids dos bots: 10, 11, 12, 13
const ALTURA_DRONE := 2.5
## O cenário não tem ciclo de dia e noite: 1 = dia. Abaixo de ComboioVideoFpv.LUZ_ESCURO o vídeo do drone vai a P&B.
const LUZ_CENARIO := 1.0
const VELOCIDADE_CAMERA := 6.0
const CAMERA_ATRAS := Vector3(0.0, 3.6, -9.0)    # no referencial do carro (a frente é +Z)
const DISTANCIA_ENTRAR := 4.0                    # m, do centro do carro até o jogador para entrar
const TEMPO_ENTRAR := 0.7                        # s, o personagem anda até a porta e some dentro do carro
const SAIDA_CARRO := Vector3(1.6, 0.0, 0.4)      # lado de fora da porta do motorista, no referencial do carro
const LIMITE_PARADO := 1.0                       # m/s: abaixo disso dá para sair do carro
const BOTOES_A_PE := ["fire", "aim", "sprint", "crouch", "jump", "reload", "prone", "pegar", "instalar", "entrar", "drone"]
const COR_TIME := [Color(0.35, 0.75, 1.0), Color(1.0, 0.45, 0.35)]
# Sinais dos comandos. Medidos no teste comboio_veiculo_test.gd: cada um faz o veículo girar para o lado do analógico.
const SINAL_VOLANTE := 1.0

var cenario: ComboioCenario
var carros: Array = []                  # [carro do time A (base A), carro do time B (base B)]
var pecas: Array = []                   # ComboioPeca espalhadas no mapa (a lista viva fica em partida.pecas_soltas)
var partida: ComboioPartida
var drone: ComboioDrone
var _video: ColorRect                    # vídeo analógico do drone: chuvisco e piscadas quando o sinal cai
var player: Player
var hud_carro: ComboioHud               # painel e comandos do carro
var hud_pe: Hud                         # controles do personagem a pé (os mesmos do treinamento)
var minimapa: ComboioMinimapa
var aviso: Label
var modo: int = ComboioHud.Modo.CAMINHAO
var em_carro := false
var entrando := false
var _cam: Camera3D
var _cam_pronta := false
var _analogicos := {}
var _avante := false                    # botão FRENTE do drone segurado
var _houve_explosao := false            # depois de uma explosão, o drone lançado de novo nasce parado
var _fim_mostrado := false
var _aviso_t := 0.0
var replay: ComboioReplay                # replay da explosão do drone: pausa a partida enquanto roda
var abates_drone := 0                    # bots mortos pela explosão do drone do jogador, nesta partida
var _abate_label: Label                  # aviso "ABATE" com o nome do bot
var _abate_t := 0.0
var _abate_nomes := PackedStringArray()
var _visivel_jogador_antes := true
var _col_camada := 0
var _col_mascara := 0
## Bots do time B (o inimigo). Não têm drone: só o jogador lança.
var bots: Array = []                     # ComboioBot
var equipe_b := ComboioEquipeBots.new()  # memória compartilhada do time B (avistamentos, sons, peças reservadas)
var navegacao := ComboioNavegacaoPe.new()
var _tiros_vistos := 0                   # tiros do jogador já ouvidos pelos bots


func _ready() -> void:
	_montar_luz_e_ceu()
	cenario = ComboioCenario.new()
	cenario.construir(SEMENTE, true, _nivel_graficos())
	add_child(cenario)
	partida = ComboioPartida.new()
	_montar_carros()
	_montar_pecas()
	_montar_jogador()
	partida.entrar(JOGADOR, TIME_A)
	partida.entrar(MARCADOR_TIME_B, TIME_B)
	partida.atualizar_posicao(JOGADOR, _posicao_jogador())
	partida.atualizar_posicao(MARCADOR_TIME_B, _base_do_time_b())
	_montar_bots()
	partida.iniciar(carros[TIME_A], carros[TIME_B])
	_montar_interface()


func _process(delta: float) -> void:
	if not navegacao.pronta():
		navegacao.construir_passo(700)   # a grade dos bots é montada em partes, para não travar o quadro
	if partida.fase == ComboioPartida.Fase.ENCERRADA:
		_mostrar_fim()
	partida.atualizar_posicao(JOGADOR, _posicao_jogador())
	partida.avancar(delta)
	_ouvir_tiros()
	_checar_nocaute()
	_escolher_motorista_b()
	if drone != null and is_instance_valid(drone):
		# o controle fica na altura da cabeça; a zona de interferência depende de onde o drone está
		drone.atualizar_radio(_posicao_jogador() + Vector3.UP * 1.5, delta, ComboioVideoFpv.interferencia_em(drone.global_position))
	_atualizar_video()
	if drone != null and is_instance_valid(drone):
		replay.gravar(_quadro_do_replay())   # o voo fica gravado para o replay da explosão
	if em_carro and modo == ComboioHud.Modo.CAMINHAO:
		_aplicar_caminhao()
	# o drone responde na visão dele, esteja o jogador no carro ou a pé
	if modo == ComboioHud.Modo.DRONE:
		_aplicar_drone()
		_checar_drone()
	if em_carro:
		_atualizar_camera(delta)
		hud_carro.atualizar_caminhao(_estado_carro())
	if em_carro or modo == ComboioHud.Modo.DRONE:
		hud_carro.atualizar_drone(_estado_drone())
	# o carro do time B fica parado, com o freio puxado, até um bot entrar nele para dirigir
	if not _bot_esta_dirigindo():
		carros[TIME_B].dirigir(0.0, 0.0, 1.0)
	_atualizar_minimapa()
	if _aviso_t > 0.0:
		_aviso_t -= delta
		if _aviso_t <= 0.0:
			aviso.visible = false
	if _abate_t > 0.0:
		_abate_t -= delta
		if _abate_t <= 0.0:
			_abate_label.visible = false


# ---------- entrada (botões do HUD; os testes chamam estas funções direto) ----------

## Botões do personagem a pé: pegar, instalar e entrar. Os outros são do Player (o HUD os repassa).
func acao_a_pe(id: String) -> void:
	match id:
		"pegar":
			_pegar()
		"instalar":
			_instalar()
		"entrar":
			_entrar()
		"drone":
			_usar_drone()


## Botões do carro: ligar, reparar, drone, detonar, voltar, sair.
func pressionar_acao(id: String) -> void:
	match id:
		"frente":
			_avante = true
		"marcar":
			_marcar_oponente()
		"ligar":
			_ligar_ou_desligar()
		"reparar":
			_tentar_reparo()
		"drone":
			_usar_drone()
		"detonar":
			_detonar()
		"voltar":
			_voltar()
		"sair":
			_sair()
		"menu":
			get_tree().change_scene_to_file(LOBBY)


func soltar_acao(id: String) -> void:
	if id == "frente":
		_avante = false
	if id == "reparar" and is_instance_valid(meu_carro()):
		meu_carro().parar_reparo()


func definir_analogico(id: String, valor: Vector2) -> void:
	_analogicos[id] = valor


# ---------- montagem ----------

## Nível de gráficos de Configurações (Settings.graficos). Sem Settings (testes soltos), o padrão do aparelho.
func _nivel_graficos() -> int:
	var st := get_node_or_null("/root/Settings")
	if st == null:
		return ComboioQualidade.nivel_inicial()
	return int(st.get("graficos"))


func _montar_luz_e_ceu() -> void:
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-50.0, -35.0, 0.0)
	add_child(sol)
	var ambiente := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	ambiente.environment = env
	add_child(ambiente)


## Um carro por base, cada um de frente para a base inimiga.
func _montar_carros() -> void:
	for time in ComboioPartida.TIMES:
		var origem: Vector2 = ComboioPartida.base_do_time(time)
		var destino: Vector2 = ComboioPartida.base_inimiga(time)
		var direcao := destino - origem
		var c := ComboioVeiculo.new()
		c.construir()
		c.rotation.y = atan2(direcao.x, direcao.y)
		c.position = Vector3(origem.x, cenario.terreno.altura_em(origem.x, origem.y) + 0.6, origem.y)
		add_child(c)
		carros.append(c)
		c.explodiu.connect(_carro_explodiu.bind(time))
		if time != TIME_A:
			c.add_to_group(&"oponentes")   # o drone pode marcar o carro do time adversário


## As cinco peças, nas posições sorteadas com a semente (nunca na pista, nas bases, na cidade nem no rio).
func _montar_pecas() -> void:
	var g: ComboioTerrenoGerador = cenario.terreno.gerador
	for par in ComboioPartida.sortear_pecas(SEMENTE, g):
		var p := ComboioPeca.new()
		p.construir(par[0])
		add_child(p)
		var xz: Vector2 = par[1]
		p.global_position = Vector3(xz.x, cenario.terreno.altura_em(xz.x, xz.y) + 0.5, xz.y)
		partida.adicionar_peca(p)
		pecas.append(p)


func _montar_jogador() -> void:
	player = PLAYER_SCENE.instantiate() as Player
	add_child(player)
	player.global_position = _ponto_ao_lado_do_carro(carros[TIME_A], Vector3(-3.0, 0.0, 0.0))
	# nocauteado, o jogador reaparece na própria base (sem isso, ele voltaria ao ponto de partida do mapa de treino)
	player.renascimentos = [_ponto_da_base(TIME_A)]
	_col_camada = player.collision_layer
	_col_mascara = player.collision_mask
	player.cam_rig.camera.make_current()


func _montar_interface() -> void:
	# vídeo analógico do drone: camada 0, entre a imagem 3D e a HUD (camada 1)
	var camada_video := CanvasLayer.new()
	camada_video.layer = 0
	add_child(camada_video)
	_video = ColorRect.new()
	_video.set_anchors_preset(Control.PRESET_FULL_RECT)
	_video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/video_analogico.gdshader")
	_video.material = material
	_video.visible = false
	camada_video.add_child(_video)
	var camada := CanvasLayer.new()
	add_child(camada)
	hud_pe = Hud.new()
	hud_pe.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_pe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	camada.add_child(hud_pe)
	hud_pe.bind(player)
	hud_pe.set_squad([])
	hud_pe.so_botoes(BOTOES_A_PE)
	hud_pe.button_changed.connect(_botao_a_pe)
	hud_carro = ComboioHud.new()
	hud_carro.set_anchors_preset(Control.PRESET_FULL_RECT)
	camada.add_child(hud_carro)
	hud_carro.acao_pressionada.connect(pressionar_acao)
	hud_carro.acao_solta.connect(soltar_acao)
	hud_carro.analogico_mudou.connect(definir_analogico)
	hud_carro.olhar_arrastado.connect(_olhar_drone)
	_cam = Camera3D.new()
	_cam.fov = 70.0
	add_child(_cam)
	minimapa = ComboioMinimapa.new()
	minimapa.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	camada.add_child(minimapa)
	aviso = Label.new()
	aviso.set_anchors_preset(Control.PRESET_CENTER_TOP)
	aviso.offset_top = 150.0
	aviso.offset_left = -320.0
	aviso.offset_right = 320.0
	aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aviso.add_theme_font_size_override("font_size", 26)
	aviso.add_theme_color_override("font_color", Color(1.0, 0.95, 0.7))
	aviso.visible = false
	camada.add_child(aviso)
	_abate_label = Label.new()
	_abate_label.set_anchors_preset(Control.PRESET_CENTER)
	_abate_label.offset_left = -360.0
	_abate_label.offset_right = 360.0
	_abate_label.offset_top = -150.0
	_abate_label.offset_bottom = -30.0
	_abate_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_abate_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_abate_label.add_theme_font_size_override("font_size", 40)
	_abate_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.25))
	_abate_label.visible = false
	camada.add_child(_abate_label)
	replay = ComboioReplay.new()
	add_child(replay)
	replay.concluiu.connect(_depois_do_replay)
	_trocar_para_a_pe()


func _botao_a_pe(id: String, down: bool) -> void:
	if down:
		acao_a_pe(id)


# ---------- bots do time B ----------

## Monta os bots do time B na base B. Entram na partida como os jogadores (mesmas regras de peça, carro e alcance), mas
## não têm drone. A grade de caminhos a pé é montada depois, ignorando carros e peças, que se mexem.
func _montar_bots() -> void:
	var base_b: Vector2 = ComboioPartida.base_do_time(TIME_B)
	for i in N_BOTS_B:
		var b := ComboioBot.new()
		var id := ID_BOT_BASE + i
		var ponto := base_b + Vector2(-4.0 + 3.0 * float(i), -3.0 - 2.0 * float(i % 2))
		b.name = "Bot%d" % (i + 1)
		b.configurar(self, id, TIME_B, ponto, SEMENTE + 101 * (i + 1))
		b.position = Vector3(ponto.x, cenario.terreno.altura_em(ponto.x, ponto.y), ponto.y)
		add_child(b)
		b.add_to_group(&"oponentes")   # o drone marca o bot como marca um carro inimigo
		partida.entrar(id, TIME_B, true)
		partida.atualizar_posicao(id, b.global_position)
		bots.append(b)
	var excluir: Array[RID] = []
	for c in carros:
		excluir.append((c as CollisionObject3D).get_rid())
	for p in pecas:
		excluir.append((p as CollisionObject3D).get_rid())
	navegacao.iniciar(cenario.terreno.gerador, get_world_3d().direct_space_state, excluir)


## Ponto de uma base, no chão e um pouco acima (para renascer).
func _ponto_da_base(time: int) -> Vector3:
	var b: Vector2 = ComboioPartida.base_do_time(time)
	return Vector3(b.x, cenario.terreno.altura_em(b.x, b.y) + 1.0, b.y)


## Com as cinco peças e o carro desligado, o motorista do time B é o bot livre mais perto do carro.
func _escolher_motorista_b() -> void:
	var carro := carros[TIME_B] as ComboioVeiculo
	if carro.pecas.size() >= ComboioVeiculo.PECAS_OBRIGATORIAS.size() and carro.estado == ComboioVeiculo.Estado.DESLIGADO:
		equipe_b.escolher_motorista(bots, carro.global_position)


func _bot_esta_dirigindo() -> bool:
	for b in bots:
		if (b as ComboioBot).no_carro:
			return true
	return false


## O time B ouve os tiros do jogador: fica sabendo onde ele atirou (vale para quem estiver a até 45 m).
func _ouvir_tiros() -> void:
	if player.shots_fired != _tiros_vistos:
		_tiros_vistos = player.shots_fired
		equipe_b.ouvir(player.global_position, partida.tempo)


## Explosão de um carro: o time ouve, e quem está dentro do carro do jogador é nocauteado.
func _carro_explodiu(centro: Vector3, time_do_carro: int) -> void:
	ComboioFxExplosao.criar(self, centro, ComboioVeiculo.RAIO_EXPLOSAO)
	equipe_b.ouvir(centro, partida.tempo)
	if time_do_carro == TIME_A and em_carro:
		player.take_damage(999.0, "body")


## Jogador nocauteado dentro do carro: o carro para e ele fica caído do lado de fora (não dá para dirigir sem vida).
func _checar_nocaute() -> void:
	if not (player.knocked and em_carro):
		return
	var carro := meu_carro()
	carro.dirigir(0.0, 0.0, 1.0)
	var fora := carro.to_global(SAIDA_CARRO)
	player.global_position = Vector3(fora.x, cenario.terreno.altura_em(fora.x, fora.z) + 1.0, fora.z)
	_trocar_para_a_pe()
	_avisar("Você foi nocauteado")


## Alvo dos bots: o jogador, a pé ou dentro do carro (aí o alvo é o carro).
func alvo_no() -> Node3D:
	return meu_carro() if em_carro else player


func alvo_torso() -> Vector3:
	if em_carro:
		return meu_carro().global_position + Vector3(0.0, 0.9, 0.0)
	return player.global_position + Vector3(0.0, 1.2, 0.0)


func alvo_ativo() -> bool:
	return not player.knocked and not entrando


func alvo_esta_no_carro() -> bool:
	return em_carro


## Tiro de bot que acerta o jogador a pé: pelo dano e pela região (cabeça ou corpo), com capacete e colete do jogador.
func dano_no_jogador(dano: float, regiao: String) -> void:
	if dano <= 0.0 or player.knocked:
		return
	player.take_damage(dano, regiao)
	_avisar("Bot acertou você: -%d" % roundi(dano), 1.5)


## Tiro de bot que acerta o carro do jogador: a zona mais perto do impacto perde vida, e o motorista sente parte do dano.
func dano_no_carro(pos: Vector3, dano: float) -> void:
	meu_carro().receber_tiro(pos, dano)
	dano_no_jogador(dano * 0.3, "body")


## Bot morto: larga a peça que carregava (no chão, onde pode ser pega de novo) e solta as reservas e o volante.
## causa: a explosão que matou. Se for o drone do jogador, é abate. Tiro e explosão de carro não contam.
func bot_morreu(bot: ComboioBot, causa: Object = null) -> void:
	partida.largar_peca(bot.id, bot.global_position)
	equipe_b.liberar(bot.id)
	if equipe_b.motorista == bot.id:
		equipe_b.motorista = -1
	if causa is ComboioDrone:
		abates_drone += 1
		_mostrar_abate(str(bot.name).replace("Bot", "Bot "))
	else:
		_avisar("Um bot do time B caiu", 2.0)


## Mostra "ABATE" com o nome do bot abatido pelo drone. Abates na mesma explosão ficam juntos no mesmo aviso.
func _mostrar_abate(nome: String) -> void:
	if _abate_t <= 0.0:
		_abate_nomes.clear()
	_abate_nomes.append(nome)
	_abate_label.text = "ABATE\n%s · pelo drone · abates: %d" % [", ".join(_abate_nomes), abates_drone]
	_abate_label.visible = true
	_abate_t = 3.0


## O replay acabou: volta a câmera de quem está jogando e mostra o jogador e os bots vivos de novo.
func _depois_do_replay() -> void:
	player.visible = _visivel_jogador_antes
	for b in bots:
		(b as ComboioBot).visible = (b as ComboioBot).vivo
	if em_carro:
		_cam.make_current()
	else:
		player.cam_rig.camera.make_current()


## Quadro do replay: onde estão o drone, o jogador e cada bot (e se está vivo), agora.
func _quadro_do_replay() -> Dictionary:
	var posicoes_bots: Array = []
	for b in bots:
		posicoes_bots.append({"pos": (b as ComboioBot).global_position, "vivo": (b as ComboioBot).vivo})
	return {"t": Time.get_ticks_msec() / 1000.0, "drone": drone.global_position, "jogador": _posicao_jogador(), "bots": posicoes_bots}


# ---------- a pé: pegar, instalar, entrar e sair ----------

func _pegar() -> void:
	var carregada := partida.peca_carregada(JOGADOR)
	if carregada != "":
		_avisar("Já carrega: %s. Instale no carro da sua base" % carregada)
		return
	var mais_perto: ComboioPeca = null
	var menor := INF
	for p in partida.pecas_soltas:
		var d: float = (p as ComboioPeca).global_position.distance_to(player.global_position)
		if d < menor:
			menor = d
			mais_perto = p
	if mais_perto == null or menor > ComboioPartida.ALCANCE_PEGAR:
		_avisar("Nenhuma peça a menos de %.1f m" % ComboioPartida.ALCANCE_PEGAR)
		return
	if partida.pegar_peca(JOGADOR, mais_perto):
		_avisar("Pegou: %s" % mais_perto.nome)
	else:
		_avisar("Não foi possível pegar")


func _instalar() -> void:
	var carregada := partida.peca_carregada(JOGADOR)
	if carregada == "":
		_avisar("Nenhuma peça na mão: pegue uma antes")
		return
	if partida.time_do_carro == TIME_B:
		_avisar("As peças já foram para o carro do time B")
		return
	var carro := carros[TIME_A] as ComboioVeiculo
	if player.global_position.distance_to(carro.global_position) > ComboioPartida.ALCANCE_CARRO:
		_avisar("Chegue perto do carro (%.1f m)" % ComboioPartida.ALCANCE_CARRO)
		return
	if carro.estado != ComboioVeiculo.Estado.DESLIGADO:
		_avisar("Desligue o motor para instalar")
		return
	if partida.instalar(JOGADOR):
		_avisar("Instalou: %s (%d de %d)" % [carregada, carro.pecas.size(), ComboioPartida.NUM_PECAS])
	else:
		_avisar("Não foi possível instalar")


## O personagem anda até a porta e some dentro do carro. Só o carro do próprio time.
func _entrar() -> void:
	if entrando or em_carro:
		return
	var carro := meu_carro()
	if player.global_position.distance_to(carro.global_position) > DISTANCIA_ENTRAR:
		_avisar("Chegue perto da porta do carro")
		return
	entrando = true
	player.collision_layer = 0
	player.collision_mask = 0
	player.process_mode = Node.PROCESS_MODE_DISABLED
	var t := create_tween()
	t.tween_property(player, "global_position", carro.porta_motorista(), TEMPO_ENTRAR)
	t.finished.connect(_terminou_de_entrar)


func _terminou_de_entrar() -> void:
	entrando = false
	_trocar_para_carro()


func _sair() -> void:
	if not em_carro:
		return
	var carro := meu_carro()
	if carro.velocidade() > LIMITE_PARADO:
		_avisar("Pare o carro para sair")
		return
	var fora := carro.to_global(SAIDA_CARRO)
	player.global_position = Vector3(fora.x, cenario.terreno.altura_em(fora.x, fora.z) + 1.0, fora.z)
	_trocar_para_a_pe()
	_avisar("Saiu do carro")


func _trocar_para_a_pe() -> void:
	em_carro = false
	player.visible = true
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.collision_layer = _col_camada
	player.collision_mask = _col_mascara
	player.cam_rig.camera.make_current()
	hud_carro.process_mode = Node.PROCESS_MODE_DISABLED
	hud_carro.visible = false
	hud_pe.process_mode = Node.PROCESS_MODE_INHERIT
	hud_pe.visible = true


func _trocar_para_carro() -> void:
	em_carro = true
	player.visible = false
	player.process_mode = Node.PROCESS_MODE_DISABLED
	hud_pe.process_mode = Node.PROCESS_MODE_DISABLED
	hud_pe.visible = false
	hud_carro.process_mode = Node.PROCESS_MODE_INHERIT
	hud_carro.visible = true
	modo = ComboioHud.Modo.CAMINHAO
	hud_carro.mostrar(modo)
	_cam.make_current()
	_cam_pronta = false


# ---------- carro: ligar, reparar, comandos ----------

func meu_carro() -> ComboioVeiculo:
	return carros[TIME_A] as ComboioVeiculo


func _aplicar_caminhao() -> void:
	var carro := meu_carro()
	if partida.fase != ComboioPartida.Fase.EM_JOGO:
		carro.dirigir(0.0, 0.0, 1.0)   # partida acabada: o carro para
		return
	var v: Vector2 = _analogicos.get("principal", Vector2.ZERO)
	carro.dirigir(maxf(v.y, 0.0), SINAL_VOLANTE * v.x, maxf(-v.y, 0.0))


func _ligar_ou_desligar() -> void:
	var carro := meu_carro()
	if carro.estado == ComboioVeiculo.Estado.DESTRUIDO:
		_avisar("Carro destruído")
		return
	if carro.estado == ComboioVeiculo.Estado.LIGADO or carro.estado == ComboioVeiculo.Estado.LIGANDO:
		carro.desligar()
		_avisar("Motor desligado: dá para reparar")
		return
	if not carro.tem_pecas_obrigatorias():
		_avisar("Faltam peças: %s" % _pecas_faltando())
		return
	if partida.ligar(JOGADOR):
		_avisar("Ligando... 1,5 s")
	else:
		_avisar("Não foi possível ligar")


func _pecas_faltando() -> String:
	var faltam := PackedStringArray()
	for nome in ComboioVeiculo.PECAS_OBRIGATORIAS:
		if not meu_carro().pecas.has(nome):
			faltam.append(nome)
	return ", ".join(faltam)


func _tentar_reparo() -> void:
	var carro := meu_carro()
	var zona := _zona_mais_danificada()
	if zona < 0:
		_avisar("Nada a reparar")
		return
	if carro.estado == ComboioVeiculo.Estado.LIGADO or carro.estado == ComboioVeiculo.Estado.LIGANDO:
		_avisar("Desligue o motor para reparar")
	elif carro.velocidade() >= ComboioVeiculo.VELOC_REPARO_MAX:
		_avisar("Pare o carro para reparar")
	elif carro.iniciar_reparo(zona):
		_avisar("Reparando: segure o botão")
	else:
		_avisar("Não foi possível reparar agora")


func _zona_mais_danificada() -> int:
	var carro := meu_carro()
	var pior := -1
	var menor := ComboioVeiculo.VIDA_ZONA
	for i in carro.vida.size():
		if carro.vida[i] < menor:
			menor = carro.vida[i]
			pior = i
	return pior


# ---------- drone ----------

## Botão DRONE, a pé ou no carro. Se o drone já está no ar, abre a visão dele na hora. Se não, decola na hora de onde o
## jogador está (do suporte, se ele estiver numa trincheira).
func _usar_drone() -> void:
	if drone != null and is_instance_valid(drone):
		if not drone.tem_controle():
			_avisar("O drone está caindo")
			return
		_abrir_visao_drone()
		return
	if not partida.lancar_drone(JOGADOR):
		_avisar("Drone já usado nesta partida")
		return
	drone = ComboioDrone.new()
	drone.construir()
	add_child(drone)
	drone.global_position = _ponto_de_lancamento()
	if _houve_explosao:
		drone.parar_ate_comando()
	replay.limpar()   # o voo gravado é só deste drone
	drone.explodiu.connect(_drone_explodiu)
	drone.vinculo_perdido.connect(_drone_sem_sinal)
	_abrir_visao_drone()
	_avisar("Drone no ar · canal 5.8 GHz")


## Onde o drone nasce: sobre o carro; sobre o suporte, se o jogador está numa trincheira; ou sobre o jogador.
func _ponto_de_lancamento() -> Vector3:
	if em_carro:
		return meu_carro().global_position + Vector3(0.0, ALTURA_DRONE, 0.0)
	var t := _trincheira_do_jogador()
	if t != null:
		return t.ponto_de_lancamento()
	return player.global_position + Vector3(0.0, ALTURA_DRONE, 0.0)


func _trincheira_do_jogador() -> ComboioTrincheira:
	if cenario == null or cenario.trincheiras == null:
		return null
	for t in cenario.trincheiras.get_children():
		if t is ComboioTrincheira and (t as ComboioTrincheira).contem(player.global_position):
			return t
	return null


## Mostra a visão do drone. A pé, o personagem fica parado enquanto o drone voa: some o HUD a pé e aparece o painel do drone.
func _abrir_visao_drone() -> void:
	if not em_carro:
		player.process_mode = Node.PROCESS_MODE_DISABLED
		hud_pe.visible = false
		hud_pe.process_mode = Node.PROCESS_MODE_DISABLED
		hud_carro.process_mode = Node.PROCESS_MODE_INHERIT
		hud_carro.visible = true
	_trocar_modo(ComboioHud.Modo.DRONE)


## Fecha a visão do drone e volta ao controle do carro ou a pé. O drone, se ainda estiver no ar, segue voando.
func _fechar_visao_drone() -> void:
	if em_carro:
		_trocar_modo(ComboioHud.Modo.CAMINHAO)
	else:
		_voltar_a_pe()


func _voltar_a_pe() -> void:
	modo = ComboioHud.Modo.CAMINHAO
	_trocar_para_a_pe()


## Um analógico só: para cima e para baixo sobe e desce; para os lados desliza, no referencial da câmera. FRENTE segurado
## anda para frente.
func _aplicar_drone() -> void:
	if drone == null or not is_instance_valid(drone):
		return
	var voo: Vector2 = _analogicos.get("voo", Vector2.ZERO)
	drone.dirigir(voo.y, voo.x, 1.0 if _avante else 0.0)


## Arrastar na visão do drone gira a câmera; o corpo do drone segue o rumo dela.
func _olhar_drone(delta: Vector2) -> void:
	if modo != ComboioHud.Modo.DRONE or drone == null or not is_instance_valid(drone):
		return
	drone.girar_camera(-delta.x * ComboioDrone.SENSIBILIDADE_OLHAR, -delta.y * ComboioDrone.SENSIBILIDADE_OLHAR)


## Botão MARCAR: marca o oponente mais no centro da câmera, se estiver no alcance e sem parede no meio.
func _marcar_oponente() -> void:
	if modo != ComboioHud.Modo.DRONE or drone == null or not is_instance_valid(drone):
		return
	if not drone.tem_controle():
		_avisar("Sem controle: não dá para marcar")
		return
	var alvo := drone.alvo_centralizado(get_tree().get_nodes_in_group(&"oponentes"))
	if alvo == null:
		_avisar("Nenhum oponente no alcance da câmera")
		return
	drone.marcar(alvo)
	_avisar("Oponente marcado a %d m" % roundi(drone.camera.global_position.distance_to(alvo.global_position)))


func _checar_drone() -> void:
	if drone != null and not drone.tem_controle():
		_avisar("Sem controle: o drone cai")
		_fechar_visao_drone()


func _detonar() -> void:
	if drone == null:
		return
	drone.call_deferred("detonar")   # a detonação faz consulta de física: fica para o próximo quadro de física


func _voltar() -> void:
	if modo != ComboioHud.Modo.DRONE:
		return
	_fechar_visao_drone()
	_avisar(("Controle no carro" if em_carro else "Você está a pé") + (" · o drone segue no ar" if drone != null else ""))


func _drone_explodiu(centro: Vector3) -> void:
	equipe_b.ouvir(centro, partida.tempo)
	_houve_explosao = true
	_soltar_drone()
	_fechar_visao_drone()
	_avisar("Drone explodiu")
	# o replay mostra o voo até o ponto e, no fim, a explosão. Sem voo gravado, a explosão aparece na hora.
	var vivos: Array = []
	for b in bots:
		vivos.append((b as ComboioBot).vivo)
	var visivel_antes := player.visible
	if replay.tocar(centro, ComboioDrone.RAIO_PADRAO, vivos):
		_visivel_jogador_antes = visivel_antes
		player.visible = false
		for b in bots:
			(b as ComboioBot).visible = false
	else:
		ComboioFxExplosao.criar(self, centro, ComboioDrone.RAIO_PADRAO)


func _drone_sem_sinal() -> void:
	_avisar("Sinal perdido: o drone cai")
	_fechar_visao_drone()


## Vídeo analógico: aparece no modo drone. Com sinal bom quase não se nota; com sinal fraco entra o chuvisco, e sem
## sinal a imagem vira chuvisco de vez.
func _atualizar_video() -> void:
	var ativo := modo == ComboioHud.Modo.DRONE and drone != null and is_instance_valid(drone)
	_video.visible = ativo
	if not ativo:
		return
	var mat := _video.material as ShaderMaterial
	var valores := ComboioVideoFpv.parametros(drone.sinal, drone.distancia_controle, drone.interferencia, drone.impacto, LUZ_CENARIO)
	for nome in valores:
		mat.set_shader_parameter(nome, valores[nome])
	mat.set_shader_parameter("tempo", Time.get_ticks_msec() / 1000.0)


func _soltar_drone() -> void:
	if drone != null:
		drone.queue_free()
		drone = null


func _trocar_modo(novo: int) -> void:
	modo = novo
	hud_carro.mostrar(novo)
	if novo == ComboioHud.Modo.DRONE and drone != null:
		drone.camera.make_current()
	else:
		_cam.make_current()


# ---------- câmera, fim, avisos e estado para a interface ----------

func _atualizar_camera(delta: float) -> void:
	if modo != ComboioHud.Modo.CAMINHAO:
		return
	var carro := meu_carro()
	var alvo := carro.global_transform * CAMERA_ATRAS
	if not _cam_pronta:
		_cam.global_position = alvo
		_cam_pronta = true
	else:
		_cam.global_position = _cam.global_position.lerp(alvo, minf(1.0, VELOCIDADE_CAMERA * delta))
	_cam.look_at(carro.global_position + Vector3(0.0, 1.2, 0.0), Vector3.UP)


func _mostrar_fim() -> void:
	if _fim_mostrado:
		return
	_fim_mostrado = true
	var texto := "Tempo esgotado: empate"
	if partida.vencedor == TIME_A:
		texto = "CHEGOU À BASE B! O time A venceu"
	elif partida.vencedor == TIME_B:
		texto = "O time B venceu"
	_avisar(texto, 1.0e9)
	if em_carro:
		hud_carro.mostrar_fim(texto)


func _avisar(texto: String, tempo: float = 3.0) -> void:
	aviso.text = texto
	aviso.visible = true
	_aviso_t = tempo


func _posicao_jogador() -> Vector3:
	return meu_carro().global_position if em_carro else player.global_position


func _base_do_time_b() -> Vector3:
	var b: Vector2 = ComboioPartida.base_do_time(TIME_B)
	return Vector3(b.x, cenario.terreno.altura_em(b.x, b.y), b.y)


func _ponto_ao_lado_do_carro(carro: ComboioVeiculo, local: Vector3) -> Vector3:
	var p := carro.to_global(local)
	return Vector3(p.x, cenario.terreno.altura_em(p.x, p.z) + 1.0, p.z)


func _atualizar_minimapa() -> void:
	var bases := []
	for time in ComboioPartida.TIMES:
		var b: Vector2 = ComboioPartida.base_do_time(time)
		bases.append({"pos": b, "cor": COR_TIME[time], "rotulo": "AB"[time]})
	var carros_mapa := []
	for time in carros.size():
		var c: ComboioVeiculo = carros[time]
		carros_mapa.append({"pos": Vector2(c.global_position.x, c.global_position.z), "cor": COR_TIME[time], "rumo": c.rotation.y})
	var p := _posicao_jogador()
	var jogadores := [{"pos": Vector2(p.x, p.z), "cor": COR_TIME[TIME_A], "local": true}]
	minimapa.atualizar(bases, carros_mapa, jogadores)


func _estado_carro() -> Dictionary:
	var carro := meu_carro()
	var p := carro.global_position
	var alvo: Vector2 = ComboioPartida.base_inimiga(TIME_A)
	var longe := Vector2(p.x - alvo.x, p.z - alvo.y).length()
	return {
		"estado": carro.estado,
		"ligado": carro.estado == ComboioVeiculo.Estado.LIGADO or carro.estado == ComboioVeiculo.Estado.LIGANDO,
		"velocidade": carro.velocidade(),
		"pecas": carro.pecas.duplicate(),
		"vida": carro.vida.duplicate(),
		"reparando": carro.zona_reparo,
		"carregando": partida.peca_carregada(JOGADOR),
		"tempo_restante": ComboioPartida.TEMPO_PARTIDA - partida.tempo,
		"distancia_zona": longe,
		"na_zona": longe <= ComboioPartida.RAIO_CHEGADA,
	}


func _estado_drone() -> Dictionary:
	if drone == null or not is_instance_valid(drone):
		return {"no_ar": false, "controle": false}
	var p := drone.global_position
	# oponentes marcados que estão na frente da câmera: posição na tela (0 a 1) e distância
	var marcas := []
	var tela := get_viewport().get_visible_rect().size
	for alvo in drone.marcados():
		var ponto := alvo.global_position + Vector3.UP * 0.8
		if drone.camera.is_position_behind(ponto):
			continue
		marcas.append({
			"pos": drone.camera.unproject_position(ponto) / tela,
			"distancia": drone.camera.global_position.distance_to(ponto),
		})
	return {
		"no_ar": true,
		"parado": drone.parado,
		"marcas": marcas,
		"bateria": drone.bateria,
		"bateria_total": ComboioDrone.BATERIA_TOTAL,
		"sinal": drone.sinal,
		"distancia": drone.distancia_controle,
		"obstruido": drone.obstruido,
		"bateria_infinita": drone.bateria_infinita,
		"vinculo": drone.vinculo,
		"vinculo_total": ComboioDrone.VIDA_VINCULO,
		"altitude": p.y - cenario.terreno.altura_em(p.x, p.z),
		"velocidade": drone.linear_velocity.length(),
		"raio": drone.raio_explosao,
		"controle": drone.tem_controle(),
	}
