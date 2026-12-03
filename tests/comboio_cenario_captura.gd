extends SceneTree
## Captura visual do cenário do Comboio Fantasma (cidade, entrada da passagem e vista de cima). Não é teste de regressão.
## Rodar com tela (Xvfb):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-method gl_compatibility \
##     -s res://tests/comboio_cenario_captura.gd -- --saida=/caminho/absoluto/da/pasta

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

	var cen := ComboioCenario.new()
	cen.construir(1234, false)
	mundo.add_child(cen)
	await _quadros(5)

	var cam := Camera3D.new()
	cam.fov = 62.0
	mundo.add_child(cam)
	cam.current = true

	# 1) cidade, do sudoeste, a 6 m acima da plataforma
	cam.global_position = Vector3(300.0, ComboioTerrenoGerador.ALTURA_CIDADE + 6.0, 262.0)
	cam.look_at(Vector3(330.0, ComboioTerrenoGerador.ALTURA_CIDADE + 2.0, 300.0))
	await _salvar("cenario_cidade.png")

	# 2) entrada da passagem coberta, vista do oeste
	cam.global_position = Vector3(124.0, 18.0, 220.0)
	cam.look_at(Vector3(170.0, 11.0, 220.0))
	await _salvar("cenario_passagem.png")

	# 3) de cima, ortográfica, mapa inteiro
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 540.0
	cam.global_position = Vector3(256.0, 400.0, 256.0)
	cam.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	await _salvar("cenario_topo.png")

	quit(0)
