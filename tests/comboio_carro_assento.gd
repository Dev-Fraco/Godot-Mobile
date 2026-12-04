extends SceneTree
## Diagnóstico: o carro assenta no chão plano? Imprime altura, velocidade vertical e contatos a cada segundo.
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
	for s in 10:
		await _quadros(60)
		var cont := []
		for r in c.rodas:
			cont.append("%d" % int(r.contato))
		print("t=%2ds y=%.3f vy=%+.3f rot_x=%+.3f rot_z=%+.3f contatos=%s" % [s + 1, c.global_position.y, c.linear_velocity.y, c.rotation.x, c.rotation.z, ",".join(cont)])
	quit(0)

func _initialize() -> void:
	_run()
