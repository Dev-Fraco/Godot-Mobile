extends SceneTree
## Medição (headless) do carro com o modelo Kenney: altura de repouso, sentido do movimento, sentido da direção, freio,
## giro das rodas e porta do motorista. Não é um teste de aprovação: imprime os números para calibrar a física.
## Rodar: godot --headless --path . -s res://tests/comboio_carro_medicao.gd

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
	await _quadros(240)
	print("ASSENTOU y=%.3f vy=%.3f" % [c.global_position.y, c.linear_velocity.y])
	for i in c.rodas.size():
		print("  roda %d contato=%s" % [i, str(c.rodas[i].contato)])
	print("porta=%s" % str(c.porta_motorista()))
	c.pecas.assign(ComboioVeiculo.PECAS_OBRIGATORIAS)
	c.ligar()
	await _quadros(120)
	print("estado depois da ignicao = %d (2 = LIGADO)" % c.estado)
	var p0 := c.global_position
	var fw := c.global_transform.basis.z
	var roda_filha := c.rodas[0].no as Node3D
	var giro0 := roda_filha.global_transform.basis.get_euler()
	c.dirigir(1.0, 0.0, 0.0)
	await _quadros(180)
	var giro1 := roda_filha.global_transform.basis.get_euler()
	c.dirigir(0.0, 0.0, 0.0)
	await _quadros(30)
	var d := c.global_position - p0
	print("ANDOU d=(%.2f, %.2f) vel=%.2f  dot(basis.z)=%.2f  dot(-basis.z)=%.2f" % [d.x, d.z, c.velocidade(), d.dot(fw), -d.dot(fw)])
	print("RODA giro_euler antes=%s depois=%s" % [str(giro0), str(giro1)])
	var yaw0 := c.rotation.y
	c.dirigir(0.5, 1.0, 0.0)
	await _quadros(120)
	c.dirigir(0.0, 0.0, 0.0)
	await _quadros(30)
	print("VOLANTE +1 -> dyaw=%.3f rad (positivo = gira para a esquerda do motorista)" % wrapf(c.rotation.y - yaw0, -PI, PI))
	var v0 := c.velocidade()
	c.dirigir(0.0, 0.0, 1.0)
	await _quadros(120)
	print("FREIO: %.2f -> %.2f m/s em 2 s" % [v0, c.velocidade()])
	quit(0)


func _initialize() -> void:
	_run()
