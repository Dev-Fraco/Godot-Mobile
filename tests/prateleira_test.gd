extends SceneTree
## Teste (headless): a estante fica encostada na parede esquerda, dentro do campo; bloqueia o jogador e o tiro.
## Rodar: godot --headless --path . -s res://tests/prateleira_test.gd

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
	var estante: Prateleira = null
	var jogador: Player = null
	for c in main.get_children():
		if c is Prateleira:
			estante = c
		if c is Player:
			jogador = c
	_check("estante criada no campo", estante != null)
	if estante == null or jogador == null:
		quit(1)
		return
	var x_fundo := estante.position.x - Prateleira.PROFUNDIDADE * 0.5
	var x_frente := estante.position.x + Prateleira.PROFUNDIDADE * 0.5
	_check("fica encostada na parede esquerda (x=-40), sem entrar nela", x_fundo > -39.5 and x_fundo < -38.9, "fundo=%.2f" % x_fundo)
	_check("altura e largura dentro do campo", Prateleira.ALTURA <= 3.0 and Prateleira.LARGURA < 10.0)
	_check("tem colisão de ambiente", estante.find_children("*", "CollisionShape3D", true, false).size() > 10)

	# o tiro é bloqueado pela estante (camada 1)
	var space := estante.get_world_3d().direct_space_state
	var raio := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-30, 1.0, 0), Vector3(-38.5, 1.0, 0), 1))
	_check("tiro bate na estante", not raio.is_empty(), "hit=%s" % str(raio.get("collider", "-")))

	# o jogador não atravessa: anda para a estante e para antes da frente
	jogador.global_position = Vector3(-30.0, 0.0, 0.0)
	jogador.cam_rig.yaw = PI / 2.0       # a frente da câmera aponta para -X (para a parede)
	jogador.cam_rig.pitch = 0.0
	jogador.move_vec = Vector2(0, 1)
	for i in 150:
		await physics_frame
	jogador.move_vec = Vector2.ZERO
	_check("o jogador para diante da estante", jogador.global_position.x > x_frente - 0.05, "x=%.2f frente=%.2f" % [jogador.global_position.x, x_frente])
	_check("o jogador não entra na estante", jogador.global_position.x > x_fundo, "x=%.2f" % jogador.global_position.x)

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
