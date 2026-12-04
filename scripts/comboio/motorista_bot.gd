class_name ComboioMotoristaBot
extends RefCounted
## Motorista automático de um carro de bot. Segue a estrada (os pontos de ComboioEstrada) de uma base até a outra, usando o
## mesmo comando do jogador: acelerador, volante e freio. Freia nas curvas e perto do destino, e dá ré quando fica
## entalado (parado com o acelerador pedido). Só enxerga a estrada e o próprio carro.

const VELOC_CRUZEIRO := 24.0         # m/s em reta (o carro do jogador vai a ~27 m/s no máximo)
const ANTECIPACAO := 14.0            # m: o ponto-alvo fica este tanto à frente, ao longo da estrada
const CHEGADA := 8.0                 # m do destino: para ali (a partida conta chegada a 14 m da base)
const GANHO_VOLANTE := 1.6           # comando de volante por radiano de desvio do ponto-alvo
const TEMPO_ENTALADO := 2.5          # s parado com o acelerador pedido antes de dar ré
const TEMPO_RE := 1.8                # s de ré

var terminou := false
var _rota := PackedVector2Array()
var _i := 0
var _entalado_t := 0.0
var _re_t := 0.0


func _init(de: Vector2, para: Vector2) -> void:
	var pontos: Array = ComboioEstrada.PONTOS.duplicate()
	# a estrada vai de base A (primeiro ponto) até base B (último): se o carro parte da B, percorre ao contrário
	if de.distance_to(pontos[0]) > de.distance_to(pontos[pontos.size() - 1]):
		pontos.reverse()
	_rota = PackedVector2Array(pontos)
	_rota.append(para)


## Pontos da rota, em XZ (para o teste e a interface).
func rota() -> PackedVector2Array:
	return _rota


## Um passo de controle. Chamar a cada quadro de física, com o carro.
func guiar(carro: ComboioVeiculo, delta: float) -> void:
	if terminou:
		carro.dirigir(0.0, 0.0, 1.0)
		return
	var pos := Vector2(carro.global_position.x, carro.global_position.z)
	while _i < _rota.size() - 1 and pos.distance_to(_rota[_i]) < ANTECIPACAO:
		_i += 1
	var alvo := _rota[_i]
	var fim := _rota[_rota.size() - 1]
	var para := Vector3(alvo.x - pos.x, 0.0, alvo.y - pos.y)
	var local: Vector3 = carro.global_transform.basis.inverse() * para
	# ângulo do ponto-alvo em relação à frente do carro: positivo = à esquerda (+X), o mesmo sentido do volante positivo
	var desvio := atan2(local.x, local.z)
	var volante := clampf(desvio * GANHO_VOLANTE, -1.0, 1.0)
	if _re_t > 0.0:
		_re_t -= delta
		carro.dirigir(-1.0, -volante, 0.0)
		return
	var v := carro.velocidade()
	var resto := pos.distance_to(fim)
	if resto <= CHEGADA:
		terminou = true
		carro.dirigir(0.0, 0.0, 1.0)
		return
	if v < 1.0 and carro.estado == ComboioVeiculo.Estado.LIGADO:
		_entalado_t += delta
		if _entalado_t >= TEMPO_ENTALADO:
			_entalado_t = 0.0
			_re_t = TEMPO_RE
			carro.dirigir(-1.0, -volante, 0.0)
			return
	else:
		_entalado_t = 0.0
	# velocidade desejada: menor nas curvas e perto do destino
	var vel := VELOC_CRUZEIRO * (1.0 - clampf(absf(desvio) / 1.4, 0.0, 0.6))
	if resto < 40.0:
		vel = minf(vel, 4.0 + resto * 0.45)
	if v < vel - 1.0:
		carro.dirigir(clampf((vel - v) / 4.0, 0.3, 1.0), volante, 0.0)
	elif v > vel + 1.0:
		carro.dirigir(0.0, volante, clampf((v - vel) / 6.0, 0.0, 1.0))
	else:
		carro.dirigir(0.2, volante, 0.0)
