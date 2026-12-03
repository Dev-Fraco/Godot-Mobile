extends SceneTree
## Teste de PESQUISA (não faz parte do jogo): verifica se o HTerrain (MIT, Godot 4.6) funciona no binário 4.6 em headless:
## 1) altura gerada = altura lida pelo terreno; 2) colisão real: um raio físico de cima acerta a superfície no ponto certo;
## 3) tempo de construção do terreno (medido, sem ser representativo de celular).

const RES := 257            # 2^8 + 1: resolução válida do HTerrain
const TAM := 1.0            # metros por pixel do mapa de altura (escala 1)

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _altura_esperada(x: float, z: float) -> float:
	# colinas suaves + um vale: relevo com variação real (não plano)
	return 6.0 * sin(x * 0.05) * cos(z * 0.04) + 3.0 * sin((x + z) * 0.11) - 4.0 * exp(-((x - 60.0) * (x - 60.0) + (z - 60.0) * (z - 60.0)) / 400.0)


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var t0 := Time.get_ticks_msec()
	var data := HTerrainData.new()
	data.resize(RES)
	var img: Image = data.get_image(HTerrainData.CHANNEL_HEIGHT)
	for py in RES:
		for px in RES:
			img.set_pixel(px, py, Color(_altura_esperada(px * TAM, py * TAM), 0.0, 0.0, 1.0))
	data.notify_full_change()
	var t_dados := Time.get_ticks_msec() - t0

	var terreno := HTerrain.new()
	terreno.set_collision_enabled(true)
	terreno.set_data(data)
	root.add_child(terreno)
	t0 = Time.get_ticks_msec()
	await process_frame
	await physics_frame
	var t_no := Time.get_ticks_msec() - t0
	print("tempo: preparar dados=%d ms, primeiro quadro com o terreno=%d ms" % [t_dados, t_no])

	# 1) altura lida pelo terreno bate com a função
	var erro_max := 0.0
	var amostras := 0
	for i in 200:
		var x: float = 4.37 + fmod(i * 37.3, 240.0)     # fracionário: cai entre vértices, não só nos pixels
		var z: float = 4.61 + fmod(i * 71.7, 240.0)
		var lida: float = terreno.get_data().get_interpolated_height_at(Vector3(x, 0.0, z))
		erro_max = maxf(erro_max, absf(lida - _altura_esperada(x, z)))
		amostras += 1
	_check("altura do terreno bate com a função (200 pontos)", erro_max < 0.05, "erro máximo=%.4f m" % erro_max)

	# 2) colisão: raio de cima para baixo acerta a superfície na altura gerada
	await physics_frame
	var espaco := terreno.get_world_3d().direct_space_state
	var erro_fis := 0.0
	var acertos := 0
	for i in 40:
		var x: float = 10.43 + fmod(i * 23.3, 230.0)
		var z: float = 10.77 + fmod(i * 47.9, 230.0)
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, 80.0, z), Vector3(x, -80.0, z), 1)
		var hit := espaco.intersect_ray(q)
		if not hit.is_empty():
			acertos += 1
			erro_fis = maxf(erro_fis, absf(hit.position.y - _altura_esperada(x, z)))
	_check("colisão: raio físico acerta o terreno em todos os pontos", acertos == 40, "acertos=%d/40" % acertos)
	_check("colisão: altura física bate com a altura gerada", acertos == 40 and erro_fis < 0.15,
		"erro máximo=%.3f m" % erro_fis)

	# 3) tempo de vários quadros com o terreno no mundo (estabilidade)
	var t1 := Time.get_ticks_msec()
	for i in 30:
		await process_frame
	var fps_aprox := 30.0 * 1000.0 / maxf(1.0, float(Time.get_ticks_msec() - t1))
	print("quadros: ~%.0f fps no headless (software, sem GPU: não é medida de celular)" % fps_aprox)
	_check("terreno estável por 30 quadros", is_instance_valid(terreno))

	print("---")
	print("FALHAS: %d" % _falhas if _falhas > 0 else "TODOS OS TESTES DE PESQUISA PASSARAM")
	quit(1 if _falhas > 0 else 0)
