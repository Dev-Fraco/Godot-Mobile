class_name GelWall
extends StaticBody3D
## Parede de gel: barreira curva (arco de 50°) na camada gloo_wall. Some após o tempo limite
## ou quando a durabilidade acaba. Os segmentos são corpos de colisão e malhas próprias.

const LIFE := 20.0
const DURABILITY := 500.0
const RADIUS := 2.2
const HEIGHT := 1.6
const ARC_DEG := 50.0
const SEGMENTS := 7
const THICK := 0.25

var hp := DURABILITY
var _life := LIFE


func _ready() -> void:
	collision_layer = 16
	collision_mask = 0
	set_meta("gel", true)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.85, 1.0, 0.75)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var step := deg_to_rad(ARC_DEG) / SEGMENTS
	var start := -deg_to_rad(ARC_DEG) * 0.5
	for i in SEGMENTS:
		var a := start + step * (i + 0.5)
		var seg_len := 2.0 * RADIUS * sin(step * 0.5) + 0.02
		var pos := Vector3(sin(a) * RADIUS, HEIGHT * 0.5, -cos(a) * RADIUS)
		var box := BoxShape3D.new()
		box.size = Vector3(seg_len, HEIGHT, THICK)
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.position = pos
		shape.rotation.y = -a
		add_child(shape)
		var mesh := BoxMesh.new()
		mesh.size = box.size
		mesh.material = mat
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.position = pos
		mi.rotation.y = -a
		add_child(mi)


func _process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()


func take_damage(dmg: float) -> void:
	hp -= dmg
	if hp <= 0.0:
		queue_free()
