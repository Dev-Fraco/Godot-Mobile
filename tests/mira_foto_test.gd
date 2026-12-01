extends SceneTree
## Teste (headless): as miras 2x e 4x usam a foto (assets/hud/mira_2x.png e mira_4x.png), dão zoom exato
## e cobrem a tela fora da lente; a tela do celular gira nos dois sentidos de paisagem.
## Rodar: godot --headless --path . -s res://tests/mira_foto_test.gd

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


## Canal alfa da foto num ponto, medido a partir do centro da lente com ângulo e raio (pixels).
func _alfa_na_lente(img: Image, centro: Vector2, graus: float, raio: float) -> float:
	var x := int(round(centro.x + raio * cos(deg_to_rad(graus))))
	var y := int(round(centro.y + raio * sin(deg_to_rad(graus))))
	return img.get_pixel(x, y).a


func _run() -> void:
	await process_frame

	# 1) zoom: a razão das tangentes em relação ao campo sem mira (70°) dá exatamente 2x e 4x
	for par in [[Player.SIGHT_2X, 2.0, "2x"], [Player.SIGHT_4X, 4.0, "4x"]]:
		var fov := Player.SIGHT_FOV[par[0]] as float
		var zoom := tan(deg_to_rad(70.0) * 0.5) / tan(deg_to_rad(fov) * 0.5)
		_check("zoom da mira %s é %.1f" % [par[2], par[1]], absf(zoom - par[1]) < 0.01, "zoom=%.3f" % zoom)

	# 2) as fotos: existem, têm o tamanho certo, são opacas fora da lente e transparentes no vidro
	for ampliacao in Hud.MIRAS:
		var m: Dictionary = Hud.MIRAS[ampliacao]
		var nome := "%dx" % (2 if ampliacao == Player.SIGHT_2X else 4)
		var tex := load(m["png"]) as Texture2D
		_check("foto da mira %s carrega" % nome, tex != null, str(m["png"]))
		if tex == null:
			continue
		_check("foto da mira %s tem o tamanho da tabela" % nome, tex.get_size() == m["tam"], str(tex.get_size()))
		var img := tex.get_image()
		var c: Vector2 = m["centro"]
		var r: float = m["raio"]
		_check("foto %s: canto é opaco" % nome, img.get_pixel(10, 10).a > 0.99, "a=%.2f" % img.get_pixel(10, 10).a)
		var dentro := _alfa_na_lente(img, c, 30.0, r - 25.0)
		var fora := _alfa_na_lente(img, c, 30.0, r + 25.0)
		_check("foto %s: vidro transparente, anel opaco" % nome, dentro < 0.05 and fora > 0.95,
			"dentro=%.2f fora=%.2f" % [dentro, fora])

	# 3) layout: a base da mira encaixa na borda de baixo, o centro da lente cai no centro da tela, e a lente cabe na foto
	for ampliacao in Hud.MIRAS:
		var m: Dictionary = Hud.MIRAS[ampliacao]
		var nome := "%dx" % (2 if ampliacao == Player.SIGHT_2X else 4)
		for tela in [Vector2(2340, 1080), Vector2(1152, 648), Vector2(1920, 1080)]:
			var rect := Hud.mira_layout(tela, m["tam"], m["centro"])
			var s := rect.size.x / (m["tam"] as Vector2).x
			var centro := rect.position + (m["centro"] as Vector2) * s
			var raio := Hud.mira_raio_tela(tela, m["tam"], m["centro"], m["raio"])
			var rotulo := "%s %dx%d" % [nome, int(tela.x), int(tela.y)]
			_check("layout %s: base da mira na borda de baixo" % rotulo, absf(rect.end.y - tela.y) < 0.01, "fim=%.2f" % rect.end.y)
			_check("layout %s: centro da lente no centro da tela" % rotulo, centro.distance_to(tela * 0.5) < 0.01, str(centro))
			_check("layout %s: lente inteira dentro da foto" % rotulo,
				centro.x - raio > rect.position.x and centro.x + raio < rect.end.x
				and centro.y - raio > rect.position.y and centro.y + raio < rect.end.y)

	# 4) no jogo: a foto aparece só mirando na 2x ou na 4x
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
	_check("sem mirar: sem foto", hud.mira_com_foto() < 0)
	jogador.aim_on = true
	jogador._aim_t = 0.0
	jogador.sight_index = Player.SIGHT_2X
	jogador.cam_rig.fov_target = Player.SIGHT_FOV[Player.SIGHT_2X]
	await _quadros(12)
	_check("mirando na 2x: foto da 2x", hud.mira_com_foto() == Player.SIGHT_2X, "primeira_pessoa=%s" % str(jogador.cam_rig.first_person))
	jogador.sight_index = Player.SIGHT_4X
	jogador.cam_rig.fov_target = Player.SIGHT_FOV[Player.SIGHT_4X]
	await _quadros(12)
	_check("mirando na 4x: foto da 4x", hud.mira_com_foto() == Player.SIGHT_4X)
	jogador.sight_index = 4    # 8x: ainda sem foto
	await _quadros(3)
	_check("mirando na 8x: sem foto (continua a mira desenhada)", hud.mira_com_foto() < 0)
	jogador.sight_index = Player.SIGHT_4X
	jogador.aim_on = false
	await _quadros(3)
	_check("sem mirar: sem foto", hud.mira_com_foto() < 0)

	# 5) tela do celular: gira nos dois sentidos de paisagem (sensor de paisagem) no projeto e no Android
	var orientacao = ProjectSettings.get_setting("display/window/handheld/orientation")
	_check("projeto: paisagem nos dois sentidos", orientacao == DisplayServer.SCREEN_SENSOR_LANDSCAPE,
		"valor=%s sensor=%d" % [str(orientacao), DisplayServer.SCREEN_SENSOR_LANDSCAPE])
	var presets := FileAccess.get_file_as_string("res://export_presets.cfg")
	_check("Android: paisagem nos dois sentidos", presets.contains("screen/orientation=%d" % DisplayServer.SCREEN_SENSOR_LANDSCAPE))

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
