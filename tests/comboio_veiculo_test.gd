extends SceneTree
## Teste (headless) da física do carro do Comboio Fantasma (modelo Kenney CC0, suspensão própria): assenta sem tombar,
## liga só com as cinco peças, anda para a frente, vira para o lado certo e freia. Chão plano de teste, sem estrada.
## Rodar: godot --headless --path . -s res://tests/comboio_veiculo_test.gd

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


func _run() -> void:
	await process_frame
	var chao := StaticBody3D.new()
	var f := CollisionShape3D.new()
	var caixa := BoxShape3D.new()
	caixa.size = Vector3(400.0, 0.2, 400.0)
	f.shape = caixa
	chao.add_child(f)
	chao.position = Vector3(0.0, -0.1, 0.0)
	root.add_child(chao)
	var c := ComboioVeiculo.new()
	c.construir()
	c.position = Vector3(0.0, 1.0, 0.0)
	root.add_child(c)

	# 1. assentar: sem tombar, com as quatro rodas no chão
	await _quadros(240)
	var contatos := 0
	for r in c.rodas:
		if r.contato:
			contatos += 1
	_check("assenta com as quatro rodas no chão", contatos == 4, "%d contatos" % contatos)
	_check("altura de repouso perto de 0,29 m (suspensão, sem tombar)", absf(c.global_position.y - 0.288) < 0.08,
		"y=%.3f" % c.global_position.y)
	var inclinacao := c.global_transform.basis.y.angle_to(Vector3.UP)
	_check("não tomba em repouso (inclinação < 3°)", inclinacao < deg_to_rad(3.0), "%.2f°" % rad_to_deg(inclinacao))

	# 2. ignição: só com as cinco peças
	c.ligar()
	_check("não liga sem peças", c.estado != ComboioVeiculo.Estado.LIGADO and c.estado != ComboioVeiculo.Estado.LIGANDO)
	c.pecas.assign(ComboioVeiculo.PECAS_OBRIGATORIAS)
	c.ligar()
	await _quadros(120)
	_check("liga com as cinco peças (LIGADO depois de 1,5 s)", c.estado == ComboioVeiculo.Estado.LIGADO,
		"estado=%d" % c.estado)

	# 3. andar para a frente
	var p0 := c.global_position
	var frente := c.global_transform.basis.z
	c.dirigir(1.0, 0.0, 0.0)
	await _quadros(180)
	var d := c.global_position - p0
	c.dirigir(0.0, 0.0, 0.0)
	await _quadros(30)
	_check("anda para a frente com o acelerador (mais de 5 m em 3 s)", d.dot(frente) > 5.0,
		"avanço=%.2f m, lateral=%.2f m" % [d.dot(frente), d.dot(c.global_transform.basis.x)])
	_check("não sai da pista em linha reta (desvio lateral < 1 m)", absf(d.dot(c.global_transform.basis.x)) < 1.0)

	# 4. volante: positivo = para o lado de +X (esquerda do motorista, pois a frente é +Z)
	var yaw0 := c.rotation.y
	c.dirigir(0.5, 1.0, 0.0)
	await _quadros(120)
	c.dirigir(0.0, 0.0, 0.0)
	await _quadros(30)
	var dyaw := wrapf(c.rotation.y - yaw0, -PI, PI)
	_check("volante +1 gira para +X (esquerda do motorista)", dyaw > 0.05, "dyaw=%.3f rad" % dyaw)

	# 5. freio: reduz a velocidade de forma clara
	var v0 := c.velocidade()
	c.dirigir(0.0, 0.0, 1.0)
	await _quadros(120)
	var v1 := c.velocidade()
	_check("freio reduz a velocidade em 2 s", v1 < v0 - 2.0 or v1 < 0.5, "%.2f -> %.2f m/s" % [v0, v1])

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES DO CARRO PASSARAM")
	quit(1 if _failed > 0 else 0)
