class_name Dummy
extends Target
## Bot parado com o mesmo boneco do jogador. Não atira e nunca morre: recebe o tiro, pisca e volta à vida inteira.
## Usa as mesmas caixas de colisão do Target (torso, membros e cabeça); o boneco articulado fica por cima.


var _rotulo: Label3D     # distância até o jogador, escrita em cima do bot


func _ready() -> void:
	super._ready()
	for c in get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).visible = false    # o boneco articulado substitui as caixas
	_rotulo = Label3D.new()
	_rotulo.text = "0 m"
	_rotulo.font_size = 64
	_rotulo.pixel_size = 0.008
	_rotulo.outline_size = 12
	_rotulo.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_rotulo.position = Vector3(0, 2.2, 0)
	add_child(_rotulo)
	add_child(AnimCharacter.new())


## Distância até o jogador, em metros, sempre em cima do bot.
func _process(_delta: float) -> void:
	var jog := get_tree().get_first_node_in_group("jogadores") as Node3D
	if jog == null or _rotulo == null:
		return
	_rotulo.text = "%d m" % roundi(global_position.distance_to(jog.global_position))


## Nunca morre: o dano é aplicado (para o número na tela) e a vida volta ao máximo.
func take_damage(dmg: float) -> void:
	hits_taken += 1
	hp = MAX_HP
	_flash()
