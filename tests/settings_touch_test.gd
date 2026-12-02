extends SceneTree
## Teste (com Xvfb, toque real): AJUSTES abre a tela; barras, abas, sombras, EDITAR HUD e VOLTAR respondem ao toque.
## Rodar: xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --rendering-method gl_compatibility -s res://tests/settings_touch_test.gd

const ARTE_W := 1870.0
const ARTE_H := 841.0
var _failed := 0


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _touch(pos: Vector2, pressed: bool, idx: int = 0) -> void:
	var t := InputEventScreenTouch.new()
	t.index = idx
	t.pressed = pressed
	t.position = pos
	Input.parse_input_event(t)


## Toque de ~5 quadros (um toque real dura dezenas de milissegundos; 1 quadro é rápido demais para a emulação de mouse).
func _tap(pos: Vector2) -> void:
	_touch(pos, true)
	for i in 5:
		await process_frame
	_touch(pos, false)
	for i in 5:
		await process_frame


func _drag_to(from: Vector2, to: Vector2) -> void:
	_touch(from, true)
	await process_frame
	var d := InputEventScreenDrag.new()
	d.index = 0
	d.position = to
	d.relative = to - from
	Input.parse_input_event(d)
	await process_frame
	_touch(to, false)
	for i in 4:
		await process_frame


## Ponto na tela para uma coordenada da arte (1870x841).
func _pt(arte: Control, x: float, y: float) -> Vector2:
	var r := arte.get_global_rect()
	return r.position + Vector2(x / ARTE_W * r.size.x, y / ARTE_H * r.size.y)


func _run() -> void:
	# espera o autoload Settings carregar o arquivo antes de definir os valores do teste (senão ele sobrescreve)
	await process_frame
	var st: Node = root.get_node("Settings")
	st.sens["sens_x"] = 180
	st.shadows_on = false
	# 1) tela de jogo: AJUSTES abre a tela de configurações
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for i in 10:
		await process_frame
	var hud: Hud = null
	for c in main.get_children():
		if c is CanvasLayer:
			hud = c.get_child(0) as Hud
	var ajustes := hud._center("config", Vector2(1280, 720))
	await _tap(ajustes)
	for i in 10:
		await process_frame
	var cena: Node = current_scene
	_check("AJUSTES (toque) abre a tela de configurações", cena != null and cena.scene_file_path == "res://scenes/settings.tscn",
		"cena=%s" % (cena.scene_file_path if cena else "nenhuma"))
	if cena == null or cena.scene_file_path != "res://scenes/settings.tscn":
		quit(1)
		return
	var arte: TextureRect = null
	for c in cena.find_children("*", "TextureRect", true, false):
		arte = c
		break
	# 2) barra Sens X por toque: 80% da trilha
	var sx := _pt(arte, 785 + 0.8 * (1682 - 785), 496)
	await _drag_to(_pt(arte, 785 + 0.5 * (1682 - 785), 496), sx)
	_check("Sens X muda com arrasto (toque)", absf(float(st.sens["sens_x"]) - 160.0) < 6.0, "sens_x=%s" % str(st.sens["sens_x"]))
	# 3) cada uma das 8 barras, por toque, muda a opção certa e salva no arquivo
	var rows: Array = load("res://scripts/settings_menu.gd").ROW_Y
	var opcoes: Array = st.OPTIONS
	for i in opcoes.size():
		var id: String = opcoes[i][0]
		await _tap(_pt(arte, 785 + 0.3 * (1682 - 785), rows[i]))
		var v := float(st.sens[id])
		var esperado := 0.3 * float(st.MAX_GENERAL if id == "general" else 200)     # 30% da trilha (a de movimento vai até 400)
		_check("barra '%s' muda o parâmetro '%s' por toque" % [opcoes[i][1], id], absf(v - esperado) < 4.0 * (2.0 if id == "general" else 1.0), "valor=%s" % str(v))
	var cfg := ConfigFile.new()
	cfg.load(st.FILE)
	_check("valores das barras são salvos no arquivo", absf(float(cfg.get_value("sens", "sens_y", -1)) - float(st.sens["sens_y"])) < 0.01,
		"arquivo=%s" % str(cfg.get_value("sens", "sens_y", -1)))
	# 4) aba GRÁFICOS: sombras por toque
	await _tap(_pt(arte, 175, 480))
	for i in 10:
		await process_frame   # deixa a aba montar o layout antes de tocar
	var sombras: CheckButton = null
	for c in cena.find_children("sombras", "CheckButton", true, false):
		sombras = c
	_check("aba GRÁFICOS mostra as sombras", sombras != null and sombras.visible)
	if sombras != null and sombras.visible:
		await _tap(sombras.get_global_rect().get_center())
		_check("sombras ligam com toque", st.shadows_on == true, "shadows=%s" % str(st.shadows_on))
	# 5) aba CONTROLES mostra o modo de mira
	await _tap(_pt(arte, 175, 262))
	var prec: OptionButton = null
	for c in cena.find_children("precisao", "OptionButton", true, false):
		prec = c
	_check("aba CONTROLES mostra o modo de mira", prec != null and prec.visible)
	# 6) EDITAR HUD (aba) abre a cena de jogo em modo de edição
	await _tap(_pt(arte, 175, 556))
	for i in 10:
		await process_frame
	var hud_edit := false
	for c in current_scene.get_children():
		if c is CanvasLayer:
			hud_edit = (c.get_child(0) as Hud).edit_mode
	_check("EDITAR HUD abre o jogo em modo de edição", current_scene.scene_file_path == "res://scenes/main.tscn" and hud_edit,
		"cena=%s edit_mode=%s" % [current_scene.scene_file_path, str(hud_edit)])
	# 7) volta à tela de configurações e fecha com VOLTAR
	cena = null
	var st2: Node = load("res://scenes/settings.tscn").instantiate()
	root.add_child(st2)
	current_scene = st2
	for i in 8:
		await process_frame
	var voltar := _pt(st2.find_children("*", "TextureRect", true, false)[0], 953, 742)
	await _tap(voltar)
	for i in 10:
		await process_frame
	_check("VOLTAR volta ao jogo", current_scene.scene_file_path == "res://scenes/main.tscn", "cena=%s" % current_scene.scene_file_path)
	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
