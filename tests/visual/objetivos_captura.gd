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

	# 5) dentro das bases, com os bots e companheiros escondidos (eles ficam parados dentro das bases e tapam a vista)
	for n in get_nodes_in_group("targets") + get_nodes_in_group("allies"):
		(n as Node3D).visible = false
	# dentro da Base A: a porta no muro do sul e as janelas no muro do oeste
	_camera(Vector3(-36.0, 1.6, 36.0), Vector3(-39.0, 1.2, 40.5))
	await _salva("obj_05_base_a_porta_sul")
	_camera(Vector3(-40.0, 1.6, 33.0), Vector3(-48.0, 1.5, 31.0))
	await _salva("obj_06_base_a_janelas_oeste")

	# 6) dentro da Base B: a porta no muro do leste e as janelas no muro do norte
	_camera(Vector3(44.0, 1.6, -36.0), Vector3(48.0, 1.2, -31.0))
	await _salva("obj_07_base_b_porta_leste")
	_camera(Vector3(40.0, 1.6, -28.0), Vector3(39.0, 1.5, -40.0))
	await _salva("obj_08_base_b_janelas_norte")

	# 7) jogador no túnel: o minimapa troca para o mapa do subterrâneo e o texto diz "subterrâneo"
	jog.global_position = Vector3(0.0, -3.2, -12.0)
	_camera(Vector3(0.0, -1.6, -17.0), Vector3(0.0, -2.0, 8.0))
	await _salva("obj_09_minimapa_tunel")

	# 8) PING: o menu aberto (tipos em cima, regiões embaixo); depois duas marcas: DEFENDER em Base A e ATACAR na Praça Central
	var hud: Hud = null
	for n in mapa.find_children("*", "Hud", true, false):
		hud = n
	if hud != null:
		jog.global_position = Vector3(-22.0, 0.0, 22.0)
		_camera(Vector3(-22.0, 6.0, 30.0), Vector3(-22.0, 0.0, 22.0))
		var tela := hud.get_viewport_rect().size
		var rects: Dictionary = hud._ping_rects(tela)
		hud._press(81, hud._center("ping", tela), tela)
		hud._release(81)
		await _salva("obj_10_menu_ping")
		hud._press(82, (rects["tipos"][1] as Rect2).get_center(), tela)
		hud._release(82)
		hud._press(83, (rects["regioes"][1] as Rect2).get_center(), tela)
		hud._release(83)
		hud._press(84, hud._center("ping", tela), tela)
		hud._release(84)
		hud._press(85, (rects["tipos"][0] as Rect2).get_center(), tela)
		hud._release(85)
		hud._press(86, (rects["regioes"][3] as Rect2).get_center(), tela)
		hud._release(86)
		await _salva("obj_11_marcas_radar_e_esquadrao")

	print("FIM")
	quit(0)
