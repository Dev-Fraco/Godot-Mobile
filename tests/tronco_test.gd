extends SceneTree
## Teste (headless): inclinação vertical do tronco (TorsoPitch).
## Clamp (-60 a +75), pernas sem mudança, sentido do giro (olhar para cima = tronco para trás), suavização,
## arma acompanhando o tronco, sem acúmulo entre quadros e desligamento (deitado).
## Rodar: godot --headless --path . -s res://tests/tronco_test.gd

var _failed := 0


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _quadros(n: int) -> void:
	for i in n:
		await process_frame


## Posição de um osso no sistema do esqueleto (com a pose atual).
func _pos(sk: Skeleton3D, idx: int) -> Vector3:
	sk.force_update_all_bone_transforms()     # a pose global pode estar desatualizada até o próximo quadro
	return sk.get_bone_global_pose(idx).origin


func _run() -> void:
	await process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var jog: Player = null
	for c in main.get_children():
		if c is Player:
			jog = c
		if c is CanvasLayer:
			c.visible = false
	jog.set_physics_process(false)     # o jogador não sobrescreve a elevação durante o teste
	jog.global_position = Vector3(0.0, 0.0, 4.0)
	var anim: AnimCharacter = jog._anim
	var sk := anim._find(anim.model, "Skeleton3D") as Skeleton3D
	var torso: TorsoPitch = anim._torso
	var pelvis := sk.find_bone("pelvis")
	var cabeca := sk.find_bone("Head")
	var pe_l := sk.find_bone("foot_l")
	var pe_r := sk.find_bone("foot_r")
	await _quadros(20)

	# 1) limites: clamp de -60 (olhar para o chão) a +75 (olhar para o céu)
	anim.definir_elevacao(200.0)
	var lim_cima := torso.alvo_graus()
	anim.definir_elevacao(-200.0)
	var lim_baixo := torso.alvo_graus()
	_check("limite para cima é +75°", is_equal_approx(lim_cima, 75.0), "%.2f" % lim_cima)
	_check("limite para baixo é -60°", is_equal_approx(lim_baixo, -60.0), "%.2f" % lim_baixo)

	# 2) pernas: com a animação parada, pelve→pé não muda quando o tronco inclina
	anim.tree.active = false
	anim.definir_elevacao(0.0)
	await _quadros(90)
	var pe0 := _pos(sk, pe_l) - _pos(sk, pelvis)
	anim.definir_elevacao(60.0)
	await _quadros(90)
	var pe1 := _pos(sk, pe_l) - _pos(sk, pelvis)
	_check("pernas não mudam com o tronco inclinado", pe0.distance_to(pe1) < 0.002, "diferença=%.4f m" % pe0.distance_to(pe1))
	anim.definir_elevacao(0.0)
	await _quadros(90)
	anim.tree.active = true
	await _quadros(5)

	# 3) sentido: olhar para cima (+) joga a cabeça para trás em relação à pelve (-Z do esqueleto = para trás)
	anim.definir_elevacao(0.0)
	await _quadros(120)
	var dz_base := _pos(sk, cabeca).z - _pos(sk, pelvis).z
	anim.definir_elevacao(40.0)
	await _quadros(120)
	var dz_cima := _pos(sk, cabeca).z - _pos(sk, pelvis).z
	anim.definir_elevacao(-40.0)
	await _quadros(120)
	var dz_baixo := _pos(sk, cabeca).z - _pos(sk, pelvis).z
	_check("olhar para cima: cabeça vai para trás", dz_cima < dz_base - 0.03, "base=%.3f cima=%.3f" % [dz_base, dz_cima])
	_check("olhar para baixo: cabeça vai para a frente", dz_baixo > dz_base + 0.03, "baixo=%.3f base=%.3f" % [dz_baixo, dz_base])

	# 4) suavização: um quadro depois do comando ainda não chegou; depois de um tempo, chega
	anim.definir_elevacao(0.0)
	await _quadros(120)
	anim.definir_elevacao(60.0)
	await process_frame
	var um_quadro := torso.elevacao_atual()
	_check("transição suave (não salta no primeiro quadro)", um_quadro > 0.0 and um_quadro < deg_to_rad(60.0) * 0.5, "%.1f°" % rad_to_deg(um_quadro))
	await _quadros(120)
	_check("tronco chega ao alvo", absf(torso.elevacao_atual() - deg_to_rad(60.0)) < deg_to_rad(1.0), "%.2f°" % rad_to_deg(torso.elevacao_atual()))

	# 5) sem acúmulo: volta a zero e a coluna volta à pose da animação
	anim.definir_elevacao(0.0)
	await _quadros(150)
	var dz_volta := _pos(sk, cabeca).z - _pos(sk, pelvis).z
	_check("sem acumular: volta à pose original", absf(dz_volta - dz_base) < 0.01, "base=%.4f volta=%.4f" % [dz_base, dz_volta])

	# 6) arma acompanha o tronco: aponta para cima quando o tronco vai para cima, e para baixo no contrário
	anim.definir_elevacao(40.0)
	await _quadros(150)
	var arma_cima := anim._gun_holder != null
	var y_cima := 0.0
	if arma_cima:
		y_cima = anim._gun_holder.global_basis.z.y
	anim.definir_elevacao(-40.0)
	await _quadros(150)
	var y_baixo := anim._gun_holder.global_basis.z.y if arma_cima else 0.0
	_check("arma aponta para cima com o tronco inclinado para cima", arma_cima and y_cima > 0.5, "y=%.2f" % y_cima)
	_check("arma aponta para baixo com o tronco inclinado para baixo", arma_cima and y_baixo < -0.3, "y=%.2f" % y_baixo)

	# 7) deitado: a inclinação é desligada e o tronco volta
	anim.definir_elevacao(40.0)
	await _quadros(120)
	anim.definir_inclinacao_ativa(false)
	await _quadros(150)
	_check("desligado (deitado): tronco volta ao normal", absf(torso.elevacao_atual()) < deg_to_rad(1.0), "%.2f°" % rad_to_deg(torso.elevacao_atual()))

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
