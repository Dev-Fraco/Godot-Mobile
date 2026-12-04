class_name ComboioPartida
extends RefCounted
## Regras do Comboio Fantasma (8 x 8): dois times de até 8 jogadores, um caminhão compartilhado, peças espalhadas pelo
## mapa, ignição e extração. O time vence quando o caminhão ligado entra na zona de extração; o time é o de quem ligou
## o caminhão. Abate não pontua: esta classe não tem contagem de abates. Se o tempo acaba sem extração, a partida empata.
## Toda regra é checada aqui (estado, alcance, limite de jogadores, um drone por jogador), para que o servidor use a
## mesma lógica (etapa 8). As posições chegam por atualizar_posicao(); o cliente não decide distância.

enum Fase { ESPERA, EM_JOGO, ENCERRADA }

const TIMES := 2
const MAX_POR_TIME := 8
const TEMPO_PARTIDA := 900.0       # 15 min
const ZONA_EXTRACAO := Vector3(330.0, 0.0, 300.0)   # centro da cidade abandonada, platô plano (CIDADE_CENTRO no terreno_gerador.gd)
const RAIO_EXTRACAO := 10.0
const ALCANCE_PEGAR := 2.5
const ALCANCE_CAMINHAO := 3.5

var fase := Fase.ESPERA
var caminhao: ComboioVeiculo
var drones := ComboioLancadorDrone.new()
var placar := {0: 0, 1: 0}          # vitórias por time
var vencedor := -1                  # time vencedor; -1 enquanto a partida corre, ou em empate
var tempo := 0.0

var _times := {}                    # jogador -> time
var _posicoes := {}                 # jogador -> posição no mundo, informada pelo servidor
var _carregando := {}               # jogador -> peça que está carregando
var _ligou := -1                    # time de quem ligou o caminhão


func entrar(jogador: int, time: int) -> bool:
	if fase != Fase.ESPERA or time < 0 or time >= TIMES or _times.has(jogador):
		return false
	if _contar(time) >= MAX_POR_TIME:
		return false
	_times[jogador] = time
	return true


func time_de(jogador: int) -> int:
	return _times.get(jogador, -1)


## Nome da peça que o jogador carrega agora, ou "" se não carrega nenhuma. Só para mostrar na interface.
func peca_carregada(jogador: int) -> String:
	return (_carregando[jogador] as ComboioPeca).nome if _carregando.has(jogador) else ""


func atualizar_posicao(jogador: int, pos: Vector3) -> void:
	if _times.has(jogador):
		_posicoes[jogador] = pos


## Começa a partida com o caminhão compartilhado. Exige pelo menos um jogador em cada time.
func iniciar(c: ComboioVeiculo) -> bool:
	if fase != Fase.ESPERA or not is_instance_valid(c):
		return false
	if _contar(0) < 1 or _contar(1) < 1:
		return false
	caminhao = c
	fase = Fase.EM_JOGO
	return true


## Pega uma peça solta que esteja no alcance do jogador. Um jogador carrega uma peça por vez.
func pegar_peca(jogador: int, peca: ComboioPeca) -> bool:
	if not _pode_agir(jogador) or _carregando.has(jogador):
		return false
	if not is_instance_valid(peca) or not caminhao.ejetadas.has(peca):
		return false
	if _distancia(jogador, peca.global_position) > ALCANCE_PEGAR:
		return false
	caminhao.ejetadas.erase(peca)
	peca.freeze = true
	peca.visible = false
	_carregando[jogador] = peca
	return true


## Instala a peça carregada. O caminhão só aceita com o motor desligado (regra do ComboioVeiculo).
func instalar(jogador: int) -> bool:
	if not _pode_agir(jogador) or not _carregando.has(jogador):
		return false
	if _distancia(jogador, caminhao.global_position) > ALCANCE_CAMINHAO:
		return false
	var peca: ComboioPeca = _carregando[jogador]
	peca.global_position = _posicoes[jogador]
	if not caminhao.instalar_peca(peca):
		return false
	_carregando.erase(jogador)
	return true


## Liga o caminhão. Quem liga define o time que vence se a extração acontecer.
func ligar(jogador: int) -> bool:
	if not _pode_agir(jogador) or _distancia(jogador, caminhao.global_position) > ALCANCE_CAMINHAO:
		return false
	if not caminhao.ligar():
		return false
	_ligou = time_de(jogador)
	return true


## Um drone por jogador por partida. Retorna false se o jogador já usou o seu.
func lancar_drone(jogador: int) -> bool:
	return fase == Fase.EM_JOGO and _times.has(jogador) and drones.registrar_uso(jogador)


## Chamar a cada tique do servidor: confere a extração e o tempo da partida.
func avancar(delta: float) -> void:
	if fase != Fase.EM_JOGO:
		return
	tempo += delta
	if _extraiu():
		_encerrar(_ligou)
	elif tempo >= TEMPO_PARTIDA:
		_encerrar(-1)


func _extraiu() -> bool:
	if not is_instance_valid(caminhao) or caminhao.estado != ComboioVeiculo.Estado.LIGADO or _ligou < 0:
		return false
	var p := caminhao.global_position
	return Vector2(p.x - ZONA_EXTRACAO.x, p.z - ZONA_EXTRACAO.z).length() <= RAIO_EXTRACAO


func _encerrar(time: int) -> void:
	fase = Fase.ENCERRADA
	vencedor = time
	if time >= 0:
		placar[time] += 1


func _pode_agir(jogador: int) -> bool:
	return fase == Fase.EM_JOGO and _times.has(jogador) and _posicoes.has(jogador) and is_instance_valid(caminhao)


func _distancia(jogador: int, ponto: Vector3) -> float:
	return (_posicoes[jogador] as Vector3).distance_to(ponto)


func _contar(time: int) -> int:
	var n := 0
	for t in _times.values():
		if t == time:
			n += 1
	return n
