class_name ComboioCenario
extends Node3D
## Cenário do Comboio Fantasma: junta relevo, cidade, passagem coberta e vegetação. Cada parte é uma classe própria.

var terreno: ComboioTerreno
var cidade: ComboioCidade
var tunel: ComboioTunel
var vegetacao: ComboioVegetacao


func construir(semente: int = 1234, com_colisao: bool = true) -> void:
	terreno = ComboioTerreno.new(semente)
	terreno.construir(com_colisao)
	add_child(terreno)
	cidade = ComboioCidade.new()
	cidade.construir()
	add_child(cidade)
	tunel = ComboioTunel.new()
	tunel.construir()
	add_child(tunel)
	vegetacao = ComboioVegetacao.new()
	vegetacao.construir(terreno)
	add_child(vegetacao)
