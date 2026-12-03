class_name ComboioLancadorDrone
extends RefCounted
## Controle de uso dos drones numa partida: cada jogador tem um drone só por partida. reiniciar() começa uma nova partida.

var _usados: Dictionary = {}


func pode_lancar(jogador: int) -> bool:
	return not _usados.has(jogador)


## Marca o drone do jogador como usado. Retorna false se ele já usou o seu nesta partida.
func registrar_uso(jogador: int) -> bool:
	if not pode_lancar(jogador):
		return false
	_usados[jogador] = true
	return true


func reiniciar() -> void:
	_usados.clear()
