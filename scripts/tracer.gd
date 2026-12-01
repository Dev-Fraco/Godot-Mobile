class_name Tracer
extends RefCounted
## Rastro da bala: um traço fino e claro que sai da ponta do cano e vai até onde o tiro chegou. Some em instantes.
## Limite de rastros simultâneos (ShaderFX.rastros_max): o mais antigo sai quando o limite é atingido.

const LIFE_S := 0.09
const THICK := 0.025
static var _vivos: Array = []


static func spawn(parent: Node, from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	if length < 0.05:
		return
	while _vivos.size() >= ShaderFX.rastros_max():
		var antigo = _vivos.pop_front()
		if is_instance_valid(antigo):
			(antigo as MeshInstance3D).queue_free()
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(THICK, THICK, 1.0)
	mi.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.92, 0.5)
	mi.material_override = mat
	parent.add_child(mi)
	_vivos.append(mi)
	mi.global_position = (from + to) * 0.5
	mi.look_at(to, Vector3.UP)           # primeiro a direção, depois o comprimento (look_at zera a escala)
	mi.scale = Vector3(1.0, 1.0, length)
	mi.get_tree().create_timer(LIFE_S).timeout.connect(_expirar.bind(mi.get_instance_id()))


static func _expirar(id: int) -> void:
	var mi = instance_from_id(id)
	if mi == null or not is_instance_valid(mi):
		return
	_vivos.erase(mi)
	(mi as MeshInstance3D).queue_free()
