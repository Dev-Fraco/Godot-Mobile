extends SceneTree
## Teste (com Xvfb, toque real): botões do HUD de jogo respondem ao toque (regressão da emulação de mouse).
## Rodar: xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-method gl_compatibility -s res://tests/hud_real_touch_test.gd

var _failed := 0


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _touch(pos: Vector2, pressed: bool, idx: int = 0) -> void:
	var t := InputEventScreenTouch.new()
	t.index = idx
	t.pressed = pressed
	t.position = pos
	Input.parse_input_event(t)


func _hold(pos: Vector2, frames: int) -> void:
	_touch(pos, true)
	for i in frames:
		await process_frame
	_touch(pos, false)
	for i in 5:
		await process_frame


func _run() -> void:
	await process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await process_frame
	var player: Player = null
	var hud: Hud = null
	for c in main.get_children():
		if c is Player:
			player = c
		if c is CanvasLayer:
			hud = c.get_child(0) as Hud
	var size := root.get_visible_rect().size
	# ATIRAR segurado mantém o tiro
	await _hold_check(hud._center("fire", size), "ATIRAR segurado mantém o tiro", func() -> bool: return player.fire_held)
	_check("ATIRAR solto para", player.fire_held == false)
	# CORRER: um toque liga, outro desliga
	var sprint0 := player.sprint_held
	await _hold(hud._center("sprint", size), 2)
	_check("CORRER liga com toque", player.sprint_held != sprint0, "sprint=%s" % str(player.sprint_held))
	await _hold(hud._center("sprint", size), 2)
	_check("CORRER de novo desliga", player.sprint_held == sprint0)
	# MIRAR liga e desliga a mira
	var aim0 := player.aim_on
	await _hold(hud._center("aim", size), 2)
	_check("MIRAR liga a mira", player.aim_on != aim0)
	await _hold(hud._center("aim", size), 2)
	_check("MIRAR de novo desliga a mira", player.aim_on == aim0)
	# recarga e agachar
	player.mag = 5
	await _hold(hud._center("reload", size), 2)
	_check("RECARGA começa a recarregar", player.reloading)
	await _hold(hud._center("crouch", size), 2)
	_check("AGACHAR agacha", player.posture_state == 1, "postura=%d" % player.posture_state)
	await _hold(hud._center("crouch", size), 2)
	_check("AGACHAR de novo levanta", player.posture_state == 0)
	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)


func _hold_check(pos: Vector2, name: String, cond: Callable) -> void:
	_touch(pos, true)
	for i in 3:
		await process_frame
	_check(name, cond.call())
	_touch(pos, false)
	for i in 5:
		await process_frame
