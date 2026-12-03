extends SceneTree
## Teste (headless): deitado, o boneco fica no chão parado e também quando atira (TIRO segurado), e o cano da arma segue a
## mira da câmera (para cima e para baixo). Antes, a pose de mira de pé levava as mãos para baixo do chão e o modelo
## inteiro subia (flutuava), e a arma não acompanhava a mira. Rodar: godot --headless --path . -s res://tests/deitado_tiro_test.gd

const TOLERANCIA := 0.06    # m: quanto o osso mais baixo pode ficar acima do chão
const ANG_MAX := 10.0       # graus: diferença máxima entre o cano e a mira (o próprio cano fica ~5 graus fora do eixo)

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


## Osso mais baixo do esqueleto no mundo (m), sem o osso raiz.
func _mais_baixo(jog: Player) -> float:
	var anim: AnimCharacter = jog._anim
	var skel := anim._find(anim.model, "Skeleton3D") as Skeleton3D
	var menor := 1e9
	for i in skel.get_bone_count():
		if skel.get_bone_name(i) == "root":
			continue
		menor = minf(menor, (skel.global_transform * skel.get_bone_global_pose(i).origin).y)
	return menor


## Mede por n quadros: o osso mais baixo (pior caso) e o ângulo médio entre o cano e a mira nos últimos 30 quadros.
func _medir(jog: Player, n: int) -> Dictionary:
	var pior_alto := -1e9
	var pior_baixo := 1e9
	var soma_ang := 0.0
	var conta := 0
	var cam := jog.cam_rig.camera
	for i in n:
		await physics_frame
		await process_frame
		pior_alto = maxf(pior_alto, _mais_baixo(jog))
		pior_baixo = minf(pior_baixo, _mais_baixo(jog))
		if i >= n - 30:
			var anim: AnimCharacter = jog._anim
			var cano := (anim.muzzle_position() - anim._gun_holder.global_position).normalized()
			var mira := -cam.global_transform.basis.z
			soma_ang += rad_to_deg(cano.angle_to(mira))
			conta += 1
	return {"alto": pior_alto, "baixo": pior_baixo, "ang": soma_ang / maxf(conta, 1), "postura": jog.posture_state}


func _run() -> void:
	await process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _quadros(5)
	var jog: Player = null
	for c in main.find_children("*", "", true, false):
		if c is Player:
			jog = c
	if jog == null:
		print("FALHA sem jogador")
		quit(1)
		return
	await _quadros(30)
	jog.global_position = Vector3(-20.0, 0.0, 20.0)
	jog.velocity = Vector3.ZERO
	jog.cam_rig.yaw = 0.0
	jog.cam_rig.pitch = 0.0
	jog.set_posture(2)
	await _quadros(120)

	var parado := await _medir(jog, 60)
	print("parado deitado: %s" % str(parado))
	_check("deitado parado: o boneco encosta no chão", parado["baixo"] > -TOLERANCIA and parado["alto"] < TOLERANCIA + 0.1,
		"osso mais baixo %+.3f" % parado["baixo"])

	# atira deitado (botão TIRO segurado), mira reta
	jog.fire_held = true
	jog.tiro_held = true
	var atirando := await _medir(jog, 90)
	print("atirando deitado (mira 0): %s" % str(atirando))
	_check("deitado atirando: o boneco continua no chão", atirando["baixo"] > -TOLERANCIA and atirando["alto"] < TOLERANCIA + 0.1,
		"osso mais baixo %+.3f a %+.3f" % [atirando["baixo"], atirando["alto"]])
	_check("deitado atirando: continua deitado", atirando["postura"] == 2, "postura %d" % atirando["postura"])
	_check("deitado atirando: o cano segue a mira (mira 0)", atirando["ang"] < ANG_MAX, "%.1f graus" % atirando["ang"])

	# mira para cima e para baixo, deitado: o cano acompanha e o boneco continua no chão
	for pitch_graus in [-30.0, 30.0]:
		jog.cam_rig.pitch = deg_to_rad(pitch_graus)
		var m := await _medir(jog, 60)
		print("atirando deitado (pitch %+.0f): %s" % [pitch_graus, str(m)])
		_check("deitado atirando, mira %+.0f: o cano segue a mira" % pitch_graus, m["ang"] < ANG_MAX,
			"%.1f graus" % m["ang"])
		_check("deitado atirando, mira %+.0f: o boneco continua no chão" % pitch_graus,
			m["baixo"] > -TOLERANCIA and m["alto"] < TOLERANCIA + 0.1, "osso mais baixo %+.3f" % m["baixo"])
	jog.cam_rig.pitch = 0.0
	jog.fire_held = false
	jog.tiro_held = false

	# referência: de pé, a arma segue a mira com a mesma folga (o cano fica ~5 graus fora do eixo da câmera)
	jog.set_posture(0)
	await _quadros(120)
	jog.fire_held = true
	jog.tiro_held = true
	jog.cam_rig.pitch = deg_to_rad(-30.0)
	var de_pe := await _medir(jog, 90)
	print("de pé atirando (pitch -30): %s" % str(de_pe))
	jog.fire_held = false
	jog.tiro_held = false
	jog.cam_rig.pitch = 0.0

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
