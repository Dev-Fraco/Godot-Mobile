extends SceneTree
## Teste (headless) do HUD e dos controles de toque do Comboio Fantasma: formatação dos números, mapeamento dos
## analógicos, layout das duas telas (botões dentro da tela e sem sobreposição) e os sinais emitidos pelos toques.
## Rodar: godot --headless --path . -s res://tests/comboio_hud_test.gd

const CAMINHAO := ComboioHud.Modo.CAMINHAO
const DRONE := ComboioHud.Modo.DRONE

var _failed := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


## Todos os círculos (analógicos e botões) de uma tela, achatados numa lista com nome, centro e raio.
func _circulos(lay: Dictionary) -> Array:
	var lista: Array = []
	for grupo in ["analogicos", "botoes"]:
		for id in lay[grupo]:
			var c: Dictionary = lay[grupo][id]
			lista.append({"nome": id, "centro": c["centro"], "raio": c["raio"]})
	return lista


func _run() -> void:
	# 1) formatação dos números
	_check("velocidade: 10 m/s mostra 36 km/h", ComboioHud.texto_velocidade(10.0) == "36 km/h", ComboioHud.texto_velocidade(10.0))
	_check("tempo: 900 s mostra 15:00", ComboioHud.texto_tempo(900.0) == "15:00", ComboioHud.texto_tempo(900.0))
	_check("tempo: 65,2 s mostra 01:06 (arredonda para cima)", ComboioHud.texto_tempo(65.2) == "01:06", ComboioHud.texto_tempo(65.2))
	_check("tempo: abaixo de zero mostra 00:00", ComboioHud.texto_tempo(-3.0) == "00:00")
	_check("distância: 412 m", ComboioHud.texto_distancia(412.4) == "412 m", ComboioHud.texto_distancia(412.4))
	_check("distância: 1500 m vira 1.5 km", ComboioHud.texto_distancia(1500.0) == "1.5 km", ComboioHud.texto_distancia(1500.0))
	_check("vida: 80 é verde, 40 é âmbar, 10 é vermelha",
		ComboioHud.cor_vida(80.0) == ComboioHud.COR_OK and ComboioHud.cor_vida(40.0) == ComboioHud.COR_CAMINHAO and ComboioHud.cor_vida(10.0) == ComboioHud.COR_ALERTA)
	_check("estado: DESTRUÍDO e LIGANDO com o texto certo",
		ComboioHud.texto_estado(ComboioVeiculo.Estado.DESTRUIDO) == "DESTRUÍDO" and ComboioHud.texto_estado(ComboioVeiculo.Estado.LIGANDO) == "LIGANDO")

	# 2) analógico: vetor em -1..1, eixo Y para cima, zona morta e limite
	var c := Vector2(100.0, 100.0)
	_check("analógico: no centro vale zero", ComboioControleToque.vetor_analogico(c, c, 50.0) == Vector2.ZERO)
	_check("analógico: dentro da zona morta vale zero", ComboioControleToque.vetor_analogico(c + Vector2(3.0, 0.0), c, 50.0) == Vector2.ZERO)
	var dir := ComboioControleToque.vetor_analogico(c + Vector2(50.0, 0.0), c, 50.0)
	_check("analógico: no contorno para a direita dá x = 1", is_equal_approx(dir.x, 1.0) and is_equal_approx(dir.y, 0.0), str(dir))
	var cima := ComboioControleToque.vetor_analogico(c + Vector2(0.0, -50.0), c, 50.0)
	_check("analógico: para cima na tela dá y = 1 (y da tela cresce para baixo)", is_equal_approx(cima.y, 1.0), str(cima))
	var longe := ComboioControleToque.vetor_analogico(c + Vector2(300.0, 0.0), c, 50.0)
	_check("analógico: passando do raio o vetor fica com comprimento 1", is_equal_approx(longe.length(), 1.0), str(longe))
	var meio := ComboioControleToque.vetor_analogico(c + Vector2(-25.0, 0.0), c, 50.0)
	_check("analógico: meio raio para a esquerda dá x = -0,432 (zona morta descontada)", absf(meio.x + 0.43182) < 0.001, str(meio))

	# 3) layout: dentro da tela, sem sobreposição, e cada tela com os próprios controles
	var telas := [Vector2(2340.0, 1080.0), Vector2(1280.0, 720.0), Vector2(1920.0, 1080.0)]
	for modo in [CAMINHAO, DRONE]:
		var nome_modo := "caminhão" if modo == CAMINHAO else "drone"
		for tela in telas:
			var lay := ComboioHud.layout(modo, tela)
			var lista := _circulos(lay)
			var dentro := true
			for item in lista:
				var p: Vector2 = item["centro"]
				var r: float = item["raio"]
				if p.x - r < 0.0 or p.y - r < 0.0 or p.x + r > tela.x or p.y + r > tela.y:
					dentro = false
			_check("layout %s em %dx%d: todos os controles cabem na tela" % [nome_modo, tela.x, tela.y], dentro)
			var sobrepostos := []
			for i in lista.size():
				for j in range(i + 1, lista.size()):
					var a: Dictionary = lista[i]
					var b: Dictionary = lista[j]
					if (a["centro"] as Vector2).distance_to(b["centro"]) < float(a["raio"]) + float(b["raio"]):
						sobrepostos.append("%s x %s" % [a["nome"], b["nome"]])
			_check("layout %s em %dx%d: nenhum controle sobre outro" % [nome_modo, tela.x, tela.y], sobrepostos.is_empty(), str(sobrepostos))

	var lay_c := ComboioHud.layout(CAMINHAO, telas[0])
	var lay_d := ComboioHud.layout(DRONE, telas[0])
	var botoes_c: Array = lay_c["botoes"].keys()
	var botoes_d: Array = lay_d["botoes"].keys()
	_check("carro tem LIGAR, DRONE, SAIR e REPARAR (pegar e instalar são a pé, no HUD do personagem)", botoes_c.has("ligar") and botoes_c.has("drone") and botoes_c.has("sair") and botoes_c.has("reparar") and not botoes_c.has("pegar") and not botoes_c.has("instalar"), str(botoes_c))
	_check("drone tem DETONAR, VOLTAR, FRENTE e MARCAR, e nenhum botão do carro", botoes_d.has("detonar") and botoes_d.has("voltar") and botoes_d.has("frente") and botoes_d.has("marcar") and not botoes_d.has("ligar") and not botoes_d.has("sair"), str(botoes_d))
	_check("caminhão tem 1 analógico (dirigir); drone tem 1 só (voo: subir, descer e deslizar)", (lay_c["analogicos"] as Dictionary).size() == 1 and (lay_d["analogicos"] as Dictionary).size() == 1 and (lay_d["analogicos"] as Dictionary).has("voo"))

	# 4) HUD: toques viram sinais, e o drone e o caminhão desenham sem erro
	var hud := ComboioHud.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(hud)
	await process_frame
	var pressionados: Array = []
	var soltos: Array = []
	var analogicos: Array = []
	hud.acao_pressionada.connect(func(id: String) -> void: pressionados.append(id))
	hud.acao_solta.connect(func(id: String) -> void: soltos.append(id))
	hud.analogico_mudou.connect(func(id: String, v: Vector2) -> void: analogicos.append([id, v]))

	hud.mostrar(CAMINHAO)
	hud.atualizar_caminhao({"estado": ComboioVeiculo.Estado.DESLIGADO, "velocidade": 4.0, "pecas": ["bateria"], "vida": [100.0, 80.0, 50.0, 20.0], "reparando": -1, "carregando": "bobina", "tempo_restante": 800.0, "distancia_zona": 1200.0, "na_zona": false, "ligado": false})
	hud.mostrar_aviso("teste")
	await process_frame
	await process_frame
	var tamanho := hud.size
	var l := ComboioHud.layout(CAMINHAO, tamanho)
	var ponto_ligar: Vector2 = l["botoes"]["ligar"]["centro"]
	hud.tocar(0, ponto_ligar, true)
	hud.tocar(0, ponto_ligar, false)
	_check("toque no botão LIGAR emite acao_pressionada e acao_solta", pressionados == ["ligar"] and soltos == ["ligar"], str(pressionados) + " " + str(soltos))

	var centro_dir: Vector2 = l["analogicos"]["principal"]["centro"]
	var raio_dir: float = l["analogicos"]["principal"]["raio"]
	hud.tocar(1, centro_dir, true)
	hud.arrastar(1, centro_dir + Vector2(0.0, -raio_dir))
	var ultimo: Array = analogicos.back() if not analogicos.is_empty() else ["", Vector2.ZERO]
	_check("analógico: arrastar para cima dá principal com y = 1", ultimo[0] == "principal" and is_equal_approx((ultimo[1] as Vector2).y, 1.0), str(ultimo))
	hud.tocar(1, centro_dir, false)
	var final: Array = analogicos.back()
	_check("analógico: soltar o dedo zera o valor", final[0] == "principal" and final[1] == Vector2.ZERO, str(final))

	# dois dedos: um no analógico e outro no botão ao mesmo tempo
	pressionados.clear()
	soltos.clear()
	hud.tocar(2, centro_dir, true)
	hud.tocar(3, l["botoes"]["sair"]["centro"], true)
	_check("multitoque: analógico e botão funcionam ao mesmo tempo", pressionados == ["sair"], str(pressionados))
	hud.tocar(2, centro_dir, false)
	hud.tocar(3, l["botoes"]["sair"]["centro"], false)

	# troca para o drone: os toques agora são os do drone
	hud.mostrar(DRONE)
	hud.atualizar_drone({"no_ar": true, "bateria": 42.0, "bateria_total": 60.0, "vinculo": 12.0, "vinculo_total": 30.0, "altitude": 8.5, "velocidade": 3.0, "raio": 3.0, "controle": true})
	await process_frame
	await process_frame
	pressionados.clear()
	var ld := ComboioHud.layout(DRONE, tamanho)
	hud.tocar(4, ld["botoes"]["detonar"]["centro"], true)
	hud.tocar(4, ld["botoes"]["detonar"]["centro"], false)
	_check("drone: toque em DETONAR emite o sinal certo", pressionados == ["detonar"], str(pressionados))
	hud.tocar(5, ld["botoes"]["ligar"]["centro"] if ld["botoes"].has("ligar") else Vector2(-100.0, -100.0), true)
	_check("drone: toque fora dos botões não emite nada", pressionados == ["detonar"], str(pressionados))

	# fim de partida: qualquer toque só volta ao menu
	pressionados.clear()
	hud.mostrar_fim("EXTRAÇÃO! O time A venceu")
	hud.tocar(6, Vector2(tamanho.x * 0.5, tamanho.y * 0.5), true)
	_check("fim de partida: um toque na tela emite menu", pressionados == ["menu"], str(pressionados))
	await process_frame
	await process_frame
	hud.queue_free()

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES DO HUD DO COMBOIO PASSARAM")
	quit(1 if _failed > 0 else 0)
