extends SceneTree
## Teste (headless) do movimento do personagem encostado em superfícies: sobe escada (com analógico e com CORRER),
## não sobe parede alta, e a corrida automática para ao bater numa parede (de frente e de lado). Rodar:
## godot --headless --path . -s res://tests/player_movimento_test.gd

const FRENTE := -PI * 0.5        # cam_rig.yaw que faz a frente do personagem apontar para +X

var _failed := 0
var _player: Player


func _initialize() -> void:
	_run()


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _caixa(pos: Vector3, tam: Vector3, giro_y: float = 0.0) -> StaticBody3D:
	var c := StaticBody3D.new()
	var s := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = tam
	s.shape = b
	c.add_child(s)
	c.position = pos
	c.rotation.y = giro_y
	c.collision_layer = 1
	root.add_child(c)
	return c


func _quadros(n: int) -> void:
	for i in n:
		await physics_frame


## Coloca o personagem em `pos`, virado para +X, sem nenhum comando.
func _posicionar(pos: Vector3) -> void:
	_player.position = pos
	_player.velocity = Vector3.ZERO
	_player.move_vec = Vector2.ZERO
	_player.sprint_held = false
	_player.cancelar_corrida()
	_player.cam_rig.yaw = FRENTE
	_player.body_yaw = FRENTE
	_player.rotation.y = FRENTE
	await _quadros(30)


## Roda `n` quadros e devolve a maior altura e o maior x alcançados.
func _correr(n: int) -> Vector2:
	var altura := 0.0
	var x := -1e9
	for i in n:
		await physics_frame
		altura = maxf(altura, _player.global_position.y)
		x = maxf(x, _player.global_position.x)
	return Vector2(altura, x)


func _run() -> void:
	_caixa(Vector3(0.0, -0.5, 0.0), Vector3(80.0, 1.0, 80.0))
	# escada: 5 degraus de 0,2 m (cada um com 0,3 m de profundidade), de x = 2 a 3,5; plataforma de 1,0 m de x = 3,5 a 7,5
	for i in 5:
		var topo := 0.2 * float(i + 1)
		_caixa(Vector3(2.15 + 0.3 * float(i), topo * 0.5, 0.0), Vector3(0.3, topo, 4.0))
	_caixa(Vector3(5.5, 0.5, 0.0), Vector3(4.0, 1.0, 4.0))
	# parede lisa de frente em x = 10 e parede inclinada 30° em x = 16 (corrida na diagonal)
	_caixa(Vector3(10.0, 2.0, 0.0), Vector3(0.5, 4.0, 30.0))
	_caixa(Vector3(16.0, 2.0, 0.0), Vector3(0.5, 4.0, 30.0), 0.52)
	# parede alta, 1,5 m, em x = 30: não é degrau
	_caixa(Vector3(30.0, 0.75, 0.0), Vector3(0.5, 1.5, 6.0))

	_player = load("res://scenes/player.tscn").instantiate()
	root.add_child(_player)
	await _quadros(30)

	# 1) escada com analógico: anda para +X e chega ao topo (1,0 m)
	await _posicionar(Vector3(0.0, 0.05, 0.0))
	_player.move_vec = Vector2(0.0, 1.0)
	var r1 := await _correr(300)
	_player.move_vec = Vector2.ZERO
	_check("escada com analógico: sobe até o topo (1,0 m)", r1.x > 0.85, "altura máxima %.2f m, x máx %.2f" % [r1.x, r1.y])

	# 2) escada com CORRER: a corrida automática sobe a escada, sem parar no primeiro degrau
	await _posicionar(Vector3(0.0, 0.05, 0.0))
	_player.sprint_held = true
	var r2 := await _correr(200)
	_check("escada com CORRER: a corrida sobe até o topo", r2.x > 0.85, "altura máxima %.2f m, x máx %.2f" % [r2.x, r2.y])
	_player.sprint_held = false

	# 3) parede de 1,5 m: não é degrau, o personagem fica do lado de cá
	await _posicionar(Vector3(28.0, 0.05, 0.0))
	_player.move_vec = Vector2(0.0, 1.0)
	var r3 := await _correr(120)
	_player.move_vec = Vector2.ZERO
	_check("parede de 1,5 m não é degrau: o personagem não sobe nela", r3.x < 0.2 and r3.y < 29.8,
		"altura máxima %.2f m, x máx %.2f" % [r3.x, r3.y])

	# 4) CORRER de frente para a parede (x = 10), a partir da plataforma: para ao bater e fica parado
	await _posicionar(Vector3(8.6, 1.05, 0.0))
	_player.sprint_held = true
	await _correr(120)
	var parou := _player.velocity.length() < 0.05 and not _player.sprint_held
	_check("CORRER de frente para a parede: para ao bater e volta a ficar parado", parou,
		"vel %.2f, corrida %s, x %.2f" % [_player.velocity.length(), str(_player.sprint_held), _player.global_position.x])
	_check("CORRER de frente para a parede: não atravessa a parede", _player.global_position.x < 9.8,
		"x %.2f" % _player.global_position.x)
	_player.sprint_held = false

	# 5) CORRER na diagonal contra a parede inclinada (x = 16): para, em vez de deslizar correndo para sempre
	await _posicionar(Vector3(12.0, 0.05, 0.0))
	_player.cam_rig.yaw = FRENTE + 0.5
	_player.sprint_held = true
	await _correr(150)
	var parou_diagonal := _player.velocity.length() < 0.05 and not _player.sprint_held
	_check("CORRER na diagonal contra a parede: para, não desliza correndo", parou_diagonal,
		"vel %.2f, corrida %s" % [_player.velocity.length(), str(_player.sprint_held)])
	_player.sprint_held = false

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES DO MOVIMENTO PASSARAM")
	quit(1 if _failed > 0 else 0)
