class_name ComboioJogo
extends Node3D
## Partida local do Comboio Fantasma no celular. Um jogador (time A) fica dentro do caminhão e controla o caminhão e o
## drone. O time B é só um marcador sem jogador (não há bots nem rede). As regras são as de ComboioPartida, as mesmas
## que o servidor usa. Não há caminhada: pegar uma peça exige estar a até 2,5 m dela, e o jogador está no caminhão.

const G := preload("res://scripts/comboio/terreno_gerador.gd")
const LOBBY := "res://scenes/lobby.tscn"
const SEMENTE := 1234
const JOGADOR := 0
const TIME_A := 0
const TIME_B := 1
const MARCADOR_TIME_B := 1
const ALTURA_DRONE := 2.5
const VELOCIDADE_CAMERA := 6.0
const CAMERA_ATRAS := Vector3(0.0, 3.6, -9.0)   # no referencial do caminhão (a frente é +Z)
# Peças que começam soltas ao lado do caminhão, em coordenadas do caminhão (x: lateral, z: frente).
const PECAS_INICIAIS := [["bateria", Vector3(1.9, 0.0, -0.5)], ["bobina", Vector3(1.9, 0.0, 0.0)], ["combustivel", Vector3(1.9, 0.0, 0.5)]]
# Sinais dos comandos. Medidos no teste comboio_jogo_test.gd: cada um faz o veículo girar para o lado do analógico.
const SINAL_VOLANTE := 1.0
const SINAL_GUINADA := -1.0
const SINAL_ARFAGEM := -1.0
const SINAL_ROLAGEM := 1.0

var cenario: ComboioCenario
var caminhao: ComboioVeiculo
var partida: ComboioPartida
var drone: ComboioDrone
var hud: ComboioHud
var modo: int = ComboioHud.Modo.CAMINHAO
var _cam: Camera3D
var _cam_pronta := false
var _analogicos := {}       # id do analógico -> último valor
var _fim_mostrado := false


func _ready() -> void:
	_montar_luz_e_ceu()
	cenario = ComboioCenario.new()
	cenario.construir(SEMENTE, true)
	add_child(cenario)
	_montar_caminhao()
	_montar_partida()
	_cam = Camera3D.new()
	_cam.fov = 70.0
	add_child(_cam)
	_cam.make_current()
	var camada := CanvasLayer.new()
	add_child(camada)
	hud = ComboioHud.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	camada.add_child(hud)
	hud.acao_pressionada.connect(pressionar_acao)
	hud.acao_solta.connect(soltar_acao)
	hud.analogico_mudou.connect(definir_analogico)
	hud.mostrar(modo)


func _process(delta: float) -> void:
	if partida.fase == ComboioPartida.Fase.ENCERRADA:
		_mostrar_fim()
	partida.atualizar_posicao(JOGADOR, caminhao.global_position)   # o jogador está dentro do caminhão
	partida.avancar(delta)
	if modo == ComboioHud.Modo.CAMINHAO:
		_aplicar_caminhao()
	else:
		_aplicar_drone()
		_checar_drone()
	_atualizar_camera(delta)
	hud.atualizar_caminhao(_estado_caminhao())
	hud.atualizar_drone(_estado_drone())


# ---------- entrada (botões e analógicos do HUD; os testes chamam estas funções direto) ----------

func pressionar_acao(id: String) -> void:
	match id:
		"ligar":
			_ligar_ou_desligar()
		"pegar":
			_pegar()
		"instalar":
			_instalar()
		"reparar":
			_tentar_reparo()
		"drone":
			_lancar_drone()
		"detonar":
			_detonar()
		"voltar":
			_voltar()
		"menu":
			get_tree().change_scene_to_file(LOBBY)


func soltar_acao(id: String) -> void:
	if id == "reparar" and is_instance_valid(caminhao):
		caminhao.parar_reparo()


func definir_analogico(id: String, valor: Vector2) -> void:
	_analogicos[id] = valor


# ---------- montagem ----------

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


func _montar_caminhao() -> void:
	var base: Vector2 = G.BASE_A
	var para_cidade := ComboioPartida.ZONA_EXTRACAO - Vector3(base.x, 0.0, base.y)
	caminhao = ComboioVeiculo.new()
	caminhao.construir()
	caminhao.rotation.y = atan2(para_cidade.x, para_cidade.z)   # a frente (+Z) aponta para a cidade abandonada
	caminhao.position = Vector3(base.x, cenario.terreno.altura_em(base.x, base.y) + 0.6, base.y)
	add_child(caminhao)
	for par in PECAS_INICIAIS:
		var p := ComboioPeca.new()
		p.construir(par[0])
		add_child(p)
		var pos := caminhao.to_global(par[1])
		p.global_position = Vector3(pos.x, cenario.terreno.altura_em(pos.x, pos.z) + 0.5, pos.z)
		caminhao.ejetadas.append(p)


func _montar_partida() -> void:
	var base_b: Vector2 = G.BASE_B
	partida = ComboioPartida.new()
	partida.entrar(JOGADOR, 0)
	partida.entrar(MARCADOR_TIME_B, 1)
	partida.atualizar_posicao(JOGADOR, caminhao.global_position)
	partida.atualizar_posicao(MARCADOR_TIME_B, Vector3(base_b.x, cenario.terreno.altura_em(base_b.x, base_b.y), base_b.y))
	partida.iniciar(caminhao)


# ---------- comandos do caminhão ----------

func _aplicar_caminhao() -> void:
	if partida.fase != ComboioPartida.Fase.EM_JOGO:
		caminhao.dirigir(0.0, 0.0, 1.0)   # partida acabada: o caminhão para
		return
	var v: Vector2 = _analogicos.get("principal", Vector2.ZERO)
	caminhao.dirigir(maxf(v.y, 0.0), SINAL_VOLANTE * v.x, maxf(-v.y, 0.0))


func _ligar_ou_desligar() -> void:
	if caminhao.estado == ComboioVeiculo.Estado.DESTRUIDO:
		hud.mostrar_aviso("Caminhão destruído")
		return
	if caminhao.estado == ComboioVeiculo.Estado.LIGADO or caminhao.estado == ComboioVeiculo.Estado.LIGANDO:
		caminhao.desligar()
		hud.mostrar_aviso("Motor desligado: dá para reparar e instalar peças")
		return
	if not caminhao.tem_pecas_obrigatorias():
		hud.mostrar_aviso("Faltam peças: %s" % _pecas_faltando())
		return
	if partida.ligar(JOGADOR):
		hud.mostrar_aviso("Ligando... 1,5 s")
	else:
		hud.mostrar_aviso("Não foi possível ligar")


func _pecas_faltando() -> String:
	var faltam := PackedStringArray()
	for nome in ComboioVeiculo.PECAS_OBRIGATORIAS:
		if not caminhao.pecas.has(nome):
			faltam.append(nome)
	return ", ".join(faltam)


func _pegar() -> void:
	var carregada := partida.peca_carregada(JOGADOR)
	if carregada != "":
		hud.mostrar_aviso("Já carrega: %s. Instale no caminhão" % carregada)
		return
	var mais_perto: ComboioPeca = null
	var menor := INF
	for p in caminhao.ejetadas:
		var d := p.global_position.distance_to(caminhao.global_position)
		if d < menor:
			menor = d
			mais_perto = p
	if mais_perto == null or menor > ComboioPartida.ALCANCE_PEGAR:
		hud.mostrar_aviso("Nenhuma peça a menos de %.1f m" % ComboioPartida.ALCANCE_PEGAR)
		return
	if partida.pegar_peca(JOGADOR, mais_perto):
		hud.mostrar_aviso("Pegou: %s" % mais_perto.nome)
	else:
		hud.mostrar_aviso("Não foi possível pegar")


func _instalar() -> void:
	var carregada := partida.peca_carregada(JOGADOR)
	if carregada == "":
		hud.mostrar_aviso("Nenhuma peça na mão: pegue uma antes")
		return
	if caminhao.estado != ComboioVeiculo.Estado.DESLIGADO:
		hud.mostrar_aviso("Desligue o motor para instalar")
		return
	if partida.instalar(JOGADOR):
		hud.mostrar_aviso("Instalou: %s" % carregada)
	else:
		hud.mostrar_aviso("Já há %s instalada" % carregada)


func _tentar_reparo() -> void:
	var zona := _zona_mais_danificada()
	if zona < 0:
		hud.mostrar_aviso("Nada a reparar")
		return
	if caminhao.estado == ComboioVeiculo.Estado.LIGADO or caminhao.estado == ComboioVeiculo.Estado.LIGANDO:
		hud.mostrar_aviso("Desligue o motor para reparar")
	elif caminhao.velocidade() >= ComboioVeiculo.VELOC_REPARO_MAX:
		hud.mostrar_aviso("Pare o caminhão para reparar")
	elif caminhao.iniciar_reparo(zona):
		hud.mostrar_aviso("Reparando: segure o botão")
	else:
		hud.mostrar_aviso("Não foi possível reparar agora")


func _zona_mais_danificada() -> int:
	var pior := -1
	var menor := ComboioVeiculo.VIDA_ZONA
	for i in caminhao.vida.size():
		if caminhao.vida[i] < menor:
			menor = caminhao.vida[i]
			pior = i
	return pior


# ---------- drone ----------

func _lancar_drone() -> void:
	if drone != null:
		hud.mostrar_aviso("O drone já está no ar" if drone.tem_controle() else "O drone está caindo")
		return
	if not partida.lancar_drone(JOGADOR):
		hud.mostrar_aviso("Drone já usado nesta partida")
		return
	drone = ComboioDrone.new()
	drone.construir()
	add_child(drone)
	drone.global_position = caminhao.global_position + Vector3(0.0, ALTURA_DRONE, 0.0)
	drone.explodiu.connect(_drone_explodiu)
	drone.vinculo_perdido.connect(_drone_sem_sinal)
	_trocar_modo(ComboioHud.Modo.DRONE)
	hud.mostrar_aviso("Drone no ar: bateria de 60 s")


func _aplicar_drone() -> void:
	if drone == null or not is_instance_valid(drone):
		return
	var esq: Vector2 = _analogicos.get("acelerador", Vector2.ZERO)
	var dir: Vector2 = _analogicos.get("atitude", Vector2.ZERO)
	drone.dirigir(esq.y, SINAL_GUINADA * esq.x, SINAL_ARFAGEM * dir.y, SINAL_ROLAGEM * dir.x)


func _checar_drone() -> void:
	if drone != null and not drone.tem_controle():
		hud.mostrar_aviso("Sem controle: o drone cai")
		_trocar_modo(ComboioHud.Modo.CAMINHAO)


func _detonar() -> void:
	if drone == null:
		return
	drone.call_deferred("detonar")   # a detonação faz consulta de física: fica para o próximo quadro de física


func _voltar() -> void:
	if modo != ComboioHud.Modo.DRONE:
		return
	_trocar_modo(ComboioHud.Modo.CAMINHAO)
	hud.mostrar_aviso("Controle no caminhão" + (" · o drone segue no ar" if drone != null else ""))


func _drone_explodiu(_centro: Vector3) -> void:
	_soltar_drone()
	_trocar_modo(ComboioHud.Modo.CAMINHAO)
	hud.mostrar_aviso("Drone explodiu")


func _drone_sem_sinal() -> void:
	hud.mostrar_aviso("Sinal perdido: o drone cai")
	_trocar_modo(ComboioHud.Modo.CAMINHAO)


func _soltar_drone() -> void:
	if drone != null:
		drone.queue_free()
		drone = null


func _trocar_modo(novo: int) -> void:
	modo = novo
	hud.mostrar(novo)
	if novo == ComboioHud.Modo.DRONE and drone != null:
		drone.camera.make_current()
	else:
		_cam.make_current()


# ---------- câmera, fim e estado para a interface ----------

func _atualizar_camera(delta: float) -> void:
	if modo != ComboioHud.Modo.CAMINHAO:
		return
	var alvo := caminhao.global_transform * CAMERA_ATRAS
	if not _cam_pronta:
		_cam.global_position = alvo
		_cam_pronta = true
	else:
		_cam.global_position = _cam.global_position.lerp(alvo, minf(1.0, VELOCIDADE_CAMERA * delta))
	_cam.look_at(caminhao.global_position + Vector3(0.0, 1.2, 0.0), Vector3.UP)


func _mostrar_fim() -> void:
	if _fim_mostrado:
		return
	_fim_mostrado = true
	var texto := "Tempo esgotado: empate"
	if partida.vencedor == TIME_A:
		texto = "EXTRAÇÃO! O time A venceu"
	elif partida.vencedor == TIME_B:
		texto = "O time B venceu"
	hud.mostrar_fim(texto)


func _estado_caminhao() -> Dictionary:
	var p := caminhao.global_position
	var longe := Vector2(p.x - ComboioPartida.ZONA_EXTRACAO.x, p.z - ComboioPartida.ZONA_EXTRACAO.z).length()
	return {
		"estado": caminhao.estado,
		"ligado": caminhao.estado == ComboioVeiculo.Estado.LIGADO or caminhao.estado == ComboioVeiculo.Estado.LIGANDO,
		"velocidade": caminhao.velocidade(),
		"pecas": caminhao.pecas.duplicate(),
		"vida": caminhao.vida.duplicate(),
		"reparando": caminhao.zona_reparo,
		"carregando": partida.peca_carregada(JOGADOR),
		"tempo_restante": ComboioPartida.TEMPO_PARTIDA - partida.tempo,
		"distancia_zona": longe,
		"na_zona": longe <= ComboioPartida.RAIO_EXTRACAO,
	}


func _estado_drone() -> Dictionary:
	if drone == null or not is_instance_valid(drone):
		return {"no_ar": false, "controle": false}
	var p := drone.global_position
	return {
		"no_ar": true,
		"bateria": drone.bateria,
		"bateria_total": ComboioDrone.BATERIA_TOTAL,
		"vinculo": drone.vinculo,
		"vinculo_total": ComboioDrone.VIDA_VINCULO,
		"altitude": p.y - cenario.terreno.altura_em(p.x, p.z),
		"velocidade": drone.linear_velocity.length(),
		"raio": drone.raio_explosao,
		"controle": drone.tem_controle(),
	}
