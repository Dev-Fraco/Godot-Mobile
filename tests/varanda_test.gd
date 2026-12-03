extends SceneTree
## Teste (headless): as duas varandas de 7 m do Dust2. Cada uma tem uma rampa perto da base (sobe 7 m em 14 m) e
## paredes altas nas bordas. Mede: quem anda pela rampa chega em cima (7 m); em cima, a parede da borda segura quem
## anda para fora (ninguém cai); por baixo da laje dá para passar; a varanda B é a A girada 180 graus.
## Rodar: godot --headless --path . -s res://tests/varanda_test.gd

const ALTURA_VARANDA := 7.0

var _failed := 0


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _quadros(n: int) -> void:
	for i in n:
		await physics_frame


## Anda com o analógico (yaw 0: y positivo = norte, -z) a partir de inicio até chegar em cima ou acabar o tempo.
func _anda(jog: Player, inicio: Vector3, mover: Vector2, quadros: int) -> Dictionary:
	jog.global_position = inicio
	jog.velocity = Vector3.ZERO
	jog.cam_rig.yaw = 0.0
	jog.move_vec = mover
	var menor_x := 1e9
	var maior_x := -1e9
	var menor_z := 1e9
	var maior_z := -1e9
	var menor_y := 1e9
	var maior_y := -1e9
	for i in quadros:
		await physics_frame
		var p := jog.global_position
		menor_x = minf(menor_x, p.x)
		maior_x = maxf(maior_x, p.x)
		menor_z = minf(menor_z, p.z)
		maior_z = maxf(maior_z, p.z)
		menor_y = minf(menor_y, p.y)
		maior_y = maxf(maior_y, p.y)
	jog.move_vec = Vector2.ZERO
	return {"x": jog.global_position.x, "y": jog.global_position.y, "z": jog.global_position.z,
		"menor_x": menor_x, "maior_x": maior_x, "menor_z": menor_z, "maior_z": maior_z,
		"menor_y": menor_y, "maior_y": maior_y, "no_chao": jog.is_on_floor()}


func _run() -> void:
	await process_frame
	var mapa: Node = load("res://scenes/dust2.tscn").instantiate()
	root.add_child(mapa)
	await _quadros(5)
	var jog: Player = null
	for c in mapa.find_children("*", "", true, false):
		if c is Player:
			jog = c
	if jog == null:
		print("FALHA sem jogador")
		quit(1)
		return
	await _quadros(30)

	# 1) em cima de cada varanda o jogador fica de pé no piso (7 m); deixa cair de 0,6 m para pousar
	for ponto in [["varanda A", Vector3(-41.0, ALTURA_VARANDA + 0.6, -3.0)], ["varanda B", Vector3(41.0, ALTURA_VARANDA + 0.6, 3.0)]]:
		jog.global_position = ponto[1]
		jog.velocity = Vector3.ZERO
		await _quadros(60)
		_check("de pé em cima: %s (7 m)" % ponto[0], jog.is_on_floor() and absf(jog.global_position.y - ALTURA_VARANDA) < 0.15,
			"y=%.2f" % jog.global_position.y)

	# 2) subir a rampa A (perto da Base A) até a varanda
	var subida_a := await _anda(jog, Vector3(-40.0, 0.1, 30.0), Vector2(0.0, 1.0), 1500)
	_check("rampa A: sobe até a varanda (7 m)", subida_a["maior_y"] >= ALTURA_VARANDA - 0.15 and subida_a["no_chao"],
		"y final %.2f, maior y %.2f, x %.1f, z %.1f" % [subida_a["y"], subida_a["maior_y"], subida_a["x"], subida_a["z"]])
	_check("rampa A: chega em cima dentro da varanda", subida_a["z"] > -14.0 and subida_a["z"] < 8.0
		and subida_a["x"] > -48.0 and subida_a["x"] < -34.0, "x %.1f, z %.1f" % [subida_a["x"], subida_a["z"]])

	# 3) em cima da varanda A, andar para a borda leste e para o norte não deixa cair
	jog.global_position = Vector3(-41.0, ALTURA_VARANDA + 0.1, -3.0)
	jog.velocity = Vector3.ZERO
	await _quadros(30)
	var leste := await _anda(jog, Vector3(-41.0, ALTURA_VARANDA + 0.1, -10.0), Vector2(1.0, 0.0), 240)
	_check("varanda A: a parede leste segura quem anda para a borda", leste["maior_x"] <= -34.0 and leste["menor_y"] >= ALTURA_VARANDA - 0.2,
		"maior x %.2f, menor y %.2f" % [leste["maior_x"], leste["menor_y"]])
	var norte := await _anda(jog, Vector3(-41.0, ALTURA_VARANDA + 0.1, -3.0), Vector2(0.0, 1.0), 240)
	_check("varanda A: a parede norte segura quem anda para a borda", norte["menor_z"] > -14.0 and norte["menor_y"] >= ALTURA_VARANDA - 0.2,
		"menor z %.2f, menor y %.2f" % [norte["menor_z"], norte["menor_y"]])

	# 4) por baixo da varanda A dá para passar (a laje e os pilares não bloqueiam o chão)
	var embaixo := await _anda(jog, Vector3(-41.0, 0.1, 2.0), Vector2(0.0, 1.0), 300)
	_check("por baixo da varanda A dá para passar", embaixo["z"] < -10.0 and embaixo["maior_y"] < 0.3,
		"z final %.2f, maior y %.2f" % [embaixo["z"], embaixo["maior_y"]])

	# 5) subir a rampa B (perto da Base B): a varanda B é a A girada 180 graus
	var subida_b := await _anda(jog, Vector3(40.0, 0.1, -30.0), Vector2(0.0, -1.0), 1500)
	_check("rampa B: sobe até a varanda (7 m)", subida_b["maior_y"] >= ALTURA_VARANDA - 0.15 and subida_b["no_chao"],
		"y final %.2f, maior y %.2f, x %.1f, z %.1f" % [subida_b["y"], subida_b["maior_y"], subida_b["x"], subida_b["z"]])
	_check("rampa B: chega em cima dentro da varanda", subida_b["z"] > -8.0 and subida_b["z"] < 14.0
		and subida_b["x"] > 34.0 and subida_b["x"] < 48.0, "x %.1f, z %.1f" % [subida_b["x"], subida_b["z"]])

	# 6) a ponte liga as duas varandas: andar da varanda A até a B pelo centro, sem cair (7 m o tempo todo)
	var ponte := await _anda(jog, Vector3(-40.0, ALTURA_VARANDA + 0.1, 0.0), Vector2(1.0, 0.0), 3000)
	_check("ponte: liga a varanda A à varanda B sem cair", ponte["x"] > 36.0 and ponte["menor_y"] >= ALTURA_VARANDA - 0.2,
		"x final %.1f, menor y %.2f" % [ponte["x"], ponte["menor_y"]])

	# 7) a borda da ponte tem parede: andar para a lateral não deixa passar nem cair
	var borda := await _anda(jog, Vector3(-12.0, ALTURA_VARANDA + 0.1, 0.0), Vector2(0.0, -1.0), 240)
	_check("ponte: a parede da borda segura quem anda para a lateral", borda["maior_z"] < 3.95 and borda["menor_y"] >= ALTURA_VARANDA - 0.2,
		"maior z %.2f, menor y %.2f" % [borda["maior_z"], borda["menor_y"]])

	# 8) nichos e sala de emboscada da ponte (como os do túnel): dá para entrar e ficar em cima do piso
	var nicho := await _anda(jog, Vector3(6.0, ALTURA_VARANDA + 0.1, 0.0), Vector2(0.0, -1.0), 240)
	_check("ponte: o nicho deixa entrar", nicho["maior_z"] > 4.5 and nicho["menor_y"] >= ALTURA_VARANDA - 0.2,
		"maior z %.2f, menor y %.2f" % [nicho["maior_z"], nicho["menor_y"]])
	var sala := await _anda(jog, Vector3(0.0, ALTURA_VARANDA + 0.1, 0.0), Vector2(0.0, -1.0), 240)
	_check("ponte: a sala de emboscada deixa entrar", sala["maior_z"] > 6.5 and sala["menor_y"] >= ALTURA_VARANDA - 0.2,
		"maior z %.2f, menor y %.2f" % [sala["maior_z"], sala["menor_y"]])

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
