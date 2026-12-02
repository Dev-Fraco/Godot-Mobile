extends SceneTree
## Teste (headless): tela de configurações carrega com os valores salvos; layout do HUD salva e lê de volta.
## Rodar: godot --headless --path . -s res://tests/settings_test.gd

var _failed := 0


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var st: Node = root.get_node("Settings")
	st.sens["general"] = 123
	st.precision_mode = 1
	var scene: Node = load("res://scenes/settings.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var sliders := _find_sliders(scene)
	_check("menu tem 8 barras de sensibilidade (inclui Sens X e Sens Y)", sliders.size() == 8, "n=%d" % sliders.size())
	var found := false
	for s in sliders:
		if absf(float((s as HSlider).value) - 123.0) < 0.01:
			found = true
	_check("barra carrega o valor salvo (123)", found)
	_check("deg_per_px usa a barra (escala 0-200, movimento com o ganho GANHO_MOVIMENTO)",
		absf(st.deg_per_px("general") - st.BASE_DEG_PER_PX * 1.23 * st.GANHO_MOVIMENTO) < 0.0001)
	scene.queue_free()
	await process_frame

	# layout do HUD: salvar e ler
	var hud := Hud.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(hud)
	await process_frame
	hud.set_edit(true)
	hud._entry("fire")["x"] = 0.5
	hud._entry("fire")["s"] = 1.3
	hud._entry("fire")["a"] = 0.4
	hud._save_layout()
	var again := Hud.new()
	again._load_layout()
	_check("layout salvo: posição", absf(float(again._entry("fire")["x"]) - 0.5) < 0.001)
	_check("layout salvo: tamanho", absf(float(again._entry("fire")["s"]) - 1.3) < 0.001)
	_check("layout salvo: opacidade", absf(float(again._entry("fire")["a"]) - 0.4) < 0.001)
	DirAccess.remove_absolute(Hud.LAYOUT_FILE)   # não deixa o layout de teste no disco
	hud.queue_free()
	await process_frame

	print("")
	print("RESULTADO: %s" % ("OK" if _failed == 0 else "%d falha(s)" % _failed))
	quit(0 if _failed == 0 else 1)


func _find_sliders(node: Node) -> Array:
	var out := []
	for c in node.get_children():
		if c is HSlider:
			out.append(c)
		out.append_array(_find_sliders(c))
	return out
