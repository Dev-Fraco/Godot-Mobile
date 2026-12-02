extends SceneTree
## Teste (headless): espingardas (Assault e Pump) não têm mira: o botão MIRAR não aparece nem liga, e nenhuma mira
## entra na arma. Acertam até 11 m; a 15 m nenhum projétil acerta; a 9 m acertam menos que a 4 m.
## Dispersão: 4° (Assault) e 5° (Pump). A arma de rifle continua com MIRAR.
## Rodar: godot --headless --path . -s res://tests/espingarda_alcance_test.gd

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


## Aponta o eixo da câmera para o alvo, em poucas iterações.
func _mira(jog: Player, alvo: Vector3) -> void:
	for k in 8:
		jog.cam_rig._process(0.016)
		var cam := jog.cam_rig.camera
		var dir := (alvo - cam.global_position).normalized()
		var fwd := -cam.global_transform.basis.z
		jog.cam_rig.yaw += angle_difference(atan2(-fwd.x, -fwd.z), atan2(-dir.x, -dir.z))
		jog.cam_rig.pitch = -asin(dir.y)
		await process_frame


## Quantos projéteis acertaram o bot em n tiros.
func _acertos(jog: Player, bot: Dummy, n: int) -> int:
	var total := 0
	for k in n:
		jog.fire_cd = 0.0
		jog.reloading = false
		jog.mag = 99
		jog._gatilho_t = 10.0
		var antes: int = bot.hits_taken
		jog._try_fire()
		total += bot.hits_taken - antes
	return total


func _run() -> void:
	await process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var jog: Player = null
	var bot: Dummy = null
	var hud: Hud = null
	for c in main.find_children("*", "", true, false):
		if c is Player:
			jog = c
		if c is Dummy:
			bot = c
		if c is Hud:
			hud = c
	if jog == null or bot == null or hud == null:
		print("FALHA cena sem jogador, bot ou HUD")
		quit(1)
		return
	await _quadros(20)

	var assault := load("res://resources/armas/espingarda_automatica.tres") as WeaponConfig
	var pump := load("res://resources/armas/espingarda_bomba.tres") as WeaponConfig
	var rifle := load("res://resources/armas/rifle_assalto.tres") as WeaponConfig

	# 1) dispersão e alcance vêm dos arquivos da arma
	_check("Assault: dispersão de 4°", absf(assault.dispersao_graus - 4.0) < 0.001, str(assault.dispersao_graus))
	_check("Pump: dispersão de 5°", absf(pump.dispersao_graus - 5.0) < 0.001, str(pump.dispersao_graus))
	_check("espingardas: alcance efetivo de 11 m", absf(assault.alcance_efetivo - 11.0) < 0.001 and absf(pump.alcance_efetivo - 11.0) < 0.001)
	_check("chance: 1 até 6 m, metade a 8,5 m, zero a 11 m",
		absf(assault.chance_de_acerto(6.0) - 1.0) < 0.001 and absf(assault.chance_de_acerto(8.5) - 0.5) < 0.001
		and absf(assault.chance_de_acerto(11.0)) < 0.001 and absf(assault.chance_de_acerto(12.0)) < 0.001)
	_check("rifle: sem alcance efetivo (chance sempre 1)", rifle.alcance_efetivo <= 0.0 and rifle.chance_de_acerto(40.0) == 1.0)

	# 2) sem mira: não tem o botão, não liga a mira e não aceita mira montada
	jog.equipar(assault)
	_check("Assault: não pode mirar", not jog.arma_pode_mirar())
	_check("Assault: botão MIRAR não aparece", not hud._button_visible("aim"))
	jog.on_button("aim", true)
	jog.on_button("aim", false)
	_check("Assault: MIRAR não liga a mira", not jog.aim_on)
	var mira8 := ScopeConfig.catalogo()[2] as ScopeConfig
	_check("Assault: equipar_mira recusa a mira 8x", not jog.equipar_mira(mira8) and jog.weapon.mira_atual == 0)
	jog.equipar(pump)
	_check("Pump: não pode mirar, botão some", not jog.arma_pode_mirar() and not hud._button_visible("aim"))

	# 3) mirando com rifle e trocando para espingarda: a mira sai da mão
	jog.equipar(rifle)
	_check("rifle: MIRAR aparece", hud._button_visible("aim") and jog.arma_pode_mirar())
	jog.on_button("aim", true)
	_check("rifle: MIRAR liga a mira", jog.aim_on)
	jog.equipar(pump)
	_check("trocar para espingarda desliga a mira", not jog.aim_on)

	# 4) alcance: de perto acertam; a 9 m acertam menos; a 15 m nenhum acerta
	jog.equipar(assault)
	var base := bot.global_position
	var acertos := {}
	for d in [4.0, 9.0, 15.0]:
		jog.global_position = Vector3(base.x, 0.0, base.z + d)
		await _mira(jog, base + Vector3(0, 1.2, 0))
		await _quadros(4)
		acertos[d] = _acertos(jog, bot, 20)
	_check("Assault a 4 m: acerta", acertos[4.0] > 0, "total=%d em 20 tiros" % acertos[4.0])
	_check("Assault a 9 m: acerta menos que a 4 m", acertos[9.0] < acertos[4.0],
		"4 m=%d, 9 m=%d" % [acertos[4.0], acertos[9.0]])
	_check("Assault a 15 m: nenhum acerta (passou dos 11 m)", acertos[15.0] == 0, "total=%d" % acertos[15.0])

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
