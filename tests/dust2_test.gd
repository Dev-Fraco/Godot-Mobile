extends SceneTree
## Teste (headless): o mapa estilo Dust 2 carrega com as partes e a colisão; as bases A e B e o meio são pisáveis; o
## túnel vertical tem chão, rampas nas duas pontas, salas de emboscada e luminárias; as paredes bloqueiam o caminho
## para fora do mapa e seguram quem cai de cima; o minimapa e os nomes das áreas funcionam; a grama existe; a pegada
## fica marcada; quem cai para fora do mapa volta à Base A, e quem cai sem vida renasce na base mais perto.
## As bases A e B têm letra no chão, entrada na cor do time e placa com o nome da entrada (sem colisão).
## Rodar: godot --headless --path . -s res://tests/dust2_test.gd

var _failed := 0


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var mapa: Node = load("res://scenes/dust2.tscn").instantiate()
	root.add_child(mapa)
	for i in 5:
		await process_frame
	var mapa_node := mapa.get_node_or_null("Mapa")
	_check("mapa carregado (nó Mapa)", mapa_node != null)
	var partes := ["chao", "piso_subterraneo", "teto_subterraneo", "solo_subterraneo", "parede_tunel", "parede_concreto",
		"parede_azulejo", "parede_enfeitada", "parede_tijolo", "parede_baixa", "portal", "enfeites", "pilares"]
	var com_colisao := 0
	for p in partes:
		var mi := _acha(mapa, p)
		if mi != null and mi.get_child_count() > 0:
			com_colisao += 1
	_check("partes do mapa, cada uma com colisão", com_colisao == partes.size(), "n=%d de %d" % [com_colisao, partes.size()])
	var chao := _acha(mapa, "chao")
	_check("chão usa o shader de degradê", chao != null and chao.material_override is ShaderMaterial
		and (chao.material_override as ShaderMaterial).get_shader_parameter("pesos") != null)
	var tijolo := _acha(mapa, "parede_tijolo")
	_check("parede de tijolo usa o shader de tijolo (modo 7)", tijolo != null and tijolo.material_override is ShaderMaterial
		and int((tijolo.material_override as ShaderMaterial).get_shader_parameter("modo")) == 7)
	var tunel := _acha(mapa, "piso_subterraneo")
	_check("túnel com material preto (modo 8)", tunel != null and tunel.material_override is ShaderMaterial
		and int((tunel.material_override as ShaderMaterial).get_shader_parameter("modo")) == 8)

	var jog: Player = null
	for c in mapa.find_children("*", "", true, false):
		if c is Player:
			jog = c
	if jog == null:
		print("FALHA sem jogador")
		quit(1)
		return
	var S = load("res://scripts/dust2.gd")
	var D = load("res://scripts/dust2_dados.gd")

	# bases, meio, túnel, salas e rampas: o jogador fica de pé na altura do chão de cada lugar
	for ponto in [["Base A", Vector3(-39.0, 0.0, 31.0), 0.0], ["Base B", Vector3(39.0, 0.0, -31.0), 0.0],
			["praça central", Vector3(-15.0, 0.0, -10.0), 0.0], ["em cima do teto do túnel", Vector3(0.0, 0.0, -2.0), 0.0],
			["centro do túnel", Vector3(0.0, -3.2, 1.0), -3.2], ["túnel, trecho norte", Vector3(0.0, -3.2, -15.0), -3.2],
			["sala de emboscada", Vector3(-9.0, -3.2, -5.0), -3.2], ["nicho do túnel", Vector3(-9.0, -3.2, -14.0), -3.2],
			["rampa norte", Vector3(-1.0, -1.6, -22.0), -1.6], ["rampa sul", Vector3(1.0, -1.6, 22.0), -1.6]]:
		jog.global_position = ponto[1] + Vector3(0.0, 0.5, 0.0)
		jog.velocity = Vector3.ZERO
		for i in 120:
			await physics_frame
		_check("de pé: %s" % ponto[0], jog.is_on_floor() and absf(jog.global_position.y - ponto[2]) < 0.2,
			"y=%.2f esperado=%.2f" % [jog.global_position.y, ponto[2]])

	# parede de tijolo da borda oeste (3 m): quem cai de cima para no topo
	jog.global_position = Vector3(-49.0, 6.0, 1.0)
	jog.velocity = Vector3.ZERO
	for i in 120:
		await physics_frame
	_check("parede de tijolo segura quem cai (topo, 3 m)", jog.is_on_floor() and absf(jog.global_position.y - 3.0) < 0.2,
		"y=%.2f esperado=3.00" % jog.global_position.y)

	# paredes: um raio da Base A para o oeste, para fora do mapa, bate numa parede
	var espaco := jog.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(-39.0, 1.5, 31.0), Vector3(-70.0, 1.5, 31.0))
	q.exclude = [jog.get_rid()]
	var hit := espaco.intersect_ray(q)
	_check("parede bloqueia o caminho para fora do mapa (oeste)", not hit.is_empty(),
		"colisor=%s" % (str(hit.collider.name) if not hit.is_empty() else "-"))

	# grama: lâminas espetadas em MultiMesh
	var grama := mapa.find_child("grama", true, false) as MultiMeshInstance3D
	var n_grama := grama.multimesh.instance_count if grama != null else -1
	_check("grama com lâminas (MultiMesh)", n_grama >= 5000, "n=%d" % n_grama)

	# pegada: carimbar dentro da Base A marca o mapa de pegadas (20 px por metro)
	mapa.marcar_pegada(Vector2(-38.0, 30.0), Vector2(1.0, 0.0))
	var rastro: Image = mapa.get("_rastro_img")
	var marca := rastro.get_pixel(int((-38.0 + 60.0) * 20.0), int((30.0 + 50.0) * 20.0)).r
	_check("pegada marcada no mapa de pisada", marca > 0.9, "valor=%.2f" % marca)

	# minimapa: o nó do mapa está no grupo que o HUD consulta, com a textura pronta
	_check("mapa no grupo do minimapa (mapa_grade)", mapa.is_in_group("mapa_grade"))
	var tex = mapa.get("_mapa_tex")
	_check("textura do minimapa pronta (240x200)", tex != null and tex.get_width() == 240 and tex.get_height() == 200)
	# minimapa do subterrâneo: o túnel aparece claro e a superfície apagada (aparece quando o jogador está embaixo)
	var tex_sub = mapa.get("_mapa_tex_sub")
	var img_sub: Image = tex_sub.get_image() if tex_sub != null else null
	var claro := img_sub.get_pixel(29 * 4 + 1, 25 * 4 + 1).r if img_sub != null else -1.0
	var apagado := img_sub.get_pixel(10 * 4 + 1, 40 * 4 + 1).r if img_sub != null else -1.0
	_check("minimapa do subterrâneo: túnel claro, superfície apagada", img_sub != null and claro > apagado + 0.2,
		"túnel=%.2f superfície=%.2f" % [claro, apagado])

	# nomes das áreas: superfície e túnel usam listas separadas
	var nomes := [["Base A · Cobertura", Vector3(-39.0, 0.0, 31.0)], ["Base B · Plataforma B", Vector3(39.0, 0.0, -31.0)],
		["Praça Central", Vector3(-15.0, 0.0, -10.0)], ["Praça Central · Entrada Norte da Praça", Vector3(-11.0, 0.0, -19.0)],
		["Entrada Norte do Túnel", Vector3(0.0, 0.0, -22.0)], ["Túnel Central", Vector3(0.0, -3.2, 1.0)],
		["Base A · Entrada Principal", Vector3(-31.0, 0.0, 27.0)], ["Base A · Corredor de Acesso", Vector3(-43.0, 0.0, 19.0)],
		["Base B · Entrada Sul", Vector3(41.0, 0.0, -25.0)], ["Praça Central · Saída Oeste", Vector3(-17.0, 0.0, -1.0)],
		["Praça Central · Saída Leste", Vector3(17.0, 0.0, -1.0)], ["Praça Central · Barreira Curva", Vector3(-15.0, 0.0, -13.0)],
		["Túnel · Nicho", Vector3(-9.0, -3.2, -14.0)], ["Túnel · Sala de Emboscada", Vector3(-9.0, -3.2, -5.0)],
		["", Vector3(-59.0, 0.0, -49.0)]]
	for n in nomes:
		var achado: String = mapa.nome_do_lugar(n[1])
		_check("nome em %s" % str(n[1]), achado == n[0], "achou='%s'" % achado)
	# cada célula andável tem um nome (e só um: a grade guarda um índice por célula)
	var sem_nome := 0
	for r in D.GRADE.size():
		for c in (D.GRADE[r] as String).length():
			if (D.GRADE[r] as String)[c] == "." and int(D.CELULAS_SUP[r][c]) == 0:
				sem_nome += 1
	_check("toda célula andável tem nome", sem_nome == 0, "sem nome=%d" % sem_nome)

	# luminárias no teto do túnel e placas com o nome das áreas
	var luzes := 0
	if mapa_node != null:
		for n in mapa_node.find_children("*", "OmniLight3D", true, false):
			if not str(n.name).begins_with("identidade_"):
				luzes += 1
	_check("luminárias do túnel (5)", luzes == D.LUZES.size() and luzes == 5, "n=%d" % luzes)

	# identidade das bases: trilhos da cor do time, janelas, uma porta por base e uma luz por base; nada tem colisão
	var raiz := mapa_node.find_child("identidade_bases", true, false) if mapa_node != null else null
	_check("identidade das bases: 2 portas e 4 janelas", D.PORTAS.size() == 2 and D.JANELAS.size() == 4 and D.TRILHOS.size() >= 6,
		"portas=%d janelas=%d trilhos=%d" % [D.PORTAS.size(), D.JANELAS.size(), D.TRILHOS.size()])
	var luzes_base := raiz.find_children("identidade_luz_*", "OmniLight3D", false, false).size() if raiz != null else -1
	_check("uma luz por base (A e B)", luzes_base == 2, "n=%d" % luzes_base)
	var com_colisao_id := 0
	if raiz != null:
		for n in raiz.find_children("*", "CollisionObject3D", true, false):
			com_colisao_id += 1
	_check("identidade sem colisão", raiz != null and com_colisao_id == 0, "com colisão=%d" % com_colisao_id)
	var placas := 0
	if mapa_node != null:
		for n in mapa_node.find_children("*", "Label3D", true, false):
			if not str(n.name).begins_with("objetivo_"):
				placas += 1
	_check("placas com o nome das áreas (4)", placas == D.PLACAS.size() and placas == 4, "n=%d" % placas)

	# objetivos A e B: letra deitada no chão, faixa da entrada na cor do time, placa com o nome exato da entrada
	var objetivos := mapa_node.find_children("objetivo_*", "", true, false)
	_check("objetivos montados (2 letras, 2 faixas, 2 placas)", objetivos.size() == 6, "n=%d" % objetivos.size())
	var sem_colisao := 0
	for n in objetivos:
		if n is CollisionObject3D or n.find_children("*", "CollisionObject3D", true, false).size() > 0:
			sem_colisao += 1
	_check("objetivos sem colisão (decoração)", sem_colisao == 0, "com colisão=%d" % sem_colisao)
	var letra_a := mapa_node.find_child("objetivo_letra_A", true, false) as Label3D
	var letra_b := mapa_node.find_child("objetivo_letra_B", true, false) as Label3D
	_check("letras A e B no chão", letra_a != null and letra_b != null and letra_a.text == "A" and letra_b.text == "B"
		and absf(letra_a.rotation_degrees.x + 90.0) < 0.1 and absf(letra_b.rotation_degrees.x + 90.0) < 0.1)
	var faixa_a := mapa_node.find_child("objetivo_entrada_A", true, false) as MultiMeshInstance3D
	var faixa_b := mapa_node.find_child("objetivo_entrada_B", true, false) as MultiMeshInstance3D
	var n_a: int = faixa_a.multimesh.instance_count if faixa_a != null else -1
	var n_b: int = faixa_b.multimesh.instance_count if faixa_b != null else -1
	_check("entrada da Base A e da Base B pintadas (células da subárea)", n_a == 15 and n_b == 18, "A=%d B=%d" % [n_a, n_b])
	var placa_a := mapa_node.find_child("objetivo_placa_A", true, false) as Label3D
	var placa_b := mapa_node.find_child("objetivo_placa_B", true, false) as Label3D
	_check("placa da entrada com o nome exato da subárea",
		placa_a != null and placa_a.text == "Base A\nEntrada Principal" and placa_b != null and placa_b.text == "Base B\nEntrada Oeste")
	# marcas no minimapa: letra e cor de cada base, na ordem das bases
	var marcas: Array = mapa.marcas_radar()
	_check("minimapa recebe as letras A e B nas bases",
		marcas.size() == 2 and marcas[0]["letra"] == "A" and marcas[1]["letra"] == "B"
		and (marcas[0]["pos"] as Vector3).distance_to(D.BASES[0]) < 0.1)
	# PING no mapa real: a HUD do jogo escolhe DEFENDER e Base A (marca no centro da base); depois CUIDADO e 'Onde estou'
	var hud: Hud = null
	for n in mapa.find_children("*", "Hud", true, false):
		hud = n
	if hud != null:
		jog.global_position = D.BASES[0] + Vector3(0.0, 0.5, 0.0)     # o jogador está numa área com nome
		var tela := hud.get_viewport_rect().size
		var rects: Dictionary = hud._ping_rects(tela)
		hud._press(91, hud._center("ping", tela), tela)
		hud._release(91)
		hud._press(92, (rects["tipos"][1] as Rect2).get_center(), tela)
		hud._release(92)
		hud._press(93, (rects["regioes"][1] as Rect2).get_center(), tela)
		hud._release(93)
		var ativas: Array = hud._tatica.ativas(Time.get_ticks_msec() / 1000.0)
		_check("PING no mapa: DEFENDER em Base A cai no centro da base",
			ativas.size() == 1 and ativas[0]["tipo"] == "DEFENDER" and ativas[0]["regiao"] == "Base A"
			and (ativas[0]["pos"] as Vector3).distance_to(D.BASES[0]) < 0.1, "marcas=%d" % ativas.size())
		hud._press(94, hud._center("ping", tela), tela)
		hud._release(94)
		hud._press(95, (rects["tipos"][2] as Rect2).get_center(), tela)
		hud._release(95)
		hud._press(96, (rects["regioes"][0] as Rect2).get_center(), tela)
		hud._release(96)
		ativas = hud._tatica.ativas(Time.get_ticks_msec() / 1000.0)
		var lugar_do_jogador: String = mapa.nome_do_lugar(jog.global_position)
		_check("PING no mapa: 'Onde estou' usa o nome do lugar do jogador",
			ativas.size() == 2 and ativas[1]["tipo"] == "CUIDADO" and ativas[1]["regiao"] == lugar_do_jogador
			and lugar_do_jogador != "", "lugar=%s" % lugar_do_jogador)

	# arsenal dentro da Base A
	var estante := mapa.find_child("Prateleira", false, false) as Node3D
	_check("arsenal dentro da Base A", estante != null and mapa.nome_do_lugar(estante.global_position).begins_with("Base A"),
		"em='%s'" % (mapa.nome_do_lugar(estante.global_position) if estante != null else "-"))

	# equipes do 8x8: sete companheiros (grupo allies, conhecem o jogador, parados) e oito inimigos parados (grupo targets)
	var companheiros := mapa.get_tree().get_nodes_in_group("allies")
	_check("sete companheiros de equipe", companheiros.size() == 7, "n=%d" % companheiros.size())
	_check("companheiros vinculados ao jogador e parados",
		companheiros.size() > 0 and (companheiros[0] as Ally).player == jog and (companheiros[0] as Ally).parado)
	var inimigos := 0
	for n in mapa.get_tree().get_nodes_in_group("targets"):
		if n is Dummy:
			inimigos += 1
	_check("oito inimigos parados (targets)", inimigos == 8, "n=%d" % inimigos)

	# renascimento: a lista de renascer tem as duas bases; quem cai sem vida volta à base mais perto
	_check("dois pontos de renascer (as duas bases)", jog.renascimentos.size() == 2, "n=%d" % jog.renascimentos.size())
	jog._onde_caiu = Vector3(35.0, 0.0, -25.0)
	_check("caiu perto da Base B: renasce na Base B", jog._ponto_de_renascer().distance_to(D.BASES[1]) < 0.1)
	jog._onde_caiu = Vector3(-30.0, 0.0, 25.0)
	_check("caiu perto da Base A: renasce na Base A", jog._ponto_de_renascer().distance_to(D.BASES[0]) < 0.1)

	# quem cai para fora do mapa volta à Base A
	jog.global_position = Vector3(0.0, -20.0, 0.0)
	jog.velocity = Vector3.ZERO
	for i in 180:
		await physics_frame
	_check("quem cai fora do mapa volta à Base A", jog.is_on_floor() and jog.global_position.distance_to(D.BASES[0]) < 2.0,
		"pos=%s" % str(jog.global_position))

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)


func _acha(no: Node, nome: String) -> MeshInstance3D:
	for n in no.find_children("*", "MeshInstance3D", true, false):
		if n.name == nome:
			return n
	return null
