extends SceneTree
## Teste (headless): muralha se coloca em qualquer canto, a hora que quiser; limite de 5 (a sexta tira a primeira).
## Rodar: godot --headless --path . -s res://tests/muralha_colocacao_test.gd

var _failed := 0


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _coloca(p: Player, pos: Vector3, yaw: float) -> bool:
	p.global_position = pos
	p.cam_rig.yaw = yaw
	p.cam_rig.pitch = 0.0
	if p.muralha_ghost == null:  # MURO liga a prévia; depois de colocar ela continua ligada (não aperta de novo)
		p.on_button("gel", true)
		p.on_button("gel", false)
	for i in 6:
		await physics_frame      # deixa a prévia achar a posição
	var ok := p._muralha_ok
	p.on_button("fire", true)    # ATIRAR confirma a implantação (com a prévia verde)
	p.on_button("fire", false)
	await physics_frame
	return ok


func _run() -> void:
	await process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var p: Player = null
	for c in main.get_children():
		if c is Player:
			p = c
	for i in 20:
		await physics_frame

	# 1) qualquer canto e distância: a prévia fica verde e a muralha é colocada
	var pontos := [["frente", Vector3(0, 0, 12), 0.0], ["lado", Vector3(0, 0, 12), PI / 2],
		["canto (olhando para o centro do campo)", Vector3(-36, 0, 28), -PI / 2.0], ["perto da parede", Vector3(-2, 0, -2), 0.0], ["longe", Vector3(0, 0, 30), 0.0]]
	for pt in pontos:
		var ok := await _coloca(p, pt[1], pt[2])
		_check("coloca a muralha: %s" % pt[0], ok and p.muralhas.size() > 0 and p.muralhas.back().is_inside_tree())

	# 2) limite de 5: a sexta tira a primeira
	p.muralhas.clear()
	for m in main.get_children():
		if m is Muralha:
			m.queue_free()
	for i in 2:
		await physics_frame
	var colocadas := []
	# seis pontos com 10 m entre si (muralha tem 6 m de largura): cada uma cabe sem encostar na outra
	var pos_list := [Vector3(-30, 0, 18), Vector3(-20, 0, 18), Vector3(-10, 0, 18), Vector3(10, 0, 18), Vector3(20, 0, 18), Vector3(30, 0, 18)]
	for k in 6:
		await _coloca(p, pos_list[k], 0.0)
		colocadas.append(p.muralhas.back() if p.muralhas.size() > 0 else null)
	_check("limite de 5 muralhas ativas", p.muralhas.size() == 5, "n=%d" % p.muralhas.size())
	_check("a sexta tira a primeira colocada", colocadas[0] != null and not is_instance_valid(colocadas[0]) or colocadas[0] == null)
	_check("a segunda continua de pé (é a mais antiga agora)", p.muralhas.size() > 0 and p.muralhas[0] == colocadas[1])

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
