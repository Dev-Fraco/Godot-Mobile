class_name ComboioLancadorDrone
extends RefCounted
## Controle de uso dos drones numa partida. Regra de jogo: cada jogador tem um drone só por partida (uso_infinito = false).
## Teste: uso_infinito = true deixa lançar quantos drones forem preciso. reiniciar() começa uma nova partida.

## Teste: o drone pode ser lançado quantas vezes quiser. Mude para false para a regra de um por partida.
const USO_INFINITO_PADRAO := true

var uso_infinito := USO_INFINITO_PADRAO
var _usados: Dictionary = {}


func pode_lancar(jogador: int) -> bool:
	return uso_infinito or not _usados.has(jogador)


## Marca o drone do jogador como usado. Retorna false se ele já usou o seu nesta partida (com o uso infinito, sempre true).
func registrar_uso(jogador: int) -> bool:
	if not pode_lancar(jogador):
		return false
	if not uso_infinito:
		_usados[jogador] = true
	return true


func reiniciar() -> void:
	_usados.clear()
