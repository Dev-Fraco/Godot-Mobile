class_name ArmorPickup
extends Area3D
## Caixa de equipamento no chão (camada 6 "pickups"). Quando o jogador pisa nela, equipa capacete ou colete e some por um
## tempo. Não troca uma proteção melhor e ainda intacta por uma pior.

const PICKUP_LAYER := 32      # camada 6 (bit 5)
const PLAYER_LAYER := 2       # camada 2 (jogador)
const RESPAWN_S := 15.0
const SIZE := Vector3(1.1, 0.5, 1.1)

@export var kind: String = "helmet"   # "helmet" ou "vest"
@export var level: int = 2            # 1 a 4

var _visual: MeshInstance3D
var _ready_to_take := true


func _ready() -> void:
	collision_layer = PICKUP_LAYER
	collision_mask = PLAYER_LAYER
	monitoring = true
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = SIZE
	shape.shape = box
	shape.position = Vector3(0, SIZE.y * 0.5, 0)
	add_child(shape)
	_visual = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = SIZE
	_visual.mesh = bm
	_visual.position = Vector3(0, SIZE.y * 0.5, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.4, 0.9) if kind == "helmet" else Color(0.9, 0.55, 0.15)
	_visual.material_override = mat
	add_child(_visual)
	body_entered.connect(_on_body_entered)


## Regra de troca: só substitui se a proteção atual estiver vazia, quebrada ou de nível menor ou igual.
func wants(player: Player) -> bool:
	if kind == "helmet":
		return player.helmet == 0 or player.helmet_dur <= 0.0 or player.helmet <= level
	return player.vest == 0 or player.vest_dur <= 0.0 or player.vest <= level


func try_take(player: Player) -> bool:
	if not _ready_to_take or not wants(player):
		return false
	player.equip_armor(kind, level)
	_ready_to_take = false
	_visual.visible = false
	set_deferred("monitoring", false)
	get_tree().create_timer(RESPAWN_S).timeout.connect(_respawn)
	return true


func _respawn() -> void:
	if not is_instance_valid(self):
		return
	_ready_to_take = true
	_visual.visible = true
	monitoring = true


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		try_take(body)
