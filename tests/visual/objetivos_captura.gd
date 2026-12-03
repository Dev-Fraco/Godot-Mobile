extends SceneTree
## Captura visual dos objetivos A e B (precisa de tela): a faixa da entrada na cor do time, a placa com o nome da entrada,
## a letra deitada no chão, e o minimapa com a letra de cada base (a que está fora do alcance fica na borda do radar).
## Rodar: xvfb-run -a godot --path . --rendering-method gl_compatibility -s res://tests/visual/objetivos_captura.gd
## As imagens vão para a pasta de dados do usuário (user://capturas_mapa/, prefixo obj_).

const SAIDA := "user://capturas_mapa"


func _initialize() -> void:
	_run()


func _salva(nome: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(SAIDA)
	img.save_png(SAIDA + "/" + nome + ".png")
	print("salvo ", nome, " -> ", ProjectSettings.globalize_path(SAIDA + "/" + nome + ".png"))


func _camera(pos: Vector3, alvo: Vector3) -> Camera3D:
	var cam := Camera3D.new()
	cam.fov = 60.0
	root.add_child(cam)
	cam.global_position = pos
	cam.look_at(alvo, Vector3.UP)
	cam.make_current()
	return cam


func _run() -> void:
	await process_frame
	var mapa: Node = load("res://scenes/dust2.tscn").instantiate()
	root.add_child(mapa)
	for i in 5:
		await process_frame
	var jog: Player = null
	for c in mapa.find_children("*", "", true, false):
		if c is Player:
			jog = c
	jog.visible = false
	jog.set_physics_process(false)

	# 1) Base A pela entrada principal (faixa azul no chão e placa "Base A / Entrada Principal")
	_camera(Vector3(-22.0, 3.0, 29.0), Vector3(-36.0, 0.5, 31.0))
	await _salva("obj_01_entrada_base_a")

	# 2) Base B pela entrada oeste (faixa laranja e placa "Base B / Entrada Oeste")
	_camera(Vector3(22.0, 3.0, -31.0), Vector3(36.0, 0.5, -31.0))
	await _salva("obj_02_entrada_base_b")

	# 3) de cima e de frente: a letra A deitada no chão da base
	_camera(Vector3(-39.0, 16.0, 35.0), Vector3(-39.0, 0.0, 31.0))
	await _salva("obj_03_letra_base_a_de_cima")

	# 4) minimapa com o jogador na praça perto da Base A: A aparece no radar; B, fora do alcance, fica na borda
	jog.global_position = Vector3(-22.0, 0.0, 22.0)
	_camera(Vector3(-22.0, 6.0, 30.0), Vector3(-22.0, 0.0, 22.0))
	await _salva("obj_04_minimapa_letras")

	print("FIM")
	quit(0)
