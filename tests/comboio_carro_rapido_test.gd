extends SceneTree
## Teste (headless) dos carros do Comboio Fantasma: velocidade máxima com o acelerador todo, auto-desvirar (de cabeça para
## baixo e de lado, sem teleporte) e o motorista automático de bot levando o carro de uma base à outra pela estrada.
## Rodar: godot --headless --path . -s res://tests/comboio_carro_rapido_test.gd

var _failed := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _quadros(n: int) -> void:
	for i in n:
		await physics_frame


func _chao(tamanho: float) -> void:
	var chao := StaticBody3D.new()
	var f := CollisionShape3D.new()
	var caixa := BoxShape3D.new()
	caixa.size = Vector3(tamanho, 0.2, tamanho)
	f.shape = caixa
	chao.add_child(f)
	chao.position = Vector3(0.0, -0.1, 0.0)
	root.add_child(chao)


func _carro(pos: Vector3, rot: Vector3) -> ComboioVeiculo:
	var c := ComboioVeiculo.new()
	c.construir()
	c.position = pos
	c.rotation = rot
	root.add_child(c)
	return c


func _run() -> void:
	await process_frame
	_chao(2000.0)

	# ---- velocidade: o carro com o acelerador todo passa de 25 m/s (era ~18 m/s)
	var c := _carro(Vector3(0.0, 1.0, 0.0), Vector3.ZERO)
	await _quadros(240)
	c.pecas.assign(ComboioVeiculo.PECAS_OBRIGATORIAS)
	c.ligar()
	await _quadros(120)
	c.dirigir(1.0, 0.0, 0.0)
	await _quadros(1500)
	var v := c.velocidade()
	_check("acelerador todo passa de 25 m/s em 25 s (carro mais rápido)", v > 25.0, "%.2f m/s" % v)
	_check("o amortecimento linear é zero (sem freio escondido no corpo)", is_zero_approx(c.linear_damp), str(c.linear_damp))
	c.dirigir(0.0, 0.0, 0.0)
	c.queue_free()
	await _quadros(10)

	# ---- de cabeça para baixo: volta a ficar de pé sozinho, em até 6 s, sem teleporte
	var v_cima := _carro(Vector3(300.0, 3.0, 0.0), Vector3(0.0, 0.0, PI))
	var de_pe := false
	var quadros := 0
	for k in 360:
		await physics_frame
		quadros += 1
		if v_cima.global_transform.basis.y.y > 0.9 and v_cima.rodas.filter(func(r: Dictionary) -> bool: return r.contato).size() >= 3:
			de_pe = true
			break
	var t_de_pe := float(quadros) / 60.0 if de_pe else -1.0
	_check("de cabeça para baixo, volta a ficar de pé sozinho em até 6 s", de_pe and t_de_pe <= 6.0, "%.2f s" % t_de_pe)
	_check("de cabeça para baixo, desvirou com torque (não foi posto de pé direto)", v_cima.desvirou_direto == 0,
		"desvirou_direto=%d" % v_cima.desvirou_direto)
	v_cima.queue_free()
	await _quadros(10)

	# ---- de lado (90°): também desvira sozinho
	var lado := _carro(Vector3(300.0, 2.0, 40.0), Vector3(0.0, 0.0, PI * 0.5))
	var de_pe_lado := false
	for i in 360:
		await physics_frame
		if lado.global_transform.basis.y.y > 0.9:
			de_pe_lado = true
			break
	_check("de lado, desvira sozinho em até 6 s", de_pe_lado, "inclinação y=%.2f" % lado.global_transform.basis.y.y)
	lado.queue_free()
	await _quadros(10)

	# ---- motorista automático: sai da base B e chega à base A pela estrada (no mapa de teste, plano)
	var base_a := Vector2(96.0, 96.0)
	var base_b := Vector2(416.0, 416.0)
	var ini := _carro(Vector3(base_b.x, 1.0, base_b.y), Vector3(0.0, atan2(base_a.x - base_b.x, base_a.y - base_b.y), 0.0))
	await _quadros(240)
	ini.pecas.assign(ComboioVeiculo.PECAS_OBRIGATORIAS)
	ini.ligar()
	await _quadros(120)
	var motorista := ComboioMotoristaBot.new(base_b, base_a)
	var chegou := false
	var t_chegada := -1.0
	var saiu_da_pista := 0.0
	var tempo := 0.0
	for i in 3600:
		await physics_frame
		motorista.guiar(ini, 1.0 / 60.0)
		tempo += 1.0 / 60.0
		var p := Vector2(ini.global_position.x, ini.global_position.z)
		saiu_da_pista = maxf(saiu_da_pista, _distancia_a_estrada(p))
		if p.distance_to(base_a) <= ComboioPartida.RAIO_CHEGADA:
			chegou = true
			t_chegada = tempo
			break
	_check("motorista leva o carro da base B à base A (chegada em até 60 s)", chegou, "t=%.1f s, pos=(%.0f, %.0f)" % [tempo, ini.global_position.x, ini.global_position.z])
	_check("motorista fica na estrada (desvio máximo < 12 m)", saiu_da_pista < 12.0, "%.1f m" % saiu_da_pista)
	_check("motorista não tomba o carro no caminho", ini.global_transform.basis.y.y > 0.7)
	if t_chegada > 0.0:
		print("  (tempo de chegada %.1f s)" % t_chegada)
	ini.queue_free()

	print("")
	if _failed == 0:
		print("TODOS OS TESTES DE CARRO PASSARAM")
	else:
		print("FALHAS: %d" % _failed)
	quit(1 if _failed > 0 else 0)


## Distância (m, no plano) de um ponto até a estrada (polilinha de ComboioEstrada.PONTOS).
static func _distancia_a_estrada(p: Vector2) -> float:
	return ComboioEstrada.distancia(p)


func _initialize() -> void:
	_run()
