extends SceneTree
## Teste (headless): correndo, virar a câmera depressa não faz o boneco parar. Um giro de 180° ou 90° num quadro
## mantém a velocidade de corrida e a direção segue a câmera. (Antes, cada eixo andava com ACCEL e a velocidade
## passava por zero no meio do giro.)
## Rodar: godot --headless --path . -s res://tests/corrida_curva_test.gd

var _failed := 0


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _quadros(n: int) -> void:
	for i in n:
		await physics_frame


## Vira a câmera de uma vez e anda 1 s: devolve a menor velocidade horizontal no caminho e a direção final.
func _vira(jog: Player, giro: float) -> Array:
	jog.cam_rig.yaw += giro
	var minimo := 99.0
	for i in 60:
		await physics_frame
		minimo = minf(minimo, Vector2(jog.velocity.x, jog.velocity.z).length())
	var v := Vector2(jog.velocity.x, jog.velocity.z).normalized()
	var frente := Vector2(-sin(jog.cam_rig.yaw), -cos(jog.cam_rig.yaw))
	return [minimo, v.dot(frente)]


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
		print("FALHA cena sem jogador")
		quit(1)
		return
	jog.global_position = Vector3(0.0, 0.0, 12.0)
	jog.cam_rig.yaw = 0.0
	jog.cam_rig.pitch = 0.0
	await _quadros(30)
	jog.on_button("sprint", true)
	jog.on_button("sprint", false)     # CORRER liga (é um botão de liga/desliga)
	await _quadros(60)
	var antes := Vector2(jog.velocity.x, jog.velocity.z).length()
	_check("corre em frente antes de virar", jog.sprint_held and antes > 5.0, "v=%.2f" % antes)

	var giro180: Array = await _vira(jog, PI)
	_check("180° de uma vez: a velocidade não zera no meio do giro", giro180[0] > 5.0, "menor=%.2f" % giro180[0])
	_check("180° de uma vez: segue a câmera", giro180[1] > 0.95, "cos=%.3f" % giro180[1])
	_check("180° de uma vez: continua correndo", jog.sprint_held, "")

	var giro90: Array = await _vira(jog, PI / 2.0)
	_check("90° de uma vez: a velocidade não zera", giro90[0] > 5.0, "menor=%.2f" % giro90[0])
	_check("90° de uma vez: segue a câmera", giro90[1] > 0.95, "cos=%.3f" % giro90[1])
	_check("90° de uma vez: continua correndo", jog.sprint_held and jog.velocity.length() > 5.0, "v=%.2f" % jog.velocity.length())

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
