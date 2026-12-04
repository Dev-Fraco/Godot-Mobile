class_name ComboioFxExplosao
extends Node3D
## Animação de uma explosão: clarão, bola de fogo que cresce e some, anel de choque no chão e fagulhas que voam para fora.
## Não tem física e some sozinho ao fim de DURACAO s. Roda com a árvore pausada (o replay usa), por isso PROCESS_MODE_ALWAYS.

const DURACAO := 1.4        # s até sumir
const FAGULHAS := 14


## Cria a explosão como filha de pai, em centro, com o tamanho de raio (m).
static func criar(pai: Node, centro: Vector3, raio: float) -> ComboioFxExplosao:
	var fx := ComboioFxExplosao.new()
	fx.process_mode = Node.PROCESS_MODE_ALWAYS
	pai.add_child(fx)
	fx.global_position = centro
	fx._montar(raio)
	return fx


func _montar(raio: float) -> void:
	# clarão: a luz laranja cai depressa
	var luz := OmniLight3D.new()
	luz.light_color = Color(1.0, 0.6, 0.25)
	luz.light_energy = 8.0
	luz.omni_range = raio * 3.0
	add_child(luz)
	create_tween().tween_property(luz, "light_energy", 0.0, 0.6)

	# bola de fogo: cresce depressa, depois some
	var mat_bola := _material(Color(1.0, 0.55, 0.15))
	var bola := _malha(_esfera(1.0), mat_bola)
	bola.scale = Vector3.ONE * 0.2
	var tw := create_tween().set_parallel(true)
	tw.tween_property(bola, "scale", Vector3.ONE * raio * 0.9, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_method(_fixar_alfa.bind(mat_bola), 1.0, 0.0, 0.8).set_delay(0.3)

	# anel de choque no chão, que se espalha e some
	var mat_anel := _material(Color(1.0, 0.8, 0.5))
	var anel := MeshInstance3D.new()
	var cilindro := CylinderMesh.new()
	cilindro.top_radius = 1.0
	cilindro.bottom_radius = 1.0
	cilindro.height = 0.05
	cilindro.radial_segments = 24
	anel.mesh = cilindro
	anel.material_override = mat_anel
	anel.scale = Vector3(0.2, 1.0, 0.2)
	add_child(anel)
	var tw_anel := create_tween().set_parallel(true)
	tw_anel.tween_property(anel, "scale", Vector3(raio * 1.3, 1.0, raio * 1.3), 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw_anel.tween_method(_fixar_alfa.bind(mat_anel), 1.0, 0.0, 0.5).set_delay(0.2)

	# fagulhas: pequenas esferas que voam para fora e apagam
	for i in FAGULHAS:
		var mat := _material(Color(1.0, 0.7, 0.2))
		var f := _malha(_esfera(0.12), mat)
		var direcao := Vector3(randf_range(-1.0, 1.0), randf_range(0.2, 1.0), randf_range(-1.0, 1.0)).normalized()
		var tw_f := create_tween().set_parallel(true)
		tw_f.tween_property(f, "position", direcao * raio * randf_range(1.0, 1.6), 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw_f.tween_method(_fixar_alfa.bind(mat), 1.0, 0.0, 0.6).set_delay(0.4)

	get_tree().create_timer(DURACAO).timeout.connect(queue_free)


func _malha(malha: Mesh, mat: StandardMaterial3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = malha
	mi.material_override = mat
	add_child(mi)
	return mi


static func _esfera(raio: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = raio
	s.height = raio * 2.0
	return s


static func _material(cor: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = cor
	mat.emission_enabled = true
	mat.emission = cor
	mat.emission_energy_multiplier = 2.5
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat


static func _fixar_alfa(a: float, mat: StandardMaterial3D) -> void:
	var c := mat.albedo_color
	c.a = a
	mat.albedo_color = c
