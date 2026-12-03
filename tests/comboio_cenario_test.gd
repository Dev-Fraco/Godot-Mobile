extends SceneTree
## Teste (headless) do cenário do Comboio Fantasma: cidade plana com prédios entráveis (porta, paredes, escada e telhado),
## vegetação fora das áreas proibidas e passagem coberta com piso contínuo e teto acima.
## Rodar: godot --headless --path . -s res://tests/comboio_cenario_test.gd

const G = preload("res://scripts/comboio/terreno_gerador.gd")

var _failed := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var t0 := Time.get_ticks_msec()
	var cen := ComboioCenario.new()
	cen.construir(1234, true)
	root.add_child(cen)
	await process_frame
	await physics_frame
	var ms: int = Time.get_ticks_msec() - t0
	var ter: ComboioTerreno = cen.terreno
	var gen: ComboioTerrenoGerador = ter.gerador
	var espaco := ter.terreno.get_world_3d().direct_space_state

	# 1) cidade: plataforma plana e prédios
	_check("cidade: centro e altura da plataforma iguais ao gerador",
		ComboioCidade.CENTRO == G.CIDADE_CENTRO and ComboioCidade.ALTURA == G.ALTURA_CIDADE)
	var predios: Array = cen.cidade.predios
	_check("cidade: ao menos 8 prédios", predios.size() >= 8, "prédios=%d" % predios.size())
	var desvio := 0.0
	for i in 40:
		var ang: float = float(i) * TAU / 40.0
		for r in [0.0, 10.0, 20.0]:
			var p: Vector2 = G.CIDADE_CENTRO + Vector2(cos(ang), sin(ang)) * float(r)
			desvio = maxf(desvio, absf(ter.altura_em(p.x, p.y) - G.ALTURA_CIDADE))
	_check("cidade: plataforma plana (desvio < 0,05 m até 20 m do centro)", desvio < 0.05, "desvio=%.3f m" % desvio)

	# 2) prédios: porta, parede, escada e telhado
	var portas := 0
	var paredes := 0
	var escadas := 0
	var telhados := 0
	var ruinas := 0
	var sem_ruina := 0
	for pr in predios:
		var raiz: Node3D = pr["raiz"]
		var hw: float = pr["hw"]
		var hd: float = pr["hd"]
		var ruina: bool = pr["ruina"]
		# porta livre: um raio horizontal a 1 m do piso, atravessando a porta, não bate em nada
		var q_porta := PhysicsRayQueryParameters3D.create(
			raiz.to_global(Vector3(0.0, 1.0, -hd - 2.0)), raiz.to_global(Vector3(0.0, 1.0, -hd + 1.5)))
		if espaco.intersect_ray(q_porta).is_empty():
			portas += 1
		# parede sólida: um raio horizontal do interior para fora, pela parede da esquerda, bate nela
		var q_par := PhysicsRayQueryParameters3D.create(
			raiz.to_global(Vector3(-hw + 1.0, 1.0, 0.0)), raiz.to_global(Vector3(-hw - 0.8, 1.0, 0.0)))
		if not espaco.intersect_ray(q_par).is_empty():
			paredes += 1
		# escada: de cima, sobre o degrau 8 (topo a 1,8 m), o raio para no degrau
		var degrau_x: float = hw + 0.6
		var degrau_z: float = -hd + 8.5 * ComboioCidade.DEGRAU_PROF
		var hit_esc: Dictionary = espaco.intersect_ray(PhysicsRayQueryParameters3D.create(
			raiz.to_global(Vector3(degrau_x, 10.0, degrau_z)), raiz.to_global(Vector3(degrau_x, 0.0, degrau_z))))
		if not hit_esc.is_empty() and absf(float(hit_esc["position"].y) - (G.ALTURA_CIDADE + 9.0 * ComboioCidade.DEGRAU_ALTURA)) < 0.05:
			escadas += 1
		if ruina:
			ruinas += 1
		else:
			sem_ruina += 1
			# telhado: de cima, no centro, o raio para na laje a 3,4 m do chão
			var hit_t: Dictionary = espaco.intersect_ray(PhysicsRayQueryParameters3D.create(
				raiz.to_global(Vector3(0.0, 8.0, 0.0)), raiz.to_global(Vector3(0.0, 0.0, 0.0))))
			if not hit_t.is_empty() and absf(float(hit_t["position"].y) - (G.ALTURA_CIDADE + ComboioCidade.ALTURA_TETO)) < 0.05:
				telhados += 1
	_check("prédios: porta livre em todos (raio a 1 m do piso atravessa a porta)",
		portas == predios.size(), "%d/%d" % [portas, predios.size()])
	_check("prédios: parede da esquerda bloqueia o raio em todos",
		paredes == predios.size(), "%d/%d" % [paredes, predios.size()])
	_check("escada: o degrau 8 para o raio a 1,8 m (escada externa sobe em degraus de 0,2 m)",
		escadas == predios.size(), "%d/%d" % [escadas, predios.size()])
	_check("telhado: prédios sem ruína têm laje a 3,4 m do chão",
		telhados == sem_ruina, "%d/%d (ruínas=%d)" % [telhados, sem_ruina, ruinas])

	# 3) vegetação: quantidade, fora das áreas proibidas e apoiada no terreno
	var arv: PackedVector3Array = cen.vegetacao.posicoes_arvores
	_check("vegetação: ao menos 200 árvores", arv.size() >= 200, "árvores=%d" % arv.size())
	var invadidas := 0
	var fora_do_chao := 0
	for p in arv:
		var q := Vector2(p.x, p.z)
		var proibida: bool = q.distance_to(G.CIDADE_CENTRO) < 46.0 or q.distance_to(G.BASE_A) < 48.0 \
			or q.distance_to(G.BASE_B) < 48.0 or gen.fator_rio(p.x, p.z) > 0.05 \
			or (absf(p.z - G.TUNEL_Z) < 9.0 and p.x > 110.0 and p.x < 230.0)
		if proibida:
			invadidas += 1
		if absf(p.y - ter.altura_em(p.x, p.z)) > 0.01:
			fora_do_chao += 1
	_check("vegetação: nenhuma árvore na cidade, nas bases, no rio ou na faixa da passagem",
		invadidas == 0, "invadidas=%d" % invadidas)
	_check("vegetação: árvores apoiadas no terreno (erro < 1 cm)", fora_do_chao == 0, "fora=%d" % fora_do_chao)
	print("vegetação por tipo: " + str(cen.vegetacao.contagem))

	# 4) passagem coberta: piso contínuo, teto acima e parede sólida
	var inclinacao_max := 0.0
	var x: float = 128.0
	var anterior: float = ter.altura_em(x, G.TUNEL_Z)
	while x < 212.0:
		x += 0.5
		var h: float = ter.altura_em(x, G.TUNEL_Z)
		inclinacao_max = maxf(inclinacao_max, absf(h - anterior) / 0.5)
		anterior = h
	_check("passagem: piso sem degrau (inclinação máxima ≤ 0,6 entre x = 128 e 212)",
		inclinacao_max <= 0.6, "máxima=%.2f" % inclinacao_max)
	var altura_livre: float = G.TUNEL_TETO - G.TUNEL_PISO
	_check("passagem: altura livre de 2,5 m (acima dos 2 m de uma pessoa)", altura_livre >= 2.0, "%.1f m" % altura_livre)
	var q_passagem := PhysicsRayQueryParameters3D.create(
		Vector3(140.0, G.TUNEL_PISO + 1.2, G.TUNEL_Z), Vector3(200.0, G.TUNEL_PISO + 1.2, G.TUNEL_Z))
	_check("passagem: raio horizontal dentro do teto atravessa sem bater",
		espaco.intersect_ray(q_passagem).is_empty())
	var hit_teto: Dictionary = espaco.intersect_ray(PhysicsRayQueryParameters3D.create(
		Vector3(170.0, 20.0, G.TUNEL_Z), Vector3(170.0, 0.0, G.TUNEL_Z)))
	_check("passagem: o teto bate a 12,8 m (topo da laje)",
		not hit_teto.is_empty() and absf(float(hit_teto["position"].y) - (G.TUNEL_TETO + 0.3)) < 0.05,
		"y=%.2f" % (float(hit_teto["position"].y) if not hit_teto.is_empty() else -1.0))
	var hit_parede: Dictionary = espaco.intersect_ray(PhysicsRayQueryParameters3D.create(
		Vector3(170.0, G.TUNEL_PISO + 1.2, G.TUNEL_Z - 1.0), Vector3(170.0, G.TUNEL_PISO + 1.2, G.TUNEL_Z + 5.0)))
	_check("passagem: a parede lateral bloqueia o raio", not hit_parede.is_empty())

	print("cenário montado em %d ms (medido no headless; não é medida de celular)" % ms)
	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES DO CENÁRIO PASSARAM")
	quit(1 if _failed > 0 else 0)
