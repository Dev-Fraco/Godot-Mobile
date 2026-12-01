extends SceneTree
## Teste (headless): muralha em U. Rodar: godot --headless --path . -s res://tests/muralha_test.gd

var _failed := 0


func _initialize() -> void:
	_run()


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _shot(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(from, to, 16)
	return space.intersect_ray(q)


func _run() -> void:
	# 1. distância da implantação
	_check("sem parede à frente: distância máxima", is_equal_approx(Muralha.placement_distance(false, 0.0), Muralha.MAX_DIST))
	_check("parede muito perto: mínima", is_equal_approx(Muralha.placement_distance(true, 0.5), Muralha.MIN_DIST))
	_check("parede no meio: a própria distância", is_equal_approx(Muralha.placement_distance(true, 4.0), 4.0))
	_check("curva: centro reto", Muralha.offset(0.0) == 0.0)
	_check("curva: ponta avança DEPTH", is_equal_approx(Muralha.offset(Muralha.WIDTH / 2.0), Muralha.DEPTH))

	# 2. janela: fechada bloqueia o tiro; aberta deixa passar; peitoril sempre bloqueia
	var m := Muralha.new()
	m.setup(false)
	root.add_child(m)
	await physics_frame
	await physics_frame
	var space := root.get_world_3d().direct_space_state
	var closed := _shot(space, Vector3(-0.5, 1.5, 6.0), Vector3(-0.5, 1.5, -6.0))
	_check("janela fechada bloqueia o tiro", not closed.is_empty() and closed.collider.has_meta("muralha"))
	var sill := _shot(space, Vector3(-0.5, 0.4, 6.0), Vector3(-0.5, 0.4, -6.0))
	_check("peitoril sempre bloqueia", not sill.is_empty())
	var wing := _shot(space, Vector3(2.5, 1.5, 6.0), Vector3(2.5, 1.5, -6.0))
	_check("pontas da curva bloqueiam", not wing.is_empty())

	m.toggle_window()
	for i in 120:
		await physics_frame
	_check("janela marcada como aberta", m.window_open())
	var open := _shot(space, Vector3(-0.5, 1.5, 6.0), Vector3(-0.5, 1.5, -6.0))
	_check("janela aberta deixa o tiro passar", open.is_empty(), "hit=%s" % str(open))
	var sill2 := _shot(space, Vector3(-0.5, 0.4, 6.0), Vector3(-0.5, 0.4, -6.0))
	_check("peitoril continua sólido com a janela aberta", not sill2.is_empty())

	# 3. prévia: sem colisão, e a checagem de lugar livre usa os blocos da própria muralha
	var g := Muralha.new()
	g.setup(true)
	root.add_child(g)
	await physics_frame
	_check("prévia não tem colisão", g.get_children().filter(func(c): return c is StaticBody3D).is_empty())
	_check("prévia tem blocos para checar o lugar", g.collision_pieces(Transform3D.IDENTITY).size() > 10)

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
