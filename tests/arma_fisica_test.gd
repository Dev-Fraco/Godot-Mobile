extends SceneTree
## Teste (headless): a arma na mão tem física (mola em ArmaMola, aplicada em AnimCharacter).
## (1) parada, a arma fica em repouso; (2) um tiro dá coice para cima e a arma volta sozinha; (3) o coice não tira a arma
## da mão (limite); (4) correndo sem mirar, o cano desce; (5) quando o corpo gira, a arma fica para trás do giro;
## (6) a arma continua presa à mão.
## Rodar: godot --headless --path . -s res://tests/arma_fisica_test.gd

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
		await process_frame


func _run() -> void:
	await process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _quadros(3)
	var jog: Player = null
	for c in main.find_children("*", "", true, false):
		if c is Player:
			jog = c
	if jog == null:
		print("FALHA cena sem jogador")
		quit(1)
		return
	await _quadros(40)
	var anim: AnimCharacter = jog._anim
	var mola: ArmaMola = anim._mola

	# ---------- 1) parada ----------
	_check("parada: a arma fica em repouso", mola.angulo.length() < 0.005, str(mola.angulo))

	# ---------- 2) coice de um tiro ----------
	anim.recuar(0.9)
	var ponta := 0.0
	for i in 60:
		await _quadros(1)
		ponta = minf(ponta, mola.angulo.x)
	_check("coice: o cano sobe uns graus (inclinação negativa)", ponta < -0.01 and ponta > -0.06, "pico %.4f rad" % ponta)
	await _quadros(60)
	_check("coice: a arma volta ao repouso sozinha", absf(mola.angulo.x) < 0.005, "%.4f rad" % mola.angulo.x)

	# ---------- 3) limite: muitos coices seguidos não tiram a arma da mão ----------
	for i in 40:
		anim.recuar(30.0)
	await _quadros(1)
	var maior := maxf(absf(mola.angulo.x), maxf(absf(mola.angulo.y), absf(mola.angulo.z)))
	_check("limite: nenhum eixo passa de LIMITE", maior <= ArmaMola.LIMITE + 0.0001, "maior %.4f rad" % maior)
	await _quadros(150)
	_check("depois dos coices fortes, a arma assenta", mola.angulo.length() < 0.01, str(mola.angulo))

	# ---------- 4) correndo sem mirar: o cano desce ----------
	# campo aberto (o mesmo ponto do teste de deslize), câmera olhando para frente
	jog.global_position = Vector3(-20.0, 0.0, 20.0)
	jog.velocity = Vector3.ZERO
	jog.cam_rig.yaw = 0.0
	jog.cam_rig.pitch = 0.0
	await _quadros(30)
	# corrida automática (sem direção: o boneco corre para frente, como no deslize_test): 7 m/s
	jog.sprint_toggle = true
	jog.sprint_held = true
	jog.move_vec = Vector2.ZERO
	await _quadros(90)
	print("diag: velocidade %.2f m/s, corrida %.2f" % [Vector2(jog.velocity.x, jog.velocity.z).length(), anim._corrida])
	_check("correndo: a mola de corrida está no máximo", anim._corrida > 0.9, "%.2f" % anim._corrida)
	_check("correndo: a arma desce (inclinação positiva)", mola.angulo.x > 0.15, "%.4f rad" % mola.angulo.x)
	var fwd := anim.model.global_transform.basis.z.normalized()
	var cano := anim._gun_holder.global_basis.z.normalized()
	_check("correndo: o cano aponta para baixo em relação ao corpo", cano.y - fwd.y < -0.1,
		"cano.y %.3f, corpo.y %.3f" % [cano.y, fwd.y])
	jog.sprint_held = false
	jog.sprint_toggle = false
	jog.move_vec = Vector2.ZERO
	await _quadros(150)
	_check("parado de novo: a arma sobe de volta", absf(mola.angulo.x) < 0.02, "%.4f rad" % mola.angulo.x)

	# ---------- 5) o corpo gira: a arma fica para trás ----------
	var lag_pior := 0.0
	for i in 8:
		jog.rotation.y += 0.04
		await _quadros(1)
		lag_pior = minf(lag_pior, mola.angulo.y)
	_check("girando: a arma fica para trás do giro (guinada negativa)", lag_pior < -0.01, "pior %.4f rad" % lag_pior)
	await _quadros(150)
	_check("parado depois do giro: a arma assenta", absf(mola.angulo.y) < 0.01, "%.4f rad" % mola.angulo.y)
	# o mesmo na vertical: olhar para cima (pitch negativo) deixa o cano para trás, abaixado
	var lag_v := 0.0
	for i in 8:
		jog.cam_rig.pitch -= 0.03
		await _quadros(1)
		lag_v = maxf(lag_v, mola.angulo.x)
	_check("olhando para cima: a arma fica para trás (cano abaixa)", lag_v > 0.003, "maior %.4f rad" % lag_v)
	jog.cam_rig.pitch = 0.0
	await _quadros(150)

	# ---------- 6) presa à mão ----------
	var mao := anim._gun.global_position
	_check("presa à mão: o suporte da arma fica na mão", anim._gun_holder.global_position.distance_to(mao) < 0.01)
	_check("o cano continua perto do corpo", anim.muzzle_position().distance_to(anim._gun_holder.global_position) < 0.6)

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
