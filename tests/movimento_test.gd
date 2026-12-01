extends SceneTree
## Teste (headless): o analógico só anda; CORRER faz correr (também parado, corre para a frente); mirar cancela a corrida;
## toque longo no MIRAR troca a ampliação. Usa a cena principal (com chão) e o caminho real de entrada do jogador.
## Rodar: godot --headless --path . -s res://tests/movimento_test.gd

var _failed := 0
var _p: Player


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


## Espera a velocidade estabilizar (ou até n quadros de física) e devolve a velocidade horizontal.
func _velocidade(frames: int) -> float:
	for i in frames:
		await physics_frame
	return Vector2(_p.velocity.x, _p.velocity.z).length()


func _run() -> void:
	await process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for c in main.get_children():
		if c is Player:
			_p = c
	# começa em campo aberto (sem coberturas no caminho)
	_p.global_position = Vector3(-20.0, 0.0, 20.0)
	for i in 30:
		await physics_frame
	var andar: float = _p.posture.walk_speed
	var correr: float = _p.posture.sprint_speed

	# 1) analógico totalmente empurrado: só anda (nunca corre sem o botão)
	_p.move_vec = Vector2(0, 1)
	var v := await _velocidade(90)
	_check("analógico no máximo anda (sem correr)", absf(v - andar) < 0.25 and v < correr - 0.5, "v=%.2f andar=%.2f" % [v, andar])

	# 2) CORRER liga: com o analógico, corre
	_p.on_button("sprint", true)
	_p.on_button("sprint", false)
	v = await _velocidade(90)
	_check("CORRER liga e o personagem corre", absf(v - correr) < 0.3, "v=%.2f correr=%.2f" % [v, correr])

	# 3) CORRER ligado, analógico solto: corre para a frente
	_p.move_vec = Vector2.ZERO
	v = await _velocidade(90)
	_check("CORRER sem analógico corre para a frente", absf(v - correr) < 0.3, "v=%.2f" % v)

	# 4) CORRER de novo desliga: volta a andar
	_p.on_button("sprint", true)
	_p.on_button("sprint", false)
	_p.move_vec = Vector2(0, 1)
	v = await _velocidade(90)
	_check("CORRER de novo desliga (volta a andar)", absf(v - andar) < 0.25, "v=%.2f" % v)

	# 5) mirar cancela a corrida (ao soltar a mira, não volta a correr sozinho)
	_p.on_button("sprint", true)
	_p.on_button("sprint", false)
	_p.on_button("aim", true)
	_p.on_button("aim", false)
	_check("mirar cancela a corrida", _p.sprint_held == false and _p.aim_on == true)
	_p.on_button("aim", true)
	_p.on_button("aim", false)
	_check("soltar a mira não volta a correr", _p.sprint_held == false and _p.aim_on == false)

	# 6) toque longo no MIRAR (com a mira ligada) troca a ampliação; toque curto só liga/desliga
	_p.sight_index = 0
	_p.on_button("aim", true)
	_p.on_button("aim", false)                  # toque curto: liga a mira
	var antes := _p.sight_index
	_check("toque curto liga a mira sem trocar ampliação", _p.aim_on and antes == 0)
	_p.on_button("aim", true)                   # segura
	for i in 30:
		await physics_frame                     # 0,5 s
	_p.on_button("aim", false)
	_check("toque longo troca a ampliação", _p.sight_index == 1, "sight=%d" % _p.sight_index)
	_p.on_button("aim", true)
	_p.on_button("aim", false)                  # toque curto desliga a mira
	_check("toque curto desliga a mira", _p.aim_on == false)

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
