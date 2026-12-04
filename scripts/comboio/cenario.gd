class_name ComboioCenario
extends Node3D
## Cenário do Comboio Fantasma: junta relevo, cidade, passagem coberta e vegetação. Cada parte é uma classe própria.

var terreno: ComboioTerreno
var cidade: ComboioCidade
var tunel: ComboioTunel
var vegetacao: ComboioVegetacao
var estrada: Node3D
var trincheiras: Node3D


func construir(semente: int = 1234, com_colisao: bool = true) -> void:
	terreno = ComboioTerreno.new(semente)
	terreno.construir(com_colisao)
	add_child(terreno)
	# a estrada entra logo depois do terreno: a pista e o talude já estão no relevo gerado por ComboioTerrenoGerador
	estrada = ComboioEstrada.construir()
	add_child(estrada)
	cidade = ComboioCidade.new()
	cidade.construir()
	add_child(cidade)
	tunel = ComboioTunel.new()
	tunel.construir()
	add_child(tunel)
	# as trincheiras vêm antes da vegetação, que não nasce dentro delas
	trincheiras = Node3D.new()
	trincheiras.name = "Trincheiras"
	add_child(trincheiras)
	var centros := PackedVector2Array()
	for loc in ComboioTrincheira.escolher_locais(terreno):
		var c: Vector2 = loc.centro
		trincheiras.add_child(ComboioTrincheira.construir(Vector3(c.x, terreno.altura_em(c.x, c.y), c.y), loc.para_onde))
		centros.append(c)
	vegetacao = ComboioVegetacao.new()
	vegetacao.evitar = centros
	vegetacao.construir(terreno)
	add_child(vegetacao)
