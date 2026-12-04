class_name ComboioEquipeBots
extends RefCounted
## Memória compartilhada do time de bots, como o time que se avisa no rádio: onde foi o último avistamento do inimigo, o
## último som (tiro, explosão), quem reservou cada peça no chão (para dois bots não correrem para a mesma) e quem é o
## motorista quando o carro está pronto. O tempo entra de fora (segundos do jogo), então o teste não depende de relógio.

var ultimo_avistamento := Vector3.ZERO
var t_avistamento := -INF
var ultimo_som := Vector3.ZERO
var t_som := -INF
var motorista := -1
var _reservas := {}          # id da peça (instância) -> id do bot que a reservou


## O inimigo foi visto em pos no instante agora. Vale para o time inteiro.
func avistar(pos: Vector3, agora: float) -> void:
	ultimo_avistamento = pos
	t_avistamento = agora


## Um som foi ouvido em pos (tiro do jogador, explosão do drone ou de um carro).
func ouvir(pos: Vector3, agora: float) -> void:
	ultimo_som = pos
	t_som = agora


func tem_aviso(agora: float, janela: float) -> bool:
	return agora - t_avistamento <= janela


func tem_som(agora: float, janela: float) -> bool:
	return agora - t_som <= janela


## Reserva uma peça para um bot. Falso se outro bot já reservou.
func reservar(bot_id: int, peca: Object) -> bool:
	var chave := peca.get_instance_id()
	var dono: int = _reservas.get(chave, -1)
	if dono != -1 and dono != bot_id:
		return false
	_reservas[chave] = bot_id
	return true


## Id do bot que reservou a peça, ou -1.
func reservada_por(peca: Object) -> int:
	return _reservas.get(peca.get_instance_id(), -1)


## Solta todas as reservas do bot (quando pega uma peça, morre ou muda de tarefa).
func liberar(bot_id: int) -> void:
	for chave in _reservas.keys():
		if _reservas[chave] == bot_id:
			_reservas.erase(chave)


## Escolhe o motorista entre os bots vivos que não carregam peça: o mais perto do carro. Mantém o atual enquanto ele
## estiver vivo. Retorna o id escolhido, ou -1.
func escolher_motorista(bots: Array, carro_pos: Vector3) -> int:
	for b in bots:
		if b.id == motorista and b.vivo:
			return motorista
	var melhor := -1
	var menor := INF
	for b in bots:
		if not b.vivo or b.carregando_peca():
			continue
		var d: float = b.global_position.distance_to(carro_pos)
		if d < menor:
			menor = d
			melhor = b.id
	motorista = melhor
	return melhor
