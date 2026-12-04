class_name ComboioCenario
extends Node3D
## Cenário do Comboio Fantasma: junta relevo, cidade, passagem coberta e vegetação. Cada parte é uma classe própria.

var terreno: ComboioTerreno
var cidade: ComboioCidade
var tunel: ComboioTunel
var vegetacao: ComboioVegetacao
var gramado: ComboioGramado
var estrada: Node3D
var trincheiras: Node3D


## nivel: Baixo, Médio ou Ultra (ComboioQualidade). O Baixo monta como antes; Médio e Ultra trocam texturas, pedras e toras
## e põem gramado e rochas CC0.
func construir(semente: int = 1234, com_colisao: bool = true, nivel: int = ComboioQualidade.Nivel.BAIXO) -> void:
	var cfg := ComboioQualidade.config(nivel)
	terreno = ComboioTerreno.new(semente)
	terreno.construir(com_colisao, nivel)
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
	vegetacao.construir(terreno, 77, cfg.modelos_reais)
	add_child(vegetacao)
	# gramado e rochas CC0 (Médio e Ultra); o Baixo não monta nada
	gramado = ComboioGramado.new()
	gramado.construir(terreno, nivel, vegetacao)
	gramado.name = "Gramado"
	add_child(gramado)
	ComboioQualidade.aplicar(self, nivel)
