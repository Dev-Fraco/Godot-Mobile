class_name ComboioRede
extends Node
## Rede do Comboio Fantasma: servidor autoritativo sobre ENet. O cliente só pede ações (entrar, posição, pegar, instalar,
## ligar, dirigir, drone). O servidor confere cada pedido com ComboioPartida e com os dois carros (um por base), responde
## ao pedido e manda o estado da partida para todos os clientes. Posição: o servidor recusa passo maior que
## VELOC_MAX_JOGADOR (teleporte). Direção: só quem ligou o carro do seu time dirige, e o comando expira se não for
## renovado (TEMPO_COMANDO).
## Tudo que muda o jogo passa pelo servidor. O cliente só recebe o estado e as respostas.

signal estado_recebido(estado: Dictionary)
signal resposta_recebida(acao: String, ok: bool, motivo: String, dados: Dictionary)

const PORTA_PADRAO := 7788
const MAX_JOGADORES := 16
const VELOC_MAX_JOGADOR := 12.0    # m/s
const TOLERANCIA_PASSO := 0.5      # m, folga de arredondamento
const TEMPO_COMANDO := 0.25        # s de simulação sem novo comando de direção: o caminhão para de acelerar
const INTERVALO_ESTADO := 6        # quadros de física entre envios de estado (10 vezes por segundo)
const LADO_MAPA := 512.0

var servidor := false
var partida: ComboioPartida
var carros: Array = []             # [carro do time 0 (base A), carro do time 1 (base B)]
var spawns := {}                   # time -> posição de entrada (só no servidor)
var ultimo_estado: Dictionary = {}

var _pecas := {}                   # id -> ComboioPeca (só no servidor)
var _prox_id := 1
var _motorista := -1               # jogador que ligou o carro e dirige
var _time_motorista := -1          # time do motorista (o carro dele é carros[_time_motorista])
var _tempo := 0.0                  # relógio do servidor: tempo de simulação
var _ultima_pos := {}              # jogador -> {"pos": Vector3, "t": float}
var _comando := Vector3.ZERO       # acelerador, volante, freio do motorista
var _ultimo_comando := -1.0
var _quadro := 0
var _fim_em := -1.0


func hospedar(porta: int = PORTA_PADRAO) -> int:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(porta, MAX_JOGADORES)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	servidor = true
	return OK


func conectar(ip: String, porta: int = PORTA_PADRAO) -> int:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip, porta)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = peer
	return OK


func conectado() -> bool:
	return multiplayer.multiplayer_peer != null \
		and multiplayer.multiplayer_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


## Só no servidor: cria a partida com os dois carros e a posição de entrada de cada time.
func preparar(carro_a: ComboioVeiculo, carro_b: ComboioVeiculo, spawn_time_a: Vector3, spawn_time_b: Vector3) -> void:
	carros = [carro_a, carro_b]
	partida = ComboioPartida.new()
	spawns = {0: spawn_time_a, 1: spawn_time_b}


## Só no servidor: põe uma peça solta no mundo e a registra com um id, que é o que os clientes pedem.
func adicionar_peca(nome: String, pos: Vector3, pai: Node) -> int:
	var p := ComboioPeca.new()
	p.construir(nome)
	pai.add_child(p)
	p.global_position = pos
	partida.adicionar_peca(p)
	var id := _prox_id
	_prox_id += 1
	_pecas[id] = p
	return id


func partida_encerrada() -> bool:
	return partida != null and partida.fase == ComboioPartida.Fase.ENCERRADA


## Segundos de simulação desde o fim da partida (-1 enquanto ela não acabou).
func tempo_desde_fim() -> float:
	return _tempo - _fim_em if _fim_em >= 0.0 else -1.0


func _physics_process(delta: float) -> void:
	if not servidor or partida == null:
		return
	_tempo += delta
	partida.avancar(delta)
	if partida.fase == ComboioPartida.Fase.ENCERRADA and _fim_em < 0.0:
		_fim_em = _tempo
	if _tempo - _ultimo_comando > TEMPO_COMANDO:
		_comando = Vector3.ZERO
	for t in carros.size():
		var c: ComboioVeiculo = carros[t]
		if t == _time_motorista:
			c.dirigir(_comando.x, _comando.y, _comando.z)
		else:
			c.dirigir(0.0, 0.0, 1.0)   # o carro do outro time fica parado, com o freio puxado
	_quadro += 1
	if _quadro % INTERVALO_ESTADO == 0:
		estado.rpc(_montar_estado())


# ---- pedidos do cliente (o servidor confere cada um) ----

# (o servidor confere cada pedido abaixo) ----
# API do cliente: cada função manda o pedido ao servidor (peer 1). Chamar pedir_* num cliente é o único jeito certo.

func pedir_entrar(time: int) -> void:
	_srv_entrar.rpc_id(1, time)


func pedir_posicao(pos: Vector3) -> void:
	_srv_posicao.rpc_id(1, pos)


func pedir_pegar(id: int) -> void:
	_srv_pegar.rpc_id(1, id)


func pedir_instalar() -> void:
	_srv_instalar.rpc_id(1)


func pedir_ligar() -> void:
	_srv_ligar.rpc_id(1)


func pedir_dirigir(acel: float, volante: float, freio: float) -> void:
	_srv_dirigir.rpc_id(1, acel, volante, freio)


func pedir_drone() -> void:
	_srv_drone.rpc_id(1)




@rpc("any_peer", "reliable")
func _srv_entrar(time: int) -> void:
	if not servidor or partida == null:
		return
	var quem := multiplayer.get_remote_sender_id()
	if not partida.entrar(quem, time):
		_responder(quem, "entrar", false, "entrada recusada: time cheio, partida já começou ou time inválido", {})
		return
	var spawn: Vector3 = spawns[time]
	_ultima_pos[quem] = {"pos": spawn, "t": _tempo}
	partida.atualizar_posicao(quem, spawn)
	partida.iniciar(carros[0], carros[1])   # começa quando os dois times têm jogador
	_responder(quem, "entrar", true, "", {"spawn": spawn})


@rpc("any_peer", "reliable")
func _srv_posicao(pos: Vector3) -> void:
	if not servidor or partida == null:
		return
	var quem := multiplayer.get_remote_sender_id()
	if partida.time_de(quem) < 0 or not _ultima_pos.has(quem):
		_responder(quem, "posicao", false, "fora da partida", {})
		return
	if pos.x < 0.0 or pos.z < 0.0 or pos.x > LADO_MAPA or pos.z > LADO_MAPA:
		_responder(quem, "posicao", false, "fora do mapa", {})
		return
	var antes: Dictionary = _ultima_pos[quem]
	var dt: float = _tempo - float(antes["t"])
	var passo: float = pos.distance_to(antes["pos"])
	if passo > VELOC_MAX_JOGADOR * maxf(dt, 0.0) + TOLERANCIA_PASSO:
		_responder(quem, "posicao", false,
			"passo de %.1f m em %.2f s: acima do limite, possível teleporte" % [passo, dt], {})
		return
	_ultima_pos[quem] = {"pos": pos, "t": _tempo}
	partida.atualizar_posicao(quem, pos)


@rpc("any_peer", "reliable")
func _srv_pegar(id: int) -> void:
	if not servidor or partida == null:
		return
	var quem := multiplayer.get_remote_sender_id()
	var peca := _peca_viva(id)
	var ok := peca != null and partida.pegar_peca(quem, peca)
	_responder(quem, "pegar", ok, "" if ok else "peça inexistente, já instalada, ou fora do alcance", {})


@rpc("any_peer", "reliable")
func _srv_instalar() -> void:
	if not servidor or partida == null:
		return
	var quem := multiplayer.get_remote_sender_id()
	var ok := partida.instalar(quem)
	_responder(quem, "instalar", ok, "" if ok else "sem peça na mão, fora do caminhão, ou motor ligado", {})


@rpc("any_peer", "reliable")
func _srv_ligar() -> void:
	if not servidor or partida == null:
		return
	var quem := multiplayer.get_remote_sender_id()
	var ok := partida.ligar(quem)
	if ok:
		_motorista = quem
		_time_motorista = partida.time_de(quem)
	_responder(quem, "ligar", ok, "" if ok else "faltam peças, fora do carro, ou já ligado", {})


@rpc("any_peer", "reliable")
func _srv_dirigir(acel: float, volante: float, freio: float) -> void:
	if not servidor or partida == null:
		return
	var quem := multiplayer.get_remote_sender_id()
	if quem != _motorista or carros[_time_motorista].estado != ComboioVeiculo.Estado.LIGADO:
		_responder(quem, "dirigir", false, "só quem ligou o carro do seu time dirige, com o carro ligado", {})
		return
	_comando = Vector3(clampf(acel, -1.0, 1.0), clampf(volante, -1.0, 1.0), clampf(freio, 0.0, 1.0))
	_ultimo_comando = _tempo


@rpc("any_peer", "reliable")
func _srv_drone() -> void:
	if not servidor or partida == null:
		return
	var quem := multiplayer.get_remote_sender_id()
	var ok := partida.lancar_drone(quem)
	_responder(quem, "drone", ok, "" if ok else "sem drone: já usou o seu nesta partida, ou a partida não está em jogo", {})


# ---- respostas e estado (servidor -> cliente) ----

func _responder(quem: int, acao: String, ok: bool, motivo: String, dados: Dictionary) -> void:
	resposta.rpc_id(quem, acao, ok, motivo, dados)


@rpc("authority", "reliable")
func resposta(acao: String, ok: bool, motivo: String, dados: Dictionary) -> void:
	resposta_recebida.emit(acao, ok, motivo, dados)


@rpc("authority", "reliable")
func estado(d: Dictionary) -> void:
	ultimo_estado = d
	estado_recebido.emit(d)


func _montar_estado() -> Dictionary:
	var pecas_visiveis: Array = []
	for id in _pecas:
		var p: Variant = _pecas[id]
		if is_instance_valid(p) and (p as ComboioPeca).visible:
			pecas_visiveis.append({"id": id, "nome": (p as ComboioPeca).nome, "pos": (p as ComboioPeca).global_position})
	return {
		"fase": partida.fase,
		"vencedor": partida.vencedor,
		"placar": partida.placar.duplicate(),
		"motorista": _motorista,
		"time_do_carro": partida.time_do_carro,
		"carros": [_estado_carro(0), _estado_carro(1)],
		"pecas": pecas_visiveis,
	}


func _estado_carro(time: int) -> Dictionary:
	var c: ComboioVeiculo = carros[time]
	return {
		"estado": c.estado,
		"pecas": c.pecas.duplicate(),
		"pos": c.global_position,
		"velocidade": c.velocidade(),
	}


func _peca_viva(id: int) -> ComboioPeca:
	if not _pecas.has(id):
		return null
	var p: Variant = _pecas[id]
	return (p as ComboioPeca) if is_instance_valid(p) else null
