extends SceneTree
## Teste de PESQUISA (não faz parte do jogo): o caminhão do demo (MIT, código) roda com a física nativa VehicleBody3D no Godot 4.6?
## Mede: 1) acelera até uma velocidade; 2) vira (muda a orientação do corpo); 3) perde velocidade sem acelerador.
## Rodar: godot --headless --path . -s res://pesquisa_veiculo_teste.gd

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _initialize() -> void:
	_run()


func _quadros(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	await process_frame
	# chão de colisão (400 x 400 m)
	var chao := StaticBody3D.new()
	var forma := CollisionShape3D.new()
	var caixa := BoxShape3D.new()
	caixa.size = Vector3(400.0, 1.0, 400.0)
	forma.shape = caixa
	chao.add_child(forma)
	chao.position = Vector3(0.0, -0.5, 0.0)
	root.add_child(chao)

	var cena: PackedScene = load("res://vehicles/trailer_truck.tscn")
	var raiz: Node3D = cena.instantiate()
	var corpo: VehicleBody3D = raiz.get_node("Body")
	# o script do veículo exige estas duas referências (normalmente vêm da cena da cidade)
	corpo.turbometer = ProgressBar.new()
	corpo.turbo_animator = AnimationPlayer.new()
	raiz.position = Vector3(0.0, 1.0, 0.0)
	root.add_child(raiz)
	# mede o tempo até a suspensão assentar: |vy| < 0,3 m/s por 30 quadros seguidos (limite de 10 s)
	var estaveis := 0
	var quadros_ate_assentar := -1
	for i in 600:
		await physics_frame
		if absf(corpo.linear_velocity.y) < 0.3:
			estaveis += 1
			if estaveis >= 30 and quadros_ate_assentar < 0:
				quadros_ate_assentar = i + 1
		else:
			estaveis = 0
	print("assentamento: %s" % ("%.2f s (%d quadros de física)" % [quadros_ate_assentar / 60.0, quadros_ate_assentar] if quadros_ate_assentar > 0 else "não assentou em 10 s"))

	# critério: não atravessou o chão e parou de quicar (a altura de repouso depende do modelo e das rodas: observada ~0,13 m)
	var assentou := corpo.global_position.y > -0.05 and absf(corpo.linear_velocity.y) < 0.3
	_check("assenta no chão (não atravessa e para de quicar)", assentou,
		"y=%.2f vy=%.2f" % [corpo.global_position.y, corpo.linear_velocity.y])

	# 1) acelerar
	Input.action_press(&"accelerate", 1.0)
	await _quadros(240)    # 4 s
	var vel := corpo.linear_velocity.length()
	_check("acelera: passa de 5 m/s em 4 s", vel > 5.0, "v=%.2f m/s" % vel)
	Input.action_release(&"accelerate")

	# 2) virar: guarda a orientação, esterça para um lado e compara
	var yaw_antes := corpo.global_transform.basis.get_euler().y
	Input.action_press(&"turn_left", 1.0)
	await _quadros(120)    # 2 s com esterçamento
	Input.action_release(&"turn_left")
	var yaw_depois := corpo.global_transform.basis.get_euler().y
	var virou := absf(rad_to_deg(wrapf(yaw_depois - yaw_antes, -PI, PI)))
	_check("vira: o corpo muda de direção ao esterçar", virou > 10.0, "giro=%.1f graus" % virou)

	# 3) soltar o acelerador: a velocidade cai (atrito e resistência ao rolar)
	var v0 := corpo.linear_velocity.length()
	await _quadros(240)    # 4 s sem acelerar
	var v1 := corpo.linear_velocity.length()
	_check("sem acelerador: a velocidade cai", v1 < v0 - 0.5, "%.2f -> %.2f m/s" % [v0, v1])

	# sanidade: nada explodiu (velocidade finita e o corpo não caiu do mundo)
	_check("estável: sem NaN e dentro do mapa", is_finite(corpo.linear_velocity.length()) and corpo.global_position.y > -5.0)

	print("---")
	print("FALHAS: %d" % _falhas if _falhas > 0 else "TODOS OS TESTES DE VEÍCULO PASSARAM")
	quit(1 if _falhas > 0 else 0)
