extends SceneTree
## Teste (headless): ao pular, a câmera não sobe com o boneco. O boneco sobe e desce na tela; a câmera só
## acompanha o chão, e volta à altura normal depois do pouso.
## Rodar: godot --headless --path . -s res://tests/pulo_camera_test.gd

var _failed := 0


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var jogador: Player = null
	for c in main.get_children():
		if c is Player:
			jogador = c
	if jogador == null:
		print("FALHA sem jogador")
		quit(1)
		return
	jogador.global_position = Vector3(0.0, 0.0, 6.0)
	for i in 30:
		await physics_frame
		await process_frame
	var chao := jogador.global_position.y
	var cam := jogador.cam_rig.camera
	_check("parado: câmera na altura normal (chão + 1,5 m)", absf(cam.global_position.y - (chao + 1.5)) < 0.05,
		"cam=%.3f" % cam.global_position.y)

	jogador.on_button("jump", true)
	var pico := 0.0
	var desvio_camera := 0.0
	var desvio_x := 0.0
	for i in 60:
		await physics_frame
		await process_frame
		pico = maxf(pico, jogador.global_position.y - chao)
		desvio_camera = maxf(desvio_camera, absf(cam.global_position.y - (chao + 1.5)))
		desvio_x = maxf(desvio_x, absf(jogador.cam_rig.global_position.x - jogador.global_position.x))   # o eixo da câmera (sem o ombro)
	_check("pulo: o boneco sobe mais de 1 m", pico > 1.0, "pico=%.2f" % pico)
	_check("pulo: a câmera não sobe com o boneco", desvio_camera < 0.05, "desvio=%.3f" % desvio_camera)
	_check("pulo: a câmera continua seguindo o boneco na horizontal", desvio_x < 0.05, "desvio_x=%.3f" % desvio_x)
	_check("depois do pouso: câmera volta à altura normal",
		absf(cam.global_position.y - (jogador.global_position.y + 1.5)) < 0.05, "cam=%.3f jog=%.3f" % [cam.global_position.y, jogador.global_position.y])

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
