extends SceneTree
## Captura visual da estrada A-B com o carro sobre o asfalto. Não é teste de regressão.
## Rodar com tela (Xvfb):
##   xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-method gl_compatibility \
##     -s res://tests/comboio_estrada_captura.gd -- --saida=/caminho/absoluto/da/pasta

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
	cen.construir(1234, true)
	mundo.add_child(cen)

	# carro sobre a pista, a 150 m da base A, virado para a base B (o modelo anda para +Z)
	var ponto := Vector2(100.6, 150.0)
	var dir := Vector2(14.0, 164.0).normalized()
	var carro := ComboioVeiculo.new()
	carro.construir()
	carro.position = Vector3(ponto.x, ComboioEstrada.ALTURA + 1.0, ponto.y)
	carro.rotation.y = atan2(dir.x, dir.y)
	mundo.add_child(carro)
	await _quadros(150)

	var cam := Camera3D.new()
	cam.fov = 62.0
	mundo.add_child(cam)
	cam.current = true

	# 1) de trás do carro, a 9 m, olhando a estrada à frente
	var atras := carro.global_position - carro.global_transform.basis.z * 9.0 + Vector3(0.0, 4.0, 0.0)
	cam.global_position = atras
	cam.look_at(carro.global_position + carro.global_transform.basis.z * 14.0 + Vector3(0.0, 1.0, 0.0))
	await _salvar("estrada_atras_do_carro.png")

	# 2) do lado, perto da curva da estrada (vértice em (110, 260)), mostrando o talude
	cam.global_position = Vector3(128.0, ComboioEstrada.ALTURA + 9.0, 236.0)
	cam.look_at(Vector3(110.0, ComboioEstrada.ALTURA, 262.0))
	await _salvar("estrada_talude_curva.png")

	# 3) chegando à base B, vista de cima do lado
	cam.global_position = Vector3(372.0, ComboioEstrada.ALTURA + 22.0, 386.0)
	cam.look_at(Vector3(416.0, ComboioEstrada.ALTURA, 416.0))
	await _salvar("estrada_chegada_base_B.png")

	# 4) de cima, mapa inteiro com a estrada
	cam.global_position = Vector3(256.0, 420.0, 256.0)
	cam.look_at(Vector3(256.0, 0.0, 256.0))
	await _salvar("estrada_de_cima.png")
	quit(0)
