extends SceneTree
## Medição (headless) da velocidade máxima do carro com o acelerador todo e do que acontece virado de cabeça para baixo.
## Não é teste de aprovação: imprime os números para calibrar. Rodar: godot --headless --path . -s res://tests/comboio_velocidade_medicao.gd

func _quadros(n: int) -> void:
	for i in n:
		await physics_frame


func _chao() -> void:
	var chao := StaticBody3D.new()
	var f := CollisionShape3D.new()
	var caixa := BoxShape3D.new()
	caixa.size = Vector3(2000.0, 0.2, 2000.0)
	f.shape = caixa
	chao.add_child(f)
	chao.position = Vector3(0.0, -0.1, 0.0)
	root.add_child(chao)


func _run() -> void:
	await process_frame
	_chao()
	var c := ComboioVeiculo.new()
	c.construir()
	c.position = Vector3(0.0, 1.0, 0.0)
	root.add_child(c)
	await _quadros(240)
	c.pecas.assign(ComboioVeiculo.PECAS_OBRIGATORIAS)
	c.ligar()
	await _quadros(120)
	c.dirigir(1.0, 0.0, 0.0)
	var t := 0.0
	for i in 20:
		await _quadros(60)
		t += 1.0
		print("VELOCIDADE t=%2.0f s  %.2f m/s  (%.0f km/h)" % [t, c.velocidade(), c.velocidade() * 3.6])
	c.dirigir(0.0, 0.0, 0.0)

	# virado de cabeça para baixo, parado no ar: acompanha o que a física faz sozinha
	var v := ComboioVeiculo.new()
	v.construir()
	v.position = Vector3(300.0, 3.0, 0.0)
	v.rotation = Vector3(0.0, 0.0, PI)
	root.add_child(v)
	for i in 6:
		await _quadros(60)
		var inclin := rad_to_deg(v.global_transform.basis.y.angle_to(Vector3.UP))
		print("VIRADO t=%d s  inclinação=%.1f°  y=%.2f  contatos=%d" % [i + 1, inclin, v.global_position.y,
			v.rodas.filter(func(r: Dictionary) -> bool: return r.contato).size()])
	quit(0)


func _initialize() -> void:
	_run()
