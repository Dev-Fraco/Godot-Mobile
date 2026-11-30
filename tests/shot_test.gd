extends SceneTree
## Captura de tela (precisa de tela, ex.: xvfb-run). Salva o personagem em 4 estados em OUT_DIR.
## Rodar: xvfb-run -a godot --path . --rendering-method gl_compatibility -s res://tests/shot_test.gd
## As imagens vão para a pasta de dados do usuário (capturas/).

const OUT_DIR := "user://capturas"


func _initialize() -> void:
	_run()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png("%s/%s.png" % [ProjectSettings.globalize_path(OUT_DIR), name])
	print("salvo ", name)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames(5)
	var player: Player = null
	for c in main.get_children():
		if c is Player:
			player = c
	player.cam_rig.yaw = 0.0
	# parado
	await _frames(30)
	await _shot("1_parado")
	# correndo (pelo analógico acima do limiar, pelo botão)
	player.move_vec = Vector2(0, 1)
	player.sprint_held = true
	await _frames(40)
	await _shot("2_correndo")
	player.move_vec = Vector2.ZERO
	player.sprint_held = false
	await _frames(40)
	# pulando
	player.jump_pending = true
	await _frames(12)
	await _shot("3_pulando")
	await _frames(60)
	# agachado
	player.set_posture(1)
	await _frames(40)
	await _shot("4_agachado")
	main.queue_free()
	await process_frame
	quit(0)
