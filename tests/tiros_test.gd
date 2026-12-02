extends SceneTree
## Teste (headless): números das armas (dano, cadência, pente, projéteis), atraso de 0,4 s da Magnum, dispersão das espingardas,
## seis projéteis por tiro, dano sorteado da Pump Shotgun e a Sniper M-82 (um tiro, recarga de 1,0 s, sai da mira).
## Rodar: godot --headless --path . -s res://tests/tiros_test.gd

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
	# nome: corpo, cabeça, membros, cadência, pente, projéteis, atraso, recarga, recarga após tiro
	var esperado := {
		"Magnum": [44.0, 170.0, 44.0, 0.67, 6, 1, 0.4, 2.0, false],
		"Desert Eagle": [60.0, 220.0, 60.0, 0.67, 7, 1, 0.3, 2.0, false],
		"UZI": [15.0, 35.0, 15.0, 0.1, 12, 1, 0.0, 2.0, false],
		"UMP": [27.0, 58.0, 27.0, 0.1, 32, 1, 0.0, 2.0, false],
		"AR-15": [44.0, 128.0, 44.0, 0.15, 30, 1, 0.0, 2.0, false],
		"Scar": [35.0, 107.0, 35.0, 0.15, 32, 1, 0.0, 2.0, false],
		"Assault Shotgun": [16.0, 45.0, 16.0, 0.8, 8, 6, 0.0, 2.0, false],
		"Pump Shotgun": [20.0, 45.0, 20.0, 1.33, 5, 6, 0.0, 2.0, false],
		"G3-Sniper": [80.0, 199.0, 80.0, 8.0, 12, 1, 0.0, 2.0, true],
		"Sniper M-82": [150.0, 900.0, 150.0, 4.0, 12, 1, 0.0, 1.0, true],
	}
	var armas := WeaponConfig.catalogo()
	var achadas := {}
	for a in armas:
		achadas[(a as WeaponConfig).weapon_name] = a
	var erros := []
	for nome in esperado:
		if not achadas.has(nome):
			erros.append(nome + " (ausente)")
			continue
		var w := achadas[nome] as WeaponConfig
		var e: Array = esperado[nome]
		var dados := [w.damage, w.dano_cabeca, w.dano_membros, w.fire_interval, w.magazine, w.projeteis, w.atraso_inicial, w.tempo_recarga, w.recarga_apos_cada_tiro]
		for k in e.size():
			var ok: bool = (absf(float(dados[k]) - float(e[k])) < 0.001) if (e[k] is float or e[k] is int) else dados[k] == e[k]
			if not ok:
				erros.append("%s campo %d: %s != %s" % [nome, k, str(dados[k]), str(e[k])])
	_check("números das 10 armas batem com a tabela pedida", erros.is_empty(), str(erros))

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
	jog.global_position = Vector3(0.0, 0.0, 4.0)
	jog.cam_rig.yaw = 0.0
	await _quadros(4)

	# Magnum: primeiro tiro só depois de 0,4 s apertado (≈ 24 quadros a 60 Hz)
	jog.equipar(achadas["Magnum"])
	await _quadros(30)
	jog.fire_cd = 0.0
	jog.reloading = false
	var antes := jog.shots_fired
	jog.on_button("fire", true)
	var quadros := 0
	while jog.shots_fired == antes and quadros < 80:
		await physics_frame
		quadros += 1
	jog.on_button("fire", false)
	_check("Magnum: primeiro tiro depois de 0,4 s", quadros >= 22 and quadros <= 27, "quadros=%d (≈%.2f s)" % [quadros, quadros / 60.0])

	# dano por região (Magnum): corpo 44, cabeça 170, membros 44
	jog.equipar(achadas["Magnum"])
	_check("Magnum: dano corpo/cabeça/membros", is_equal_approx(jog.dano_da_regiao("torso"), 44.0) and is_equal_approx(jog.dano_da_regiao("head"), 170.0) and is_equal_approx(jog.dano_da_regiao("limb"), 44.0))

	# espalhamento: todo projétil cai dentro do cone (meio-ângulo da Assault Shotgun = 4°), e não é sempre reto
	var frente := Vector3(0.0, 0.0, -1.0)
	var maior := 0.0
	for i in 400:
		var d := Player.direcao_espalhada(frente, Basis(), 4.0)
		maior = maxf(maior, rad_to_deg(acos(clampf(d.dot(frente), -1.0, 1.0))))
	_check("espalhamento dentro de 4° e não reto", maior <= 4.01 and maior > 2.0, "maior=%.2f°" % maior)

	# Assault Shotgun: um tiro gera 6 projéteis (seis rastros)
	jog.equipar(achadas["Assault Shotgun"])
	for m in Tracer._vivos:
		if is_instance_valid(m):
			(m as Node).queue_free()
	Tracer._vivos.clear()
	var rastros_antes := Tracer._vivos.size()
	jog._disparar()
	_check("Assault Shotgun: 6 projéteis por tiro", Tracer._vivos.size() - rastros_antes == 6, "rastros=%d" % (Tracer._vivos.size() - rastros_antes))

	# Pump Shotgun: dano de cabeça sorteado entre 45 e 60 por projétil
	jog.equipar(achadas["Pump Shotgun"])
	var minimo := 1000.0
	var maximo := 0.0
	for i in 300:
		var v := jog.dano_da_regiao("head")
		minimo = minf(minimo, v)
		maximo = maxf(maximo, v)
	_check("Pump Shotgun: cabeça sorteada entre 45 e 60", minimo >= 45.0 and maximo <= 60.0 and maximo - minimo > 5.0, "min=%.1f max=%.1f" % [minimo, maximo])

	# Sniper M-82: um tiro, recarga de 1,0 s, sai da mira enquanto recarrega
	jog.equipar(achadas["Sniper M-82"])
	jog.aim_on = true
	jog.fire_cd = 0.0
	jog.reloading = false
	var tiros := jog.shots_fired
	jog._try_fire()
	_check("M-82: dispara e entra em recarga", jog.shots_fired == tiros + 1 and jog.reloading)
	_check("M-82: sai da mira ao recarregar", not jog.aim_on and is_equal_approx(jog.cam_rig.fov_target, 70.0))
	_check("M-82: recarga de 1,0 s", is_equal_approx(jog.reload_left, 1.0), "reload_left=%.2f" % jog.reload_left)
	await _quadros(70)
	_check("M-82: volta a atirar depois da recarga", not jog.reloading)
	jog.fire_cd = 0.0
	jog._try_fire()
	_check("M-82: sem mira não atira de novo", jog.shots_fired == tiros + 1, "tiros=%d" % (jog.shots_fired - tiros))
	jog.aim_on = true
	jog.fire_cd = 0.0
	jog._try_fire()
	_check("M-82: segundo tiro sai com a mira aberta, depois da recarga", jog.shots_fired == tiros + 2)

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
