class_name ScopeConfig
extends Resource
## Mira que se monta na arma da mão (2x, 4x ou 8x). A foto é a mesma que aparece na tela (hud.gd).
## No arsenal e na prateleira, a foto é o ícone da mira.

@export var mira_nome := "Mira 2x"
## Índice da ampliação em Player.SIGHT_NAMES: 2 = 2x, 3 = 4x, 4 = 8x.
@export var ampliacao := 2
@export var foto: Texture2D


## As três miras, na ordem da prateleira.
static func catalogo() -> Array:
	var lista: Array = []
	var dados := [["Mira 2x", 2, "res://assets/hud/mira_2x.png"], ["Mira 4x", 3, "res://assets/hud/mira_4x.png"], ["Mira 8x", 4, "res://assets/hud/mira_8x.png"]]
	for d in dados:
		var m := ScopeConfig.new()
		m.mira_nome = d[0]
		m.ampliacao = d[1]
		m.foto = load(d[2]) as Texture2D
		lista.append(m)
	return lista
