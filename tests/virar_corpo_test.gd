extends SceneTree
## Teste (headless): atirando para trás, o corpo gira até a mira com velocidade limitada (GIRO_CORPO), sem salto de
## uma vez. Vale no chão e no ar: no pulo, o corpo já começa a virar, e ao pousar não dá um giro de uma vez.
## Rodar: godot --headless --path . -s res://tests/virar_corpo_test.gd

var _failed := 0
const GIRO := 8.0    # rad/s: a mesma velocidade limite do giro do corpo (Player.GIRO_CORPO)


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


## Atira para trás (câmera virada 180° do corpo) e mede cada passo do corpo, até chegar à mira ou esgotar os quadros.
## Devolve [maior passo por quadro dividido pela velocidade limite, quadros até chegar, chegou].
func _gira(jog: Player, quadros: int) -> Array:
	var maior := 0.0
	var chegou_em := -1
	for i in quadros:
		var antes := jog.body_yaw
		await physics_frame
		var dt := jog.get_physics_process_delta_time()
		var passo := absf(wrapf(jog.body_yaw - antes, -PI, PI))
		if dt > 0.0:
			maior = maxf(maior, passo / (GIRO * dt))
		if chegou_em < 0 and absf(wrapf(jog.body_yaw - jog.cam_rig.yaw, -PI, PI)) < 0.05:
			chegou_em = i
	return [maior, chegou_em, chegou_em >= 0]


func _run() -> void:
	await process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var jog: Player = null
	for c in main.get_children():
		if c is Player:
			jog = c
	if jog == null:
		print("FALHA sem jogador")
		quit(1)
		return
	jog.global_position = Vector3(0.0, 0.0, 12.0)
	jog.cam_rig.yaw = 0.0
	jog.cam_rig.pitch = 0.0
	for i in 40:
		await physics_frame

	# 1) no chão: atira para trás
	jog.cam_rig.yaw = PI
	jog.on_button("fire", true)
	var r1: Array = await _gira(jog, 90)
	jog.on_button("fire", false)
	_check("no chão, o corpo gira sem salto (no máximo na velocidade limite)", r1[0] <= 1.05, "maior passo=%.2f x limite" % r1[0])
	_check("no chão, o corpo chega à mira", r1[2], "quadros=%d" % r1[1])
	for i in 30:
		await physics_frame

	# 2) pula; no ar, atira para trás
	jog.body_yaw = 0.0
	jog.rotation.y = 0.0
	jog.cam_rig.yaw = 0.0
	for i in 20:
		await physics_frame
	jog.on_button("jump", true)
	jog.on_button("jump", false)
	var no_ar := 0
	while no_ar < 8:
		await physics_frame
		if not jog.is_on_floor():
			no_ar += 1
	jog.cam_rig.yaw = PI
	jog.on_button("fire", true)
	var r2: Array = await _gira(jog, 120)
	jog.on_button("fire", false)
	_check("no ar e no pouso, o corpo gira sem salto", r2[0] <= 1.05, "maior passo=%.2f x limite" % r2[0])
	_check("no ar e no pouso, o corpo chega à mira", r2[2], "quadros=%d" % r2[1])

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
