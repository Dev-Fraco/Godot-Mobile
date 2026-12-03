extends SceneTree
## Captura visual do relevo do Comboio Fantasma (para conferir a aparência; não é teste de regressão).
## Rodar com tela (Xvfb):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-method gl_compatibility \
##     -s res://tests/comboio_terreno_captura.gd -- --saida=/caminho/absoluto/da/pasta

var _saida := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--saida="):
			_saida = a.substr("--saida=".length())
	_run()


func _quadros(n: int) -> void:
	for i in n:
		await process_frame


func _salvar(nome: String) -> void:
	await _quadros(12)
	var img: Image = root.get_texture().get_image()
	var caminho := _saida.path_join(nome)
	img.save_png(caminho)
	print("salvo: " + caminho)


func _run() -> void:
	await process_frame
	var mundo := Node3D.new()
	root.add_child(mundo)

	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-48.0, 35.0, 0.0)
	sol.light_energy = 1.1
	mundo.add_child(sol)

	var ambiente := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = ProceduralSkyMaterial.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.8
	ambiente.environment = env
	mundo.add_child(ambiente)

	var terreno := ComboioTerreno.new(1234)
	terreno.construir(false)
	mundo.add_child(terreno)
	await _quadros(5)

	var cam := Camera3D.new()
	cam.fov = 62.0
	mundo.add_child(cam)
	cam.current = true

	# 1) do platô da base A, olhando para o centro do mapa, 2 m acima do chão
	var ya: float = terreno.altura_em(96.0, 96.0)
	cam.global_position = Vector3(96.0, ya + 2.0, 96.0)
	cam.look_at(Vector3(256.0, terreno.altura_em(256.0, 256.0) + 6.0, 256.0))
	await _salvar("comboio_relevo_base_a.png")

	# 2) do alto, a 40 m da borda norte, olhando para o interior (montanhas e vale)
	cam.global_position = Vector3(256.0, terreno.altura_em(256.0, 40.0) + 30.0, 40.0)
	cam.look_at(Vector3(256.0, terreno.altura_em(256.0, 200.0), 200.0))
	await _salvar("comboio_relevo_vale.png")

	# 3) de cima, ortográfica: a grade do mapa inteiro (512 m)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 540.0
	cam.global_position = Vector3(256.0, 400.0, 256.0)
	cam.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	await _salvar("comboio_relevo_topo.png")

	quit(0)
