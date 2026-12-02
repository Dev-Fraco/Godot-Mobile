extends SceneTree
## Teste (headless): muralha se coloca em qualquer canto, a hora que quiser. Limite de MAX_MURALHAS (3) de pé ao mesmo
## tempo: ao colocar a quarta, a primeira (a mais antiga) desaparece e continuam três.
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


## Tira todas as muralhas de pé (a prévia fica).
func _limpa(main: Node, p: Player) -> void:
	p.muralhas.clear()
	for m in main.get_children():
		if m is Muralha and m != p.muralha_ghost:
			m.queue_free()
	for i in 2:
		await physics_frame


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

	_check("limite de muralhas de pé é 3", Player.MAX_MURALHAS == 3, str(Player.MAX_MURALHAS))

	# 1) qualquer canto e distância: a prévia fica verde e a muralha é colocada (uma de cada vez)
	var pontos := [["frente", Vector3(0, 0, 12), 0.0], ["lado", Vector3(0, 0, 12), PI / 2],
		["canto (olhando para o centro do campo)", Vector3(-36, 0, 28), -PI / 2.0], ["perto da parede", Vector3(-2, 0, -2), 0.0], ["longe", Vector3(0, 0, 30), 0.0]]
	for pt in pontos:
		await _limpa(main, p)
		var ok := await _coloca(p, pt[1], pt[2])
		_check("coloca a muralha: %s" % pt[0], ok and p.muralhas.size() == 1 and p.muralhas.back().is_inside_tree())

	# 2) limite: três de pé; a quarta entra e a primeira (a mais antiga) desaparece; continuam três
	await _limpa(main, p)
	var pos_list := [Vector3(-30, 0, 18), Vector3(-20, 0, 18), Vector3(-10, 0, 18), Vector3(10, 0, 18)]    # 10 m entre si: cada uma cabe sem encostar
	for k in 3:
		await _coloca(p, pos_list[k], 0.0)
	_check("três muralhas ficam de pé", p.muralhas.size() == 3, "n=%d" % p.muralhas.size())
	var primeira: Muralha = p.muralhas[0]
	var segunda: Muralha = p.muralhas[1]

	var quarta_pronta := await _coloca(p, pos_list[3], 0.0)
	_check("a quarta fica pronta para implantar (a prévia continua válida)", quarta_pronta)
	_check("com a quarta, continuam três muralhas", p.muralhas.size() == 3, "n=%d" % p.muralhas.size())
	_check("a primeira (mais antiga) sai da lista", not p.muralhas.has(primeira))
	await physics_frame
	await physics_frame
	_check("a primeira desaparece da cena", not is_instance_valid(primeira))
	_check("a segunda continua de pé e agora é a mais antiga", is_instance_valid(segunda) and p.muralhas[0] == segunda)
	_check("a quarta é a última da lista e está na cena", p.muralhas.back().is_inside_tree())

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
