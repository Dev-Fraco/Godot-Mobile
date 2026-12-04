extends SceneTree
## Teste (headless) do drone FPV com o modelo CC0 e do vídeo analógico: seis hélices separadas que giram (vizinhas em
## sentidos opostos), as duas da frente dentro do quadro da câmera em primeira pessoa, parâmetros do shader, zona de
## interferência no sinal, pulso de choque e distância no controle. Rodar:
## godot --headless --path . -s res://tests/comboio_fpv_test.gd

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


## Verdadeiro se o ponto (no mundo) cai dentro do quadro da câmera, para a proporção de tela dada (largura / altura).
func _no_quadro(cam: Camera3D, ponto: Vector3, proporcao: float) -> bool:
	var p := cam.global_transform.affine_inverse() * ponto
	if p.z >= -0.001:
		return false
	var tan_v := tan(deg_to_rad(cam.fov * 0.5))
	return absf(p.x) / -p.z <= tan_v * proporcao and absf(p.y) / -p.z <= tan_v


## Todos os valores estão dentro das faixas declaradas no shader, e não sobra nem falta parâmetro.
func _faixa_ok(valores: Dictionary) -> bool:
	var faixas := {
		"desfoque": [0.0, 3.0], "barril": [0.0, 0.4], "vinheta": [0.0, 1.0], "contraste": [0.5, 2.0],
		"saturacao": [0.0, 1.0], "pb": [0.0, 1.0], "ruido": [0.0, 1.0], "scan": [0.0, 1.0],
		"falha_p": [0.0, 1.0], "tremor": [0.0, 1.0], "tom": [0.0, 1.0],
	}
	for chave in faixas:
		if not valores.has(chave):
			return false
		var v: float = valores[chave]
		if v < faixas[chave][0] or v > faixas[chave][1]:
			return false
	return valores.size() == faixas.size()


func _run() -> void:
	await process_frame
	# ---- modelo e hélices
	_check("modelo do drone carrega", load(ComboioDrone.MODELO) is PackedScene)
	var d := ComboioDrone.new()
	d.construir()
	root.add_child(d)
	d.position = Vector3(0.0, 20.0, 0.0)
	await _quadros(2)
	var hs := d.helices()
	_check("seis hélices separadas", hs.size() == 6, str(hs.size()))
	var nomes := []
	for h in hs:
		nomes.append(String(h.name))
	_check("hélices em ordem de nome (helice_0 a helice_5)",
		nomes == ["helice_0", "helice_1", "helice_2", "helice_3", "helice_4", "helice_5"], str(nomes))
	# as duas da frente: motores a 60° do nariz, à frente do centro do corpo e afastados do eixo
	var frente: Array[Node3D] = []
	for h in hs:
		var local := d.to_local(h.global_position)
		if local.z < -0.08 and absf(local.x) > 0.12:
			frente.append(h)
	_check("duas hélices da frente (motores a 60° do nariz)", frente.size() == 2, str(frente.size()))

	# ---- câmera em primeira pessoa: fica embaixo do corpo, então as duas da frente aparecem em cima, nos cantos
	var cam := d.camera
	var no_16_9 := true
	var no_celular := true
	var nos_cantos := true
	for h in frente:
		var ponto := h.global_position
		var p := cam.to_local(ponto)
		if not (_no_quadro(cam, ponto, 16.0 / 9.0) and p.y > 0.0):
			no_16_9 = false
		if not _no_quadro(cam, ponto, 2340.0 / 1080.0):
			no_celular = false
		var tan_h := tan(deg_to_rad(cam.fov * 0.5)) * 16.0 / 9.0
		if absf(p.x) / -p.z < 0.4 * tan_h:
			nos_cantos = false
	_check("as duas hélices da frente aparecem no quadro, em cima (16:9)", no_16_9)
	_check("as duas hélices da frente aparecem no quadro (celular, 2340x1080)", no_celular)
	_check("as hélices da frente ficam nos cantos, e não no centro", nos_cantos)
	_check("câmera fica no drone (acompanha o giro e a inclinação)", cam.get_parent() == d)

	# ---- hélices giram: sentido alternado entre vizinhas
	var antes := []
	for h in hs:
		antes.append(h.rotation.y)
	d.girar_helices(0.01)
	var g0 := wrapf(hs[0].rotation.y - antes[0], -PI, PI)
	var g1 := wrapf(hs[1].rotation.y - antes[1], -PI, PI)
	_check("hélice 0 gira no sentido positivo (marcha lenta)", absf(g0 - 0.425) < 0.01, str(g0))
	_check("hélice 1 gira no sentido contrário", absf(g1 + 0.425) < 0.01, str(g1))
	d.queue_free()
	await _quadros(1)

	# ---- sinal com zona de interferência
	var r := ComboioDrone.new()
	r.construir()
	root.add_child(r)
	r.global_position = Vector3(60.0, 30.0, 0.0)
	await _quadros(1)
	var origem := Vector3(0.0, 1.5, 0.0)
	r.atualizar_radio(origem, 1.0 / 60.0, 0.0)
	var limpo := r.sinal
	r.atualizar_radio(origem, 1.0 / 60.0, 1.0)
	_check("sinal limpo perto do controle", limpo > 0.99, str(limpo))
	_check("zona de interferência corta metade do sinal", absf(r.sinal - limpo * 0.5) < 0.001,
		"%f -> %f" % [limpo, r.sinal])
	_check("drone guarda a distância até o controle",
		absf(r.distancia_controle - origem.distance_to(r.global_position)) < 0.001, str(r.distancia_controle))
	r.queue_free()

	# ---- zona de interferência do mapa
	var c := ComboioCidade.CENTRO
	_check("centro da zona de interferência é o da cidade", c == Vector2(330.0, 300.0), str(c))
	_check("núcleo da zona: interferência cheia na cidade",
		ComboioVideoFpv.interferencia_em(Vector3(c.x, 0.0, c.y)) == 1.0)
	_check("zona de interferência some longe da cidade",
		ComboioVideoFpv.interferencia_em(Vector3(c.x + 200.0, 0.0, c.y)) == 0.0)
	var borda := ComboioVideoFpv.interferencia_em(Vector3(c.x + 70.0, 0.0, c.y))
	_check("borda da zona de interferência é suave", borda > 0.0 and borda < 1.0, str(borda))
	_check("distância limite do vídeo igual à do enlace", is_equal_approx(ComboioVideoFpv.DISTANCIA_LIMITE, ComboioDrone.SINAL_LIMITE_M))

	# ---- parâmetros do vídeo
	var bom := ComboioVideoFpv.parametros(1.0, 10.0, 0.0, 0.0, 1.0)
	var fraco := ComboioVideoFpv.parametros(0.0, 300.0, 1.0, 1.0, 1.0)
	var escuro := ComboioVideoFpv.parametros(1.0, 10.0, 0.0, 0.0, 0.0)
	_check("sinal bom: nítido, em cores e sem chuvisco",
		bom.pb == 0.0 and bom.falha_p == 0.0 and bom.ruido < 0.1 and bom.desfoque < 1.0 and bom.saturacao > 0.8, str(bom))
	_check("sinal zero: P&B, chuvisco total e piscada",
		fraco.pb == 1.0 and fraco.falha_p == 1.0 and fraco.ruido > 0.8, str(fraco))
	_check("pouca luz vai a P&B mesmo com sinal bom", escuro.pb == 1.0)
	var longe := ComboioVideoFpv.parametros(1.0, 300.0, 0.0, 0.0, 1.0)
	_check("chuvisco cresce com a distância", longe.ruido > bom.ruido, "%f > %f" % [longe.ruido, bom.ruido])
	var zona := ComboioVideoFpv.parametros(0.6, 10.0, 1.0, 0.0, 1.0)
	var sem_zona := ComboioVideoFpv.parametros(0.6, 10.0, 0.0, 0.0, 1.0)
	_check("zona de interferência tira cor e põe chuvisco",
		zona.saturacao < sem_zona.saturacao and zona.ruido > sem_zona.ruido)
	var choque := ComboioVideoFpv.parametros(1.0, 10.0, 0.0, 1.0, 1.0)
	_check("choque treme e chia, mesmo com sinal bom", choque.tremor > bom.tremor and choque.ruido > bom.ruido)
	var dentro := true
	for s in [0.0, 0.3, 0.7, 1.0]:
		for dist in [0.0, 320.0, 1000.0]:
			for i in [0.0, 1.0]:
				for p in [0.0, 1.0]:
					for l in [0.0, 1.0]:
						if not _faixa_ok(ComboioVideoFpv.parametros(s, dist, i, p, l)):
							dentro = false
	_check("todos os valores ficam nas faixas do shader", dentro)
	var sh := load("res://shaders/video_analogico.gdshader") as Shader
	var uniformes := []
	for u in sh.get_shader_uniform_list():
		uniformes.append(String(u["name"]))
	var faltando := []
	for chave in bom:
		if not uniformes.has(chave):
			faltando.append(chave)
	_check("o shader declara todos os parâmetros que o jogo manda", faltando.is_empty(), str(faltando))

	# alcance: sinal cheio até 2 km, metade a 2,5 km, nenhum a 3 km (o drone anda 3 km até perder o controle)
	var alcance := ComboioDrone.new()
	alcance.construir()
	root.add_child(alcance)
	alcance.global_position = Vector3(2000.0, 1.5, 0.0)
	await _quadros(1)
	alcance.atualizar_radio(origem, 1.0 / 60.0, 0.0)
	var a2000 := alcance.sinal
	alcance.global_position = Vector3(2500.0, 1.5, 0.0)
	await _quadros(1)
	alcance.atualizar_radio(origem, 1.0 / 60.0, 0.0)
	var a2500 := alcance.sinal
	alcance.global_position = Vector3(3000.0, 1.5, 0.0)
	await _quadros(1)
	alcance.atualizar_radio(origem, 1.0 / 60.0, 0.0)
	var a3000 := alcance.sinal
	_check("sinal cheio até 2 km", a2000 > 0.99, str(a2000))
	_check("a 2,5 km, metade do sinal", absf(a2500 - 0.5) < 0.01, str(a2500))
	_check("a 3 km, sem sinal", a3000 < 0.01, str(a3000))
	alcance.queue_free()
	await _quadros(1)

	# ---- pulso de choque
	var c2 := ComboioDrone.new()
	c2.construir()
	c2.registrar_impacto()
	_check("choque acende o pulso", c2.impacto == 1.0)
	c2.decair_impacto(0.2)
	_check("pulso de choque decai com o tempo", c2.impacto > 0.0 and c2.impacto < 1.0, str(c2.impacto))
	c2.decair_impacto(1.0)
	_check("pulso de choque some", c2.impacto == 0.0)
	c2.free()

	print("")
	if _failed == 0:
		print("TODOS OS TESTES PASSARAM")
	else:
		print("FALHAS: %d" % _failed)
	quit(1 if _failed > 0 else 0)
