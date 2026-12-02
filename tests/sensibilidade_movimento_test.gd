extends SceneTree
## Teste (headless): a barra de movimento vai de 0 a 200, como as outras. Cada posição da barra anda GANHO_MOVIMENTO vezes o base
## (6, o triplo do anterior). Padrão 180 = 1,296 graus por pixel. Mira e olhadinha não mudam.
## Arquivo salvo: sem versão e versão 2 (APK de 3ad32e6, barra de 0 a 400) dão o mesmo efeito de antes.
## Rodar: godot --headless --path . -s res://tests/sensibilidade_movimento_test.gd

var _failed := 0


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _acha_barras(no: Node, saida: Array) -> Array:
	if no is HSlider:
		saida.append(no)
	for filho in no.get_children():
		_acha_barras(filho, saida)
	return saida


func _run() -> void:
	await process_frame
	var st = load("res://scripts/settings.gd").new()
	st._ready()
	st.sens = st.DEFAULTS.duplicate()     # valores padrão, sem o arquivo do usuário
	_check("padrão da movimentação é 180 (a mesma posição de antes)", st.DEFAULTS["general"] == 180, str(st.DEFAULTS["general"]))
	_check("movimento: 1,296 graus por pixel (6x os 0,216 base)", absf(st.deg_per_px("general") - 1.296) < 0.0001,
		"%.4f" % st.deg_per_px("general"))
	_check("mira 2x não muda: 0,186 graus por pixel", absf(st.deg_per_px("scope_2x") - 0.186) < 0.0001,
		"%.4f" % st.deg_per_px("scope_2x"))
	_check("olhadinha não muda: 0,156 graus por pixel", absf(st.deg_per_px("freelook") - 0.156) < 0.0001,
		"%.4f" % st.deg_per_px("freelook"))

	# as barras da tela de configurações continuam de 0 a 200
	var scene: Node = load("res://scenes/settings.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	var barras := _acha_barras(scene, [])
	var todas_200 := barras.size() == 8
	for b in barras:
		if absf((b as HSlider).max_value - 200.0) > 0.001:
			todas_200 = false
	_check("8 barras de sensibilidade, todas de 0 a 200", todas_200, "n=%d" % barras.size())
	scene.queue_free()
	await process_frame

	# guarda o arquivo real para restaurar no fim
	var caminho: String = st.FILE
	var antigo := FileAccess.get_file_as_bytes(caminho) if FileAccess.file_exists(caminho) else PackedByteArray()
	var existia := FileAccess.file_exists(caminho)

	var cfg := ConfigFile.new()
	cfg.set_value("sens", "general", 180)     # arquivo antigo: sem versão, a barra já era de 0 a 200
	cfg.save(caminho)
	st.load_file()
	_check("arquivo antigo com 180 continua 180", absf(float(st.sens["general"]) - 180.0) < 0.001, str(st.sens["general"]))
	_check("arquivo antigo: o movimento usa o ganho novo (1,296)", absf(st.deg_per_px("general") - 1.296) < 0.0001,
		"%.4f" % st.deg_per_px("general"))

	cfg = ConfigFile.new()
	cfg.set_value("sens", "general", 360)     # versão 2 (APK de 3ad32e6): barra de 0 a 400
	cfg.set_value("sens", "versao", 2)
	cfg.save(caminho)
	st.load_file()
	_check("arquivo versão 2 com 360 vira 180", absf(float(st.sens["general"]) - 180.0) < 0.001, str(st.sens["general"]))
	_check("arquivo versão 2: 360 vira 180 e dá 1,296 graus por pixel", absf(st.deg_per_px("general") - 1.296) < 0.0001,
		"%.4f" % st.deg_per_px("general"))

	cfg = ConfigFile.new()
	cfg.set_value("sens", "general", 250)     # arquivo novo (versão 3): mantém o valor
	cfg.set_value("sens", "versao", 3)
	cfg.save(caminho)
	st.load_file()
	_check("arquivo novo com 250 continua 250", absf(float(st.sens["general"]) - 250.0) < 0.001, str(st.sens["general"]))

	st.sens["general"] = 90.0
	st.save_file()
	var lido := ConfigFile.new()
	lido.load(caminho)
	_check("ao salvar: grava versão 3 e o valor 90",
		int(lido.get_value("sens", "versao", 0)) == 3 and absf(float(lido.get_value("sens", "general", -1)) - 90.0) < 0.001)

	if existia:
		var f := FileAccess.open(caminho, FileAccess.WRITE)
		f.store_buffer(antigo)
		f.close()
	else:
		DirAccess.remove_absolute(caminho)

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
