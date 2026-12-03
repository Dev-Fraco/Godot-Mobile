class_name Dummy
extends Target
## Bot parado com o mesmo boneco do jogador. Não atira e nunca morre: recebe o tiro, pisca e volta à vida inteira.
## Usa as mesmas caixas de colisão do Target (torso, membros e cabeça); o boneco articulado fica por cima.


var _rotulo: Label3D     # distância até o jogador (e a vida, se não for imortal), escrita em cima do bot
## Treino: imortal (a vida volta ao máximo a cada tiro). Adversário da partida: perde vida e cai, depois reaparece.
var imortal := true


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


## Distância até o jogador, em metros, sempre em cima do bot (e a vida, no adversário).
func _process(_delta: float) -> void:
	var jog := get_tree().get_first_node_in_group("jogadores") as Node3D
	if jog == null or _rotulo == null:
		return
	var texto := "%d m" % roundi(global_position.distance_to(jog.global_position))
	if not imortal:
		texto += "  HP %d" % roundi(maxf(hp, 0.0))
	_rotulo.text = texto


## Imortal (treino): o dano é aplicado (para o número na tela) e a vida volta ao máximo.
## Adversário: perde vida como qualquer alvo; com a vida zerada, some e reaparece depois.
func take_damage(dmg: float) -> void:
	if not imortal:
		super.take_damage(dmg)
		return
	hits_taken += 1
	hp = MAX_HP
	_flash()
