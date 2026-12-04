class_name ComboioPartida
extends RefCounted
## Regras do Comboio Fantasma: dois times, cada um com um carro quebrado na sua base (time 0 na base A, time 1 na base B).
## Há cinco peças soltas no mapa. As peças só servem para um carro: o do time que instala a primeira delas. Quando as
## cinco estão instaladas, esse carro liga, e o time vence se o carro ligado chega à base inimiga. Se o tempo acaba, a
## partida empata. Toda regra é checada aqui (estado, alcance, limite de jogadores, um drone por jogador), para que o
## servidor use a mesma lógica. As posições chegam por atualizar_posicao(); o cliente não decide distância.

enum Fase { ESPERA, EM_JOGO, ENCERRADA }

const TIMES := 2
const MAX_POR_TIME := 8
const TEMPO_PARTIDA := 900.0       # 15 min
const ALCANCE_PEGAR := 2.5         # m, do jogador até a peça no chão
const ALCANCE_CARRO := 3.5         # m, do jogador até o carro (para instalar e ligar)
const RAIO_CHEGADA := 14.0         # m, em volta do centro da base inimiga, em que o carro conta como chegada
const NUM_PECAS := 5
const DISTANCIA_ENTRE_PECAS := 60.0  # m, para as peças não nascerem amontoadas
const DISTANCIA_DA_CIDADE := 70.0    # m, a peça não nasce na plataforma nem na beira da cidade

var fase := Fase.ESPERA
var carros: Array = []                  # [carro do time 0 (base A), carro do time 1 (base B)]
var pecas_soltas: Array = []            # ComboioPeca no chão, ainda não pegas
var drones := ComboioLancadorDrone.new()
var placar := {0: 0, 1: 0}              # vitórias por time
var vencedor := -1                      # time vencedor; -1 enquanto a partida corre, ou em empate
var tempo := 0.0
var time_do_carro := -1                 # time cujo carro recebeu a primeira peça; -1 enquanto nenhuma foi instalada

var _times := {}                        # jogador -> time
var _posicoes := {}                     # jogador -> posição no mundo, informada pelo servidor
var _carregando := {}                   # jogador -> peça que está carregando
var _bots := {}                         # jogador -> true se é bot (o bot pega peça e dirige, mas nunca tem drone)
var _ligou := -1                        # time cujo carro foi ligado


## Centro da base de cada time (time 0 começa na base A; time 1 começa na base B).
static func base_do_time(time: int) -> Vector2:
	return ComboioTerrenoGerador.BASE_A if time == 0 else ComboioTerrenoGerador.BASE_B


## Centro da base que o time quer alcançar: a inimiga.
static func base_inimiga(time: int) -> Vector2:
	return base_do_time(1 - time)


## Entra um jogador no time. Bot (bot = true) joga com as mesmas regras de peça, alcance e carro, mas não tem drone.
func entrar(jogador: int, time: int, bot: bool = false) -> bool:
	if fase != Fase.ESPERA or time < 0 or time >= TIMES or _times.has(jogador):
		return false
	if _contar(time) >= MAX_POR_TIME:
		return false
	_times[jogador] = time
	_bots[jogador] = bot
	return true


func time_de(jogador: int) -> int:
	return _times.get(jogador, -1)


## Verdadeiro se o jogador é um bot (controlado pelo jogo, não por uma pessoa).
func eh_bot(jogador: int) -> bool:
	return _bots.get(jogador, false)


## Bot morto ou nocauteado larga a peça que carrega: a peça volta ao chão, na posição dada, e pode ser pega de novo.
## Retorna false se não carregava nada.
func largar_peca(jogador: int, pos: Vector3) -> bool:
	if not _carregando.has(jogador):
		return false
	var peca: ComboioPeca = _carregando[jogador]
	_carregando.erase(jogador)
	if is_instance_valid(peca):
		peca.global_position = pos + Vector3(0.0, 0.5, 0.0)
		peca.visible = true
		peca.freeze = false
		pecas_soltas.append(peca)
	return true


## Nome da peça que o jogador carrega agora, ou "" se não carrega nenhuma. Só para mostrar na interface.
func peca_carregada(jogador: int) -> String:
	return (_carregando[jogador] as ComboioPeca).nome if _carregando.has(jogador) else ""


func atualizar_posicao(jogador: int, pos: Vector3) -> void:
	if _times.has(jogador):
		_posicoes[jogador] = pos


## Carro do time (ou null, se ainda não há partida).
func carro_do(time: int) -> ComboioVeiculo:
	if time < 0 or time >= carros.size():
		return null
	var c: ComboioVeiculo = carros[time]
	return c if is_instance_valid(c) else null


## Põe uma peça solta no mapa. Só antes da partida começar.
func adicionar_peca(p: ComboioPeca) -> void:
	if fase == Fase.ESPERA and is_instance_valid(p):
		pecas_soltas.append(p)


## Começa a partida com um carro por time. Exige pelo menos um jogador em cada time.
func iniciar(carro_a: ComboioVeiculo, carro_b: ComboioVeiculo) -> bool:
	if fase != Fase.ESPERA or not is_instance_valid(carro_a) or not is_instance_valid(carro_b):
		return false
	if _contar(0) < 1 or _contar(1) < 1:
		return false
	carros = [carro_a, carro_b]
	fase = Fase.EM_JOGO
	return true


## Pega uma peça solta que esteja no alcance do jogador. Um jogador carrega uma peça por vez.
func pegar_peca(jogador: int, peca: ComboioPeca) -> bool:
	if not _pode_agir(jogador) or _carregando.has(jogador):
		return false
	if not is_instance_valid(peca) or not pecas_soltas.has(peca):
		return false
	if _distancia(jogador, peca.global_position) > ALCANCE_PEGAR:
		return false
	pecas_soltas.erase(peca)
	peca.freeze = true
	peca.visible = false
	_carregando[jogador] = peca
	return true


## Instala a peça carregada no carro do time do jogador. Só o primeiro time a instalar fica com as peças: o carro do
## outro time não aceita mais nenhuma. O carro só aceita com o motor desligado (regra do ComboioVeiculo).
func instalar(jogador: int) -> bool:
	if not _pode_agir(jogador) or not _carregando.has(jogador):
		return false
	var time := time_de(jogador)
	if time_do_carro != -1 and time_do_carro != time:
		return false
	var carro := carro_do(time)
	if _distancia(jogador, carro.global_position) > ALCANCE_CARRO:
		return false
	var peca: ComboioPeca = _carregando[jogador]
	peca.global_position = _posicoes[jogador]
	if not carro.instalar_peca(peca):
		return false
	_carregando.erase(jogador)
	time_do_carro = time
	return true


## Liga o carro do time do jogador. Só liga se ele já tiver as cinco peças (regra do ComboioVeiculo).
func ligar(jogador: int) -> bool:
	if not _pode_agir(jogador):
		return false
	var time := time_de(jogador)
	var carro := carro_do(time)
	if time_do_carro != time or _distancia(jogador, carro.global_position) > ALCANCE_CARRO:
		return false
	if not carro.ligar():
		return false
	_ligou = time
	return true


## Um drone por jogador por partida. Retorna false se o jogador já usou o seu. Bot nunca tem drone: só o jogador humano.
func lancar_drone(jogador: int) -> bool:
	if eh_bot(jogador):
		return false
	return fase == Fase.EM_JOGO and _times.has(jogador) and drones.registrar_uso(jogador)


## Chamar a cada tique do servidor: confere a chegada e o tempo da partida.
func avancar(delta: float) -> void:
	if fase != Fase.EM_JOGO:
		return
	tempo += delta
	if _chegou():
		_encerrar(_ligou)
	elif tempo >= TEMPO_PARTIDA:
		_encerrar(-1)


## Verdadeiro quando o carro ligado do time que o ligou está dentro do raio da base inimiga.
func _chegou() -> bool:
	if _ligou < 0:
		return false
	var carro := carro_do(_ligou)
	if carro == null or carro.estado != ComboioVeiculo.Estado.LIGADO:
		return false
	var p := carro.global_position
	var alvo := base_inimiga(_ligou)
	return Vector2(p.x - alvo.x, p.z - alvo.y).length() <= RAIO_CHEGADA


func _encerrar(time: int) -> void:
	fase = Fase.ENCERRADA
	vencedor = time
	if time >= 0:
		placar[time] += 1


func _pode_agir(jogador: int) -> bool:
	return fase == Fase.EM_JOGO and _times.has(jogador) and _posicoes.has(jogador) and carro_do(time_de(jogador)) != null


func _distancia(jogador: int, ponto: Vector3) -> float:
	return (_posicoes[jogador] as Vector3).distance_to(ponto)


func _contar(time: int) -> int:
	var n := 0
	for t in _times.values():
		if t == time:
			n += 1
	return n


## Sorteia as posições das cinco peças. Determinístico pela semente. Uma peça não nasce na pista, nas bases, na cidade,
## na passagem coberta, no rio, numa encosta, nem perto de outra peça. Retorna [[nome, Vector2(x, z)], ...].
static func sortear_pecas(semente: int, g: ComboioTerrenoGerador) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = semente
	var nomes := ComboioVeiculo.PECAS_OBRIGATORIAS
	var resultado: Array = []
	var tentativas := 0
	while resultado.size() < nomes.size() and tentativas < 20000:
		tentativas += 1
		var p := Vector2(rng.randf_range(20.0, ComboioTerrenoGerador.TAM - 20.0), rng.randf_range(20.0, ComboioTerrenoGerador.TAM - 20.0))
		if _posicao_valida(p, g, resultado):
			resultado.append([nomes[resultado.size()], p])
	return resultado


static func _posicao_valida(p: Vector2, g: ComboioTerrenoGerador, ja_sorteadas: Array) -> bool:
	if ComboioEstrada.perto(p, ComboioEstrada.METADE_LARGURA + 8.0):
		return false
	if p.distance_to(ComboioTerrenoGerador.BASE_A) < 60.0 or p.distance_to(ComboioTerrenoGerador.BASE_B) < 60.0:
		return false
	if p.distance_to(ComboioTerrenoGerador.CIDADE_CENTRO) < DISTANCIA_DA_CIDADE:
		return false
	if absf(p.y - ComboioTerrenoGerador.TUNEL_Z) < 14.0 and p.x > 96.0 and p.x < 240.0:
		return false
	if g.fator_rio(p.x, p.y) > 0.05:
		return false
	var h: float = g.altura(p.x, p.y)
	var gx: float = g.altura(p.x + 1.0, p.y) - h
	var gz: float = g.altura(p.x, p.y + 1.0) - h
	if sqrt(gx * gx + gz * gz) > 0.35:
		return false
	for q in ja_sorteadas:
		if (q[1] as Vector2).distance_to(p) < DISTANCIA_ENTRE_PECAS:
			return false
	return true
