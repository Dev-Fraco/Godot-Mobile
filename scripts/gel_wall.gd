class_name GelWall
extends StaticBody3D
## Parede de gel: barreira física na camada gloo_wall. Some após o tempo limite ou quando a durabilidade acaba.
## Protótipo: plana (a especificação pede curva).

const LIFE := 20.0
const DURABILITY := 500.0

var hp := DURABILITY
var _life := LIFE


func _ready() -> void:
	collision_layer = 16
	collision_mask = 0
	set_meta("gel", true)
	var box := BoxShape3D.new()
	box.size = Vector3(2.2, 1.6, 0.25)
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position.y = 0.8
	add_child(shape)
	var mesh := BoxMesh.new()
	mesh.size = box.size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.85, 1.0, 0.75)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position.y = 0.8
	add_child(mi)


func _process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()


func take_damage(dmg: float) -> void:
	hp -= dmg
	if hp <= 0.0:
		queue_free()
