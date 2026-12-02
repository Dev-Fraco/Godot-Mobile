extends "res://scripts/main.gd"
## Mapa estilo Dust 2 com layout próprio (inspirado no mapa, sem geometria ou texturas do original).
## A geometria vem de assets/mapas/dust2/dust2.glb, gerado por tools/dust2/construir_glb.py a partir de tools/dust2/grade.txt.
## Os materiais são procedurais (ruído do Godot), então o mapa não depende de assets baixados.

const MAPA := preload("res://assets/mapas/dust2/dust2.glb")
## Spawn dos Terroristas (sudoeste) e dos Contra-Terroristas (nordeste), em metros.
const SPAWN_T := Vector3(-39.0, 0.0, 37.0)
const SPAWN_CT := Vector3(29.0, 0.0, -44.0)


func _posicao_inicial() -> Vector3:
	return SPAWN_T


func _build_field() -> void:
	var mapa := MAPA.instantiate() as Node3D
	mapa.name = "Mapa"
	add_child(mapa)
	for mi in _malhas(mapa):
		mi.material_override = _material(mi.name)
		mi.create_trimesh_collision()     # colisão estática com o formato exato de cada parte
	# arsenal perto do spawn T (a estante é o único jeito de escolher armas no mapa)
	var estante := Prateleira.new()
	estante.name = "Prateleira"
	add_child(estante)
	estante.expor(WeaponConfig.catalogo(), ScopeConfig.catalogo())
	estante.position = Vector3(-46.0, 0.0, 44.0)
	_place_pickup("helmet", 2, Vector3(-36.0, 0.0, 42.0))
	_place_pickup("vest", 2, Vector3(-34.0, 0.0, 40.0))


func _malhas(no: Node) -> Array:
	var lista: Array = []
	if no is MeshInstance3D:
		lista.append(no)
	for filho in no.get_children():
		lista.append_array(_malhas(filho))
	return lista


## Material procedural por parte do mapa: cor, ruído de albedo e de relevo (normal), mapeamento triplanar (sem UVs).
func _material(parte: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var cor := Color(0.45, 0.43, 0.38)
	var escala := 0.35
	match parte:
		"piso_site_a", "piso_site_b":
			cor = Color(0.72, 0.62, 0.44)     # areia dos sites
		"paredes":
			cor = Color(0.66, 0.6, 0.5)       # reboco claro
		"caixas":
			cor = Color(0.52, 0.36, 0.2)      # madeira
			escala = 0.6
		"pilares":
			cor = Color(0.5, 0.48, 0.45)      # concreto
	mat.albedo_color = cor
	mat.albedo_texture = _ruido(0.9, 3)
	mat.normal_enabled = true
	mat.normal_texture = _ruido(0.6, 4, true)
	mat.normal_scale = 0.3     # relevo suave: o ruído forte deixava o chão e as paredes granulados
	mat.roughness = 0.9
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(escala, escala, escala)
	return mat


func _ruido(freq: float, oitavas: int, como_normal: bool = false) -> NoiseTexture2D:
	var ruido := FastNoiseLite.new()
	ruido.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	ruido.frequency = freq * 0.02
	ruido.fractal_octaves = oitavas
	var tex := NoiseTexture2D.new()
	tex.noise = ruido
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	if como_normal:
		tex.as_normal_map = true
		tex.bump_strength = 4.0
	return tex
