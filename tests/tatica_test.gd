extends SceneTree
## Teste (headless): marcação tática (PING). Cada marca vale 10 s; no máximo 3 ativas (entrando uma nova, sai a mais
## antiga); tipo desconhecido e região vazia são ignorados; o menu só oferece nomes reais do mapa.
## Rodar: godot --headless --path . -s res://tests/tatica_test.gd

var _failed := 0


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _run() -> void:
	var t := Tatica.new()
	t.marcar("ATACAR", "Praça Central", Vector3(0.0, 0.0, 0.0), 0.0)
	_check("marca entra e está ativa", t.ativas(0.0).size() == 1)
	_check("marca vale 10 s (ativa aos 9,9 s, vencida aos 10 s)", t.ativas(9.9).size() == 1 and t.ativas(10.0).size() == 0)

	t.marcar("CUIDADO", "Base A", Vector3(-39.0, 0.0, 31.0), 1.0)
	t.marcar("DEFENDER", "Base B", Vector3(39.0, 0.0, -31.0), 2.0)
	t.marcar("REAGRUPAR", "Túnel Central", Vector3(0.0, -3.2, 0.0), 3.0)
	_check("limite de 3 marcas: a mais antiga sai", t.marcas.size() == 3 and t.marcas[0]["tipo"] == "CUIDADO",
		"n=%d" % t.marcas.size())

	t.marcar("INVENTADO", "Base A", Vector3.ZERO, 3.0)
	t.marcar("ATACAR", "", Vector3.ZERO, 3.0)
	_check("tipo desconhecido e região vazia são ignorados", t.marcas.size() == 3)

	_check("restante conta o tempo que falta", absf(Tatica.restante(t.marcas[0], 4.0) - 7.0) < 0.001,
		"restante=%.2f" % Tatica.restante(t.marcas[0], 4.0))
	_check("restante nunca fica negativo", Tatica.restante(t.marcas[0], 99.0) == 0.0)

	t.atualiza(12.0)
	_check("atualiza tira as vencidas (CUIDADO e DEFENDER saem aos 12 s)", t.marcas.size() == 1 and t.marcas[0]["tipo"] == "REAGRUPAR")

	# o menu de PING só oferece nomes reais: cada região tem de existir em AREAS (ou ser "AQUI")
	var D = load("res://scripts/dust2_dados.gd")
	var nomes_reais := []
	for area in D.AREAS:
		nomes_reais.append(area[0])
	var faltando := []
	for nome in Tatica.REGIOES:
		if nome != "AQUI" and not nomes_reais.has(nome):
			faltando.append(nome)
	_check("regiões do menu de PING são nomes reais do mapa", faltando.is_empty(), "sem nome: %s" % str(faltando))
	_check("menu de PING tem os 4 tipos", Tatica.TIPOS.size() == 4)

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
