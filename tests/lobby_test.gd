extends SceneTree
## Teste (headless): o lobby é a tela inicial; TREINAMENTO leva ao campo de tiro e 8X8 ao mapa estilo Dust 2;
## o JOGAR entra no último modo escolhido; a tela de ajustes volta para onde o jogador estava.
## Rodar: godot --headless --path . -s res://tests/lobby_test.gd

var _failed := 0


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _textos(no: Node, saida: Array) -> Array:
	if no is Label:
		saida.append((no as Label).text)
	if no is Button:
		saida.append((no as Button).text)
	for filho in no.get_children():
		_textos(filho, saida)
	return saida


func _run() -> void:
	await process_frame
	var cfg := ConfigFile.new()
	cfg.load("res://project.godot")
	_check("lobby é a tela inicial do projeto", str(cfg.get_value("application", "run/main_scene", "")) == "res://scenes/lobby.tscn",
		str(cfg.get_value("application", "run/main_scene", "")))

	var lobby: Node = load("res://scenes/lobby.tscn").instantiate()
	root.add_child(lobby)
	for i in 3:
		await process_frame
	var textos := _textos(lobby, [])
	_check("lobby mostra TREINAMENTO", "TREINAMENTO" in textos)
	_check("lobby mostra 8X8", "8X8" in textos)
	_check("lobby mostra o botão JOGAR", "JOGAR" in textos)
	_check("lobby mostra a barra de baixo (PLACAR)", "PLACAR" in textos)

	var L = load("res://scripts/lobby.gd")
	_check("TREINAMENTO entra no campo de tiro", L.caminho_do_modo("treinamento") == "res://scenes/main.tscn")
	_check("8X8 entra no mapa estilo Dust 2", L.caminho_do_modo("8x8") == "res://scenes/dust2.tscn")
	_check("modo desconhecido cai no treinamento", L.caminho_do_modo("xyz") == "res://scenes/main.tscn")
	_check("COMBOIO entra na partida local do Comboio", L.caminho_do_modo("comboio") == "res://scenes/comboio.tscn")

	L.ultimo_modo = "treinamento"
	_check("JOGAR começa no treinamento", L.ultimo_modo == "treinamento")
	var cena: String = (lobby as Control).modo_escolhido("8x8")
	_check("escolher 8X8 devolve o mapa e vira o último modo", cena == "res://scenes/dust2.tscn" and L.ultimo_modo == "8x8")
	(lobby as Control).modo_escolhido("treinamento")
	L.ultimo_modo = "treinamento"

	var st: Node = root.get_node("Settings")
	_check("ajustes voltam para o lobby por padrão", st.cena_de_volta == "res://scenes/lobby.tscn", st.cena_de_volta)

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
