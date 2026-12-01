class_name Dummy
extends Target
## Bot parado com o mesmo boneco do jogador. Não atira e nunca morre: recebe o tiro, pisca e volta à vida inteira.
## Usa as mesmas caixas de colisão do Target (torso, membros e cabeça); o boneco articulado fica por cima.


func _ready() -> void:
	super._ready()
	for c in get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).visible = false    # o boneco articulado substitui as caixas
	add_child(AnimCharacter.new())


## Nunca morre: o dano é aplicado (para o número na tela) e a vida volta ao máximo.
func take_damage(dmg: float) -> void:
	hits_taken += 1
	hp = MAX_HP
	_flash()
