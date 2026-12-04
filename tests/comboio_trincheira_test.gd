extends SceneTree
## Teste (headless) das trincheiras e do botão DRONE a pé: duas trincheiras por base, cada uma com abertura e suporte de
## drone; o anel bloqueia o rádio enquanto o drone está baixo e deixa passar acima da borda; o botão DRONE decola na hora,
## a pé, com a visão do drone no lugar do HUD; VOLTAR devolve o HUD a pé com o drone no ar; e, dentro de uma trincheira,
## o drone nasce no suporte. Rodar: godot --headless --path . -s res://tests/comboio_trincheira_test.gd

var _failed := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _quadros(n: int) -> void:
	for i in n:
		await physics_frame


func _drones_na_cena(jogo: ComboioJogo) -> int:
	var n := 0
	for filho in jogo.get_children():
		if filho is ComboioDrone:
			n += 1
	return n


## Verdadeiro se o raio entre os dois pontos não bate em nenhuma parede ou no piso do mundo.
func _raio_sem_obstaculo(origem: Vector3, destino: Vector3) -> bool:
	var consulta := PhysicsRayQueryParameters3D.create(origem, destino)
	consulta.collision_mask = 1
	return get_root().get_world_3d().direct_space_state.intersect_ray(consulta).is_empty()


func _run() -> void:
	await process_frame
	var jogo := ComboioJogo.new()
	root.add_child(jogo)
	await _quadros(3)

	# ---- trincheiras no mapa
	var tr: Array[ComboioTrincheira] = []
	for t in jogo.cenario.trincheiras.get_children():
		if t is ComboioTrincheira:
			tr.append(t)
	_check("há quatro trincheiras", tr.size() == 4, str(tr.size()))
	var perto_a := 0
	var perto_b := 0
	for t in tr:
		var xz := Vector2(t.global_position.x, t.global_position.z)
		if xz.distance_to(ComboioTerrenoGerador.BASE_A) < 45.0:
			perto_a += 1
		if xz.distance_to(ComboioTerrenoGerador.BASE_B) < 45.0:
			perto_b += 1
	_check("duas trincheiras perto de cada base", perto_a == 2 and perto_b == 2, "A %d, B %d" % [perto_a, perto_b])
	var com_suporte := true
	var suporte_dentro := true
	var fora_nao_contem := true
	for t in tr:
		if not t.has_node("suporte"):
			com_suporte = false
			continue
		if not t.contem(t.get_node("suporte").global_position):
			suporte_dentro = false
		if t.contem(t.global_position + Vector3(ComboioTrincheira.RAIO_INTERNO + 1.0, 0.0, 0.0)):
			fora_nao_contem = false
	_check("cada trincheira tem o suporte de drone", com_suporte)
	_check("o suporte fica dentro do anel", suporte_dentro)
	_check("o ponto fora do anel não conta como dentro", fora_nao_contem)

	if tr.is_empty():
		print("FALHAS: %d" % _failed)
		quit(1)
		return

	# abertura: a entrada deixa passar, e o lado oposto é parede
	var t0 := tr[0]
	var ang := t0.angulo_entrada
	var entrada := Vector3(cos(ang), 0.0, sin(ang))
	var centro := t0.global_position + Vector3.UP * 1.0
	var aberta := _raio_sem_obstaculo(centro, centro + entrada * (ComboioTrincheira.RAIO_INTERNO + 1.2))
	var fechada := not _raio_sem_obstaculo(centro, centro - entrada * (ComboioTrincheira.RAIO_INTERNO + 1.2))
	_check("a abertura deixa passar pela entrada", aberta)
	_check("o lado oposto à entrada é parede", fechada)

	# rádio: o anel bloqueia o controle enquanto o drone está baixo, e deixa passar acima da borda
	var dr := ComboioDrone.new()
	dr.construir()
	root.add_child(dr)
	var lado_oposto := -entrada
	dr.global_position = t0.global_position + lado_oposto * 6.0 + Vector3.UP * 1.2
	await _quadros(2)
	dr.atualizar_radio(t0.global_position + Vector3.UP * 1.5, 1.0 / 60.0)
	var baixo := dr.obstruido
	dr.global_position = t0.global_position + lado_oposto * 6.0 + Vector3.UP * 3.5
	await _quadros(2)
	dr.atualizar_radio(t0.global_position + Vector3.UP * 1.5, 1.0 / 60.0)
	var alto := dr.obstruido
	_check("a parede do anel bloqueia o rádio com o drone baixo", baixo)
	_check("acima da borda o rádio passa", not alto)
	dr.queue_free()
	await _quadros(1)

	# ---- botão DRONE a pé
	_check("a pé: aparece o botão DRONE", jogo.hud_pe._button_visible("drone"))
	_check("a pé: o painel do drone começa escondido", not jogo.hud_carro.visible)
	jogo._botao_a_pe("drone", true)
	await _quadros(2)
	_check("DRONE a pé decola na hora e abre a visão do drone", jogo.drone != null and jogo.modo == ComboioHud.Modo.DRONE)
	_check("a visão do drone entra no lugar do HUD a pé", not jogo.hud_pe.visible and jogo.hud_carro.visible)
	_check("o personagem fica parado com o drone no ar", jogo.player.process_mode == Node.PROCESS_MODE_DISABLED)
	var sobre := jogo.player.global_position + Vector3.UP * ComboioJogo.ALTURA_DRONE
	_check("o drone nasce sobre o personagem (fora de trincheira)",
		jogo.drone != null and jogo.drone.global_position.distance_to(sobre) < 1.0,
		"%s" % str(jogo.drone.global_position if jogo.drone != null else Vector3.ZERO))
	_check("só um drone na cena", _drones_na_cena(jogo) == 1, str(_drones_na_cena(jogo)))

	# VOLTAR a pé: volta ao HUD a pé, e o drone segue no ar
	jogo.pressionar_acao("voltar")
	await _quadros(1)
	_check("VOLTAR a pé devolve o HUD a pé", jogo.hud_pe.visible and not jogo.hud_carro.visible and jogo.modo != ComboioHud.Modo.DRONE)
	_check("o personagem anda de novo", jogo.player.process_mode == Node.PROCESS_MODE_INHERIT)
	_check("o drone segue no ar sem controle de visão", jogo.drone != null and is_instance_valid(jogo.drone) and jogo.drone.tem_controle())

	# DRONE de novo: abre a visão do drone que já voa, sem criar outro
	jogo._botao_a_pe("drone", true)
	await _quadros(1)
	_check("DRONE de novo abre a visão do drone que já voa", jogo.modo == ComboioHud.Modo.DRONE)
	_check("DRONE de novo não cria outro drone", _drones_na_cena(jogo) == 1, str(_drones_na_cena(jogo)))
	jogo.pressionar_acao("voltar")
	await _quadros(1)

	# ---- dentro de uma trincheira: o drone nasce no suporte de esconderijo
	jogo._soltar_drone()
	await _quadros(2)
	jogo.player.global_position = t0.global_position + Vector3(0.6, 0.0, 0.0)
	await _quadros(3)
	_check("o personagem está dentro da trincheira", t0.contem(jogo.player.global_position))
	jogo._botao_a_pe("drone", true)
	await _quadros(2)
	var esperado := t0.ponto_de_lancamento()
	_check("dentro da trincheira o drone nasce no suporte de esconderijo",
		jogo.drone != null and jogo.drone.global_position.distance_to(esperado) < 0.5,
		"%s, esperado %s" % [str(jogo.drone.global_position if jogo.drone != null else Vector3.ZERO), str(esperado)])
	_check("e o drone nasce dentro do anel", jogo.drone != null and t0.contem(jogo.drone.global_position))

	jogo.queue_free()
	await _quadros(1)
	print("")
	if _failed == 0:
		print("TODOS OS TESTES PASSARAM")
	else:
		print("FALHAS: %d" % _failed)
	quit(1 if _failed > 0 else 0)
