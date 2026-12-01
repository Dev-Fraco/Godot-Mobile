extends SceneTree
## Teste (headless): as miras 2x, 4x e 8x usam a foto (assets/hud/mira_2x/4x/8x.png). O zoom é exato e fica só
## dentro da lente; por fora da lente o jogo aparece sem zoom. A tela do celular gira nos dois sentidos de paisagem.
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


## Canal alfa da foto num ponto a `raio` pixels do centro da lente, no ângulo `graus`.
func _alfa_na_lente(img: Image, centro: Vector2, graus: float, raio: float) -> float:
	var x := int(round(centro.x + raio * cos(deg_to_rad(graus))))
	var y := int(round(centro.y + raio * sin(deg_to_rad(graus))))
	return img.get_pixel(x, y).a


func _nome_da_mira(ampliacao: int) -> String:
	return "%dx" % [2, 4, 8][[Player.SIGHT_2X, Player.SIGHT_4X, Player.SIGHT_8X].find(ampliacao)]


func _run() -> void:
	await process_frame

	# 1) zoom: a razão das tangentes em relação ao campo sem mira (70°) dá exatamente 2x, 4x e 8x
	for par in [[Player.SIGHT_2X, 2.0], [Player.SIGHT_4X, 4.0], [Player.SIGHT_8X, 8.0]]:
		var fov := Player.SIGHT_FOV[par[0]] as float
		var zoom := tan(deg_to_rad(70.0) * 0.5) / tan(deg_to_rad(fov) * 0.5)
		_check("zoom da mira %s é %.0f" % [_nome_da_mira(par[0]), par[1]], absf(zoom - par[1]) < 0.01, "zoom=%.3f" % zoom)

	# 2) as fotos: carregam, têm o tamanho da tabela, são transparentes por fora (o jogo aparece) e na lente
	for ampliacao in Hud.MIRAS:
		var m: Dictionary = Hud.MIRAS[ampliacao]
		var nome := _nome_da_mira(ampliacao)
		var tex := load(m["png"]) as Texture2D
		_check("foto da mira %s carrega" % nome, tex != null, str(m["png"]))
		if tex == null:
			continue
		_check("foto da mira %s tem o tamanho da tabela" % nome, tex.get_size() == m["tam"], str(tex.get_size()))
		var img := tex.get_image()
		var c: Vector2 = m["centro"]
		var r: float = m["raio"]
		var canto := img.get_pixel(4, 4).a
		_check("foto %s: fora da lente é transparente (o jogo aparece)" % nome, canto < 0.05, "a=%.2f" % canto)
		var vidro := _alfa_na_lente(img, c, 30.0, r - 25.0)
		_check("foto %s: vidro da lente transparente (o zoom aparece)" % nome, vidro < 0.05, "a=%.2f" % vidro)
		var anel := _alfa_na_lente(img, c, 30.0, r + 25.0)
		_check("foto %s: anel da lente opaco" % nome, anel > 0.95, "a=%.2f" % anel)

	# 3) layout: a base da mira encaixa na borda de baixo, o centro da lente cai no centro da tela, e a lente cabe na foto
	for ampliacao in Hud.MIRAS:
		var m: Dictionary = Hud.MIRAS[ampliacao]
		var nome := _nome_da_mira(ampliacao)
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

	# 4) no jogo: a foto aparece só mirando com 2x, 4x ou 8x; a câmera do jogador fica sem zoom e a vista de zoom acompanha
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
	for sight in [Player.SIGHT_2X, Player.SIGHT_4X, Player.SIGHT_8X]:
		jogador.aim_on = true
		jogador._aim_t = 0.0
		jogador.sight_index = sight
		jogador.cam_rig.fov_target = jogador.fov_da_camera()
		await _quadros(60)
		var nome := _nome_da_mira(sight)
		_check("mirando na %s: foto aparece" % nome, hud.mira_com_foto() == sight, "primeira_pessoa=%s" % str(jogador.cam_rig.first_person))
		_check("mirando na %s: câmera do jogador sem zoom (70°)" % nome, absf(jogador.cam_rig.fov_target - 70.0) < 0.01)
		_check("mirando na %s: vista de zoom no campo da ampliação" % nome,
			absf(hud._cam_zoom.fov - Player.SIGHT_FOV[sight]) < 0.2, "fov=%.2f" % hud._cam_zoom.fov)
		_check("mirando na %s: vista de zoom na mesma posição da câmera" % nome,
			hud._cam_zoom.global_transform.origin.distance_to(jogador.cam_rig.camera.global_transform.origin) < 0.01)
	jogador.sight_index = 1    # ponto vermelho: sem foto, zoom antigo
	jogador.cam_rig.fov_target = jogador.fov_da_camera()
	await _quadros(3)
	_check("ponto vermelho: sem foto", hud.mira_com_foto() < 0)
	jogador.sight_index = Player.SIGHT_8X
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
