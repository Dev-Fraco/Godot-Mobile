class_name Target
extends Node3D
## Alvo humanoide de treino (cápsulas e caixas). Cabeça e corpo são corpos separados, em camadas de física diferentes,
## para que o tiro saiba a região atingida. Pode patrulhar entre dois pontos.

const MAX_HP := 200.0
const RESPAWN_S := 3.0

var hp := MAX_HP
var _body: StaticBody3D
var _head: StaticBody3D
var _mat: StandardMaterial3D
var _tween: Tween


func _ready() -> void:
	add_to_group("targets")
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.75, 0.3, 0.25)
	_body = _hitbox(4, "body", _box_shape(Vector3(0.6, 1.6, 0.35)), Vector3(0, 0.8, 0))
	_head = _hitbox(8, "head", _sphere_shape(0.2), Vector3(0, 1.75, 0))
	_visual(_box_mesh(Vector3(0.6, 0.9, 0.35)), Vector3(0, 1.15, 0))
	_visual(_box_mesh(Vector3(0.5, 0.8, 0.3)), Vector3(0, 0.4, 0))
	_visual(_sphere_mesh(0.2), Vector3(0, 1.75, 0))


func torso_position() -> Vector3:
	return global_position + Vector3(0, 1.2, 0)


func take_damage(dmg: float) -> void:
	if hp <= 0.0:
		return
	hp -= dmg
	_flash()
	if hp <= 0.0:
		visible = false
		_body.collision_layer = 0
		_head.collision_layer = 0
		get_tree().create_timer(RESPAWN_S).timeout.connect(_respawn)


func set_patrol(a: Vector3, b: Vector3, speed: float) -> void:
	position = a
	var dist := a.distance_to(b)
	var t := dist / maxf(speed, 0.1)
	_tween = create_tween().set_loops()
	_tween.tween_property(self, "position", b, t)
	_tween.tween_property(self, "position", a, t)


func _respawn() -> void:
	hp = MAX_HP
	visible = true
	_body.collision_layer = 4
	_head.collision_layer = 8


func _flash() -> void:
	_mat.albedo_color = Color(1.0, 0.2, 0.2)
	get_tree().create_timer(0.12).timeout.connect(func(): _mat.albedo_color = Color(0.75, 0.3, 0.25))


func _hitbox(layer: int, region: String, shape: Shape3D, pos: Vector3) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = layer
	sb.collision_mask = 0
	sb.set_meta("target", self)
	sb.set_meta("region", region)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = pos
	sb.add_child(cs)
	add_child(sb)
	return sb


func _visual(mesh: Mesh, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = _mat
	add_child(mi)


func _box_shape(size: Vector3) -> BoxShape3D:
	var s := BoxShape3D.new()
	s.size = size
	return s


func _sphere_shape(r: float) -> SphereShape3D:
	var s := SphereShape3D.new()
	s.radius = r
	return s


func _box_mesh(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


func _sphere_mesh(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	return m
