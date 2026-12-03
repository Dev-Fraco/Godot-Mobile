extends SceneTree
## Teste (headless): nenhum osso do boneco entra no chão, em nenhuma pose. Mede, quadro a quadro, o ponto mais baixo do
## esqueleto (sem o osso raiz) em relação ao chão (y = 0): parado, correndo, deitado (na hora de deitar, parado e
## rastejando), e no pulo (impulso, ar e pouso). A malha tem espessura além dos ossos, por isso a tolerância é de 4,5 cm.
## Rodar: godot --headless --path . -s res://tests/chao_pose_test.gd

const TOLERANCIA := -0.045   # m abaixo do chão que ainda passa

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


## Ponto mais baixo do esqueleto no mundo (m), sem o osso raiz (que fica sempre na origem).
func _mais_baixo(jog: Player) -> float:
	var anim: AnimCharacter = jog._anim
	var skel := anim._find(anim.model, "Skeleton3D") as Skeleton3D
	var menor := 1e9
	for i in skel.get_bone_count():
		if skel.get_bone_name(i) == "root":
			continue
		menor = minf(menor, (skel.global_transform * skel.get_bone_global_pose(i).origin).y)
	return menor


## Roda n quadros e devolve o pior (mais baixo) ponto do corpo entre eles.
func _pior(jog: Player, n: int) -> float:
	var pior := 1e9
	for i in n:
		await physics_frame
		await process_frame
		pior = minf(pior, _mais_baixo(jog))
	return pior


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
	jog.global_position = Vector3(-20.0, 0.0, 20.0)
	jog.velocity = Vector3.ZERO
	jog.cam_rig.yaw = 0.0
	jog.cam_rig.pitch = 0.0
	await _quadros(40)

	# ---------- parado ----------
	var pior := await _pior(jog, 60)
	_check("parado: nenhum osso abaixo do chão", pior >= TOLERANCIA, "pior %+.3f m" % pior)

	# ---------- correndo (corrida automática, 7 m/s) ----------
	jog.sprint_toggle = true
	jog.sprint_held = true
	await _quadros(60)
	pior = await _pior(jog, 90)
	_check("correndo: nenhum osso abaixo do chão", pior >= TOLERANCIA, "pior %+.3f m; velocidade %.2f m/s" % [pior, Vector2(jog.velocity.x, jog.velocity.z).length()])
	jog.sprint_held = false
	jog.sprint_toggle = false
	await _quadros(90)

	# ---------- deitando: da hora de deitar em diante (inclui a transição) ----------
	jog.set_posture(2)
	pior = await _pior(jog, 90)
	_check("deitando (transição e pose): nenhum osso abaixo do chão", pior >= TOLERANCIA, "pior %+.3f m" % pior)
	var parado_deitado := _mais_baixo(jog)
	_check("deitado parado: o corpo encosta no chão (até 8 cm acima)", parado_deitado <= 0.08 and parado_deitado >= TOLERANCIA,
		"ponto mais baixo %+.3f m" % parado_deitado)

	# ---------- rastejando ----------
	jog.move_vec = Vector2(0.0, 1.0)
	await _quadros(30)
	pior = await _pior(jog, 90)
	_check("rastejando: nenhum osso abaixo do chão", pior >= TOLERANCIA, "pior %+.3f m" % pior)
	jog.move_vec = Vector2.ZERO
	await _quadros(60)

	# ---------- levantando ----------
	jog.set_posture(0)
	await _quadros(60)

	# ---------- pulo parado: impulso, ar e pouso ----------
	jog.on_button("jump", true)
	pior = await _pior(jog, 150)
	_check("pulo: nenhum osso abaixo do chão (impulso, ar e pouso)", pior >= TOLERANCIA, "pior %+.3f m" % pior)
	jog.on_button("jump", false)

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
