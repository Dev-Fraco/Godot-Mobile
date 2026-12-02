extends SceneTree
## Teste (headless): a sensibilidade de movimento tem o dobro do valor de antes (padrão 360 na escala 0-400, que dá
## 0,432 graus por pixel). Arquivo antigo (sem versão, com 180) é convertido para 360; arquivo novo mantém o valor.
## Rodar: godot --headless --path . -s res://tests/sensibilidade_movimento_test.gd

var _failed := 0


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var st = load("res://scripts/settings.gd").new()
	st._ready()
	st.sens = st.DEFAULTS.duplicate()     # valores padrão, sem o arquivo do usuário
	_check("padrão da sensibilidade de movimento é 360", st.DEFAULTS["general"] == 360, str(st.DEFAULTS["general"]))
	_check("movimento: 0,432 graus por pixel (o dobro de 0,216)", absf(st.deg_per_px("general") - 0.432) < 0.0001,
		"%.4f" % st.deg_per_px("general"))
	# guarda o arquivo real para restaurar no fim
	var caminho: String = st.FILE
	var antigo := FileAccess.get_file_as_bytes(caminho) if FileAccess.file_exists(caminho) else PackedByteArray()
	var existia := FileAccess.file_exists(caminho)

	var cfg := ConfigFile.new()
	cfg.set_value("sens", "general", 180)     # arquivo antigo: sem versão, escala 0-200
	cfg.save(caminho)
	st.load_file()
	_check("arquivo antigo com 180 vira 360", absf(float(st.sens["general"]) - 360.0) < 0.001, str(st.sens["general"]))

	cfg = ConfigFile.new()
	cfg.set_value("sens", "general", 250)     # arquivo novo (versão 2) mantém o valor
	cfg.set_value("sens", "versao", 2)
	cfg.save(caminho)
	st.load_file()
	_check("arquivo novo com 250 continua 250", absf(float(st.sens["general"]) - 250.0) < 0.001, str(st.sens["general"]))

	if existia:
		var f := FileAccess.open(caminho, FileAccess.WRITE)
		f.store_buffer(antigo)
		f.close()
	else:
		DirAccess.remove_absolute(caminho)

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
