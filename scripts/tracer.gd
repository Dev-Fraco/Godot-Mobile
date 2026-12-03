class_name Tracer
extends RefCounted
## Bala em voo: um pontinho amarelo que sai da ponta do cano e anda até onde o tiro chegou, e some ao chegar.
## Visual: o tiro acerta na hora; o ponto só mostra o caminho da bala.
## Limite de pontos simultâneos (ShaderFX.rastros_max): o mais antigo sai quando o limite é atingido.

const VELOCIDADE := 120.0    # m/s do pontinho (visual)
const TAMANHO := 0.04        # raio do pontinho (m)
const TEMPO_MIN := 0.03      # s: mesmo um tiro curto aparece por um instante
const TEMPO_MAX := 1.5       # s: um tiro sem alvo pode ir a 1 km (ALCANCE_TIRO); o pontinho não fica no ar por minutos
static var _vivos: Array = []


## Tempo que o pontinho leva do cano até o ponto do impacto. Até ~180 m é a velocidade de sempre; mais longe, anda mais depressa.
static func duracao(comprimento: float) -> float:
	return clampf(comprimento / VELOCIDADE, TEMPO_MIN, TEMPO_MAX)


static func spawn(parent: Node, from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	if length < 0.05:
		return
	while _vivos.size() >= ShaderFX.rastros_max():
		var antigo = _vivos.pop_front()
		if is_instance_valid(antigo):
			(antigo as MeshInstance3D).queue_free()
	var mi := MeshInstance3D.new()
	var esfera := SphereMesh.new()
	esfera.radius = TAMANHO
	esfera.height = TAMANHO * 2.0
	esfera.radial_segments = 8
	esfera.rings = 4
	mi.mesh = esfera
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.9, 0.2)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	_vivos.append(mi)
	mi.global_position = from
	var dur := duracao(length)
	var anda := mi.create_tween()
	anda.tween_property(mi, "global_position", to, dur)
	mi.get_tree().create_timer(dur).timeout.connect(_expirar.bind(mi.get_instance_id()))


static func _expirar(id: int) -> void:
	var mi = instance_from_id(id)
	if mi == null or not is_instance_valid(mi):
		return
	_vivos.erase(mi)
	(mi as MeshInstance3D).queue_free()
