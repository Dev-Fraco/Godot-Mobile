extends SceneTree
## Captura visual do mapa Dust 2 (precisa de tela): vista de cima, grama e pegadas no canteiro do sudeste, uma parede de
## tijolo da borda oeste, o túnel com as luminárias por dentro e o minimapa com o nome da área (Base A).
## Rodar: xvfb-run -a godot --path . --rendering-method gl_compatibility -s res://tests/visual/mapa_captura.gd
## As imagens vão para a pasta de dados do usuário (user://capturas_mapa/).

const SAIDA := "user://capturas_mapa"
const BASE_A := Vector3(-39.0, 0.0, 31.0)
const PEGADAS_CENTRO := Vector3(38.2, 0.0, 29.5)   # canteiro de grama a sudeste (zona G), onde os passos ficam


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

	# 1) vista de cima do mapa inteiro
	var cima := _camera(Vector3(0.0, 95.0, 55.0), Vector3(0.0, 0.0, 0.0))
	await _salva("01_mapa_de_cima")
	cima.queue_free()

	# 2) grama e pegadas no canteiro do sudeste: seis passos, alternando os pés
	for k in 6:
		mapa.marcar_pegada(Vector2(PEGADAS_CENTRO.x - 1.1 + k * 0.45, PEGADAS_CENTRO.z + 0.5 - k * 0.2 + (0.11 if k % 2 == 0 else -0.11)),
			Vector2(1.0, -0.2).normalized())
	_camera(PEGADAS_CENTRO + Vector3(-3.0, 2.2, 6.0), PEGADAS_CENTRO + Vector3(-1.0, 0.0, 0.0))
	await _salva("02_grama_e_pegadas")
	# de perto, a câmera mais baixa, sobre os carimbos
	_camera(PEGADAS_CENTRO + Vector3(0.0, 1.2, 3.5), PEGADAS_CENTRO + Vector3(0.0, 0.0, -0.5))
	await _salva("04_pegadas_de_perto")

	# 3) parede de tijolo da borda oeste (célula de x -50 a -48, z 0 a 2), vista de dentro do mapa
	_camera(Vector3(-44.5, 1.6, 1.0), Vector3(-49.0, 1.5, 1.0))
	await _salva("03_parede_tijolo")

	# 4) túnel por dentro: chão preto, teto preto e as luminárias penduradas (o jogador fica no túnel, para o minimapa)
	jog.global_position = Vector3(0.0, -3.2, -12.0)
	_camera(Vector3(0.0, -1.6, -17.0), Vector3(0.0, -2.0, 8.0))
	await _salva("05_tunel_com_luminarias")

	# 5) minimapa na Base A: o nome da área aparece no HUD
	jog.global_position = BASE_A
	_camera(BASE_A + Vector3(0.0, 6.0, 8.0), BASE_A)
	await _salva("06_base_a_e_minimapa")

	print("FIM")
	quit(0)
