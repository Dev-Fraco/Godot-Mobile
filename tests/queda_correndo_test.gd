extends SceneTree
## Teste (headless): cair correndo e pousar sem deslizar. O boneco corre em campo aberto, cai de 3 m (sem pulo) e a
## câmera gira 90° no ar. Depois do pouso mede: (1) o ângulo entre a direção da velocidade e a frente do corpo; (2) a
## velocidade horizontal do pé apoiado (o pé plantado não pode andar junto com o corpo). Pé apoiado = perto do chão
## (a ponta do pé, osso "ball", a menos de 3 cm do chão) e sem subir nem descer. Referência: a mesma medição numa corrida firme.
## Rodar: godot --headless --path . -s res://tests/queda_correndo_test.gd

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


## Mediana da velocidade horizontal (m/s) do pé apoiado, em n quadros, enquanto o jogador está no chão.
func _pe_apoiado(jog: Player, skel: Skeleton3D, pe_l: int, pe_r: int, n: int) -> float:
	var velocidades: Array = []
	var ant_l := Vector3.ZERO
	var ant_r := Vector3.ZERO
	var tem_ant := false
	var dt := 1.0 / 60.0
	for i in n:
		await physics_frame
		await process_frame
		var pl := skel.global_transform * skel.get_bone_global_pose(pe_l).origin
		var pr := skel.global_transform * skel.get_bone_global_pose(pe_r).origin
		if tem_ant and jog.is_on_floor():
			for k in 2:
				var p: Vector3 = pl if k == 0 else pr
				var a: Vector3 = ant_l if k == 0 else ant_r
				if p.y < 0.03 and absf(p.y - a.y) / dt < 0.3:
					velocidades.append(Vector2(p.x - a.x, p.z - a.z).length() / dt)
		ant_l = pl
		ant_r = pr
		tem_ant = true
	velocidades.sort()
	return velocidades[velocidades.size() / 2] if not velocidades.is_empty() else -1.0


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
	var skel := anim._find(anim.model, "Skeleton3D") as Skeleton3D
	var pe_l := skel.find_bone("ball_l")
	var pe_r := skel.find_bone("ball_r")

	# corre em campo aberto até a velocidade de corrida
	jog.global_position = Vector3(-20.0, 0.0, 20.0)
	jog.velocity = Vector3.ZERO
	jog.cam_rig.yaw = 0.0
	jog.cam_rig.pitch = 0.0
	jog.sprint_toggle = true
	jog.sprint_held = true
	await _quadros(80)
	var referencia := await _pe_apoiado(jog, skel, pe_l, pe_r, 60)
	print("referência (corrida firme, sem queda): pé apoiado mediana %.2f m/s" % referencia)

	# cai de 3 m, correndo; a câmera gira 90° no meio da queda
	jog.global_position.y = 3.0
	var girou := false
	var quadros_no_ar := 0
	for i in 240:
		await physics_frame
		await process_frame
		quadros_no_ar += 1
		if not girou and i == 10:
			jog.cam_rig.yaw += PI * 0.5
			girou = true
		if jog.is_on_floor() and i > 10:
			break
	_check("caiu e pousou", jog.is_on_floor(), "quadros no ar %d" % quadros_no_ar)

	# depois do pouso: o corpo acompanha a direção da velocidade e o pé apoiado não anda com o corpo
	var pior_angulo := 0.0
	for i in 45:
		await physics_frame
		await process_frame
		var v := Vector2(jog.velocity.x, jog.velocity.z)
		if v.length() > 2.0 and jog.is_on_floor():
			var direcao_v := atan2(-v.x, -v.y)
			pior_angulo = maxf(pior_angulo, absf(wrapf(direcao_v - jog.rotation.y, -PI, PI)))
	var mediana := await _pe_apoiado(jog, skel, pe_l, pe_r, 45)
	_check("pouso correndo: o corpo acompanha a direção da velocidade (até 15°)", pior_angulo < deg_to_rad(15.0),
		"pior %.1f°" % rad_to_deg(pior_angulo))
	_check("pouso correndo: o pé apoiado não desliza mais que na corrida firme (até +0,3 m/s)", mediana >= 0.0 and mediana <= referencia + 0.3,
		"mediana %.2f m/s (referência %.2f), velocidade %.2f" % [mediana, referencia, Vector2(jog.velocity.x, jog.velocity.z).length()])

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
