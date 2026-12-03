extends SceneTree
## Teste (headless): a câmera acompanha o boneco no pulo e na queda. Ela sobe e desce junto (1,5 m acima dele, com um
## atraso mínimo), continua seguindo na horizontal e volta à altura normal depois do pouso.
## Rodar: godot --headless --path . -s res://tests/pulo_camera_test.gd

const ALTURA_CAMERA := 1.5
const ATRASO_MAX := 0.2     # m: quanto a câmera pode ficar atrás do boneco no pulo ou na queda
const ESTABILIZA := 8       # quadros depois de um teleporte para a câmera alcançar o boneco (não é queda)

var _failed := 0


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


## Acompanha a câmera durante `quadros` quadros; o desvio só conta no ar e depois de `aquecer` quadros.
func _acompanha(jog: Player, quadros: int, aquecer: int) -> Dictionary:
	var cam := jog.cam_rig.camera
	var desvio_y := 0.0
	var desvio_x := 0.0
	var menor_y := 1e9
	var maior_y := -1e9
	var pico := -1e9
	for i in quadros:
		await physics_frame
		await process_frame
		if i >= aquecer and not jog.is_on_floor():
			desvio_y = maxf(desvio_y, absf(cam.global_position.y - (jog.global_position.y + ALTURA_CAMERA)))
		desvio_x = maxf(desvio_x, absf(jog.cam_rig.global_position.x - jog.global_position.x))   # o eixo da câmera (sem o ombro)
		menor_y = minf(menor_y, cam.global_position.y)
		maior_y = maxf(maior_y, cam.global_position.y)
		pico = maxf(pico, jog.global_position.y)
	return {"desvio_y": desvio_y, "desvio_x": desvio_x, "menor_y": menor_y, "maior_y": maior_y, "pico": pico}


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
	_check("parado: câmera na altura normal (chão + 1,5 m)", absf(cam.global_position.y - (chao + ALTURA_CAMERA)) < 0.05,
		"cam=%.3f" % cam.global_position.y)

	# pulo
	jogador.on_button("jump", true)
	var pulo := await _acompanha(jogador, 60, 0)
	_check("pulo: o boneco sobe mais de 1 m", pulo["pico"] - chao > 1.0, "pico=%.2f" % (pulo["pico"] - chao))
	_check("pulo: a câmera sobe com o boneco", pulo["desvio_y"] < ATRASO_MAX, "desvio=%.3f" % pulo["desvio_y"])
	_check("pulo: a câmera continua seguindo o boneco na horizontal", pulo["desvio_x"] < 0.05, "desvio_x=%.3f" % pulo["desvio_x"])
	_check("depois do pouso: câmera volta à altura normal",
		absf(cam.global_position.y - (jogador.global_position.y + ALTURA_CAMERA)) < 0.05,
		"cam=%.3f jog=%.3f" % [cam.global_position.y, jogador.global_position.y])

	# queda: o boneco é levado a 4 m (sem pulo) e cai; a câmera sobe até ele e desce junto
	jogador.global_position = Vector3(0.0, chao + 4.0, 6.0)
	jogador.velocity = Vector3.ZERO
	var queda := await _acompanha(jogador, 90, ESTABILIZA)
	_check("queda: a câmera desce junto com o boneco", queda["desvio_y"] < ATRASO_MAX, "desvio=%.3f" % queda["desvio_y"])
	_check("queda: a câmera desce pelo menos 3 m", queda["maior_y"] - queda["menor_y"] > 3.0,
		"desceu %.2f m" % (queda["maior_y"] - queda["menor_y"]))
	_check("queda: depois do pouso a câmera volta à altura normal",
		absf(cam.global_position.y - (jogador.global_position.y + ALTURA_CAMERA)) < 0.05,
		"cam=%.3f jog=%.3f" % [cam.global_position.y, jogador.global_position.y])

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
