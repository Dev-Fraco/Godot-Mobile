extends SceneTree
## Teste (headless): a mira 2x usa a foto (assets/hud/mira_2x.png), dá zoom de 2x e cobre a tela fora da lente.
## Rodar: godot --headless --path . -s res://tests/mira2x_test.gd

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

	# 1) zoom: a razão das tangentes em relação ao campo sem mira (70°) dá 2x
	var fov_2x := Player.SIGHT_FOV[Player.SIGHT_2X] as float
	var zoom := tan(deg_to_rad(70.0) * 0.5) / tan(deg_to_rad(fov_2x) * 0.5)
	_check("zoom da mira 2x é 2,0", absf(zoom - 2.0) < 0.01, "zoom=%.3f" % zoom)

	# 2) a foto: carrega, tem o tamanho certo, é opaca fora da lente e transparente no vidro
	var tex := load("res://assets/hud/mira_2x.png") as Texture2D
	_check("foto da mira 2x carrega", tex != null)
	if tex != null:
		_check("foto tem 1536 x 1024", tex.get_size() == Vector2(1536, 1024), str(tex.get_size()))
		var img := tex.get_image()
		var fora_a := img.get_pixel(10, 500).a
		var vidro_a := img.get_pixel(700, 300).a
		var ponto_a := img.get_pixel(768, 456).a
		_check("fora da lente é opaco (canto)", fora_a > 0.99, "a=%.2f" % fora_a)
		_check("vidro da lente é transparente", vidro_a < 0.02, "a=%.2f" % vidro_a)
		_check("ponto vermelho é opaco", ponto_a > 0.9, "a=%.2f" % ponto_a)
		# borda da lente a 30°: 300 px do centro é vidro, 330 px é o anel
		var cx := 768.0
		var cy := 456.4
		var dentro := img.get_pixel(int(round(cx + 300.0 * cos(deg_to_rad(30.0)))), int(round(cy + 300.0 * sin(deg_to_rad(30.0)))))
		var fora := img.get_pixel(int(round(cx + 330.0 * cos(deg_to_rad(30.0)))), int(round(cy + 330.0 * sin(deg_to_rad(30.0)))))
		_check("borda da lente: 300 px é vidro, 330 px é anel", dentro.a < 0.02 and fora.a > 0.99,
			"dentro=%.2f fora=%.2f" % [dentro.a, fora.a])

	# 3) layout: a base da mira encaixa na borda de baixo, o centro da lente cai no centro da tela, e a lente cabe na foto
	for tela in [Vector2(2340, 1080), Vector2(1152, 648), Vector2(1920, 1080)]:
		var nome := "%dx%d" % [int(tela.x), int(tela.y)]
		var r := Hud.mira_2x_layout(tela)
		var s := r.size.x / 1536.0
		var centro := r.position + Vector2(768.0, 456.4) * s
		var raio := Hud.mira_2x_raio_tela(tela)
		_check("layout %s: base da mira na borda de baixo" % nome, absf(r.end.y - tela.y) < 0.01, "fim=%.2f" % r.end.y)
		_check("layout %s: centro da lente no centro da tela" % nome, centro.distance_to(tela * 0.5) < 0.01, str(centro))
		_check("layout %s: lente inteira dentro da foto" % nome,
			centro.x - raio > r.position.x and centro.x + raio < r.end.x and centro.y - raio > r.position.y and centro.y + raio < r.end.y)

	# 4) no jogo: a foto só aparece mirando na ampliação 2x
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var jogador: Player = null
	var hud: Hud = null
	for c in main.find_children("*", "", true, false):
		if c is Player:
			jogador = c
		if c is Hud:
			hud = c
	_check("cena com jogador e HUD", jogador != null and hud != null)
	if jogador == null or hud == null:
		quit(1)
		return
	_check("sem mirar: sem foto", not hud.mira_2x_ativa())
	jogador.aim_on = true
	jogador._aim_t = 0.0
	jogador.sight_index = Player.SIGHT_2X
	jogador.cam_rig.fov_target = Player.SIGHT_FOV[Player.SIGHT_2X]
	await _quadros(12)
	_check("mirando na 2x: a foto aparece", hud.mira_2x_ativa(), "primeira_pessoa=%s" % str(jogador.cam_rig.first_person))
	jogador.sight_index = 3    # 4x
	await _quadros(3)
	_check("mirando na 4x: sem foto (continua a mira desenhada)", not hud.mira_2x_ativa())
	jogador.sight_index = Player.SIGHT_2X
	jogador.aim_on = false
	await _quadros(3)
	_check("sem mirar: sem foto", not hud.mira_2x_ativa())

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
