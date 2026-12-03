extends SceneTree
## Teste (headless): o radar segue as regras de informação. Inimigo só aparece se visto (quadro da câmera com linha livre)
## ou se um companheiro tem linha livre até ele; fica marcado por 3 s depois de sair da vista; não aparece morto nem fora
## de 40 m; companheiros aparecem sempre (dentro de 40 m); quem está em outro nível aparece com o nível.
## Mundo de teste próprio (sem o mapa): o jogador é um Node3D com câmera, e há uma parede entre ele e o inimigo.
## Rodar: godot --headless --path . -s res://tests/radar_test.gd

var _failed := 0


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var mundo := Node3D.new()
	root.add_child(mundo)
	var jog := Node3D.new()
	mundo.add_child(jog)
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 1.5, 0.0)
	jog.add_child(cam)
	cam.make_current()
	var parede := _parede(mundo, Vector3(0.0, 1.5, -5.0))
	var inimigo := _inimigo(mundo, Vector3(0.0, 0.0, -10.0))
	var aliado := _aliado(mundo, Vector3(-12.0, 0.0, 80.0))   # longe: fora de 40 m e sem linha até o inimigo
	await _quadros(3)

	# 1) parede entre o jogador e o inimigo; nenhum companheiro perto: o inimigo não aparece; o companheiro longe, também não
	var radar := RadarModel.new()
	_atualiza(radar, jog, cam, 0.1)
	_check("inimigo atrás de parede não aparece", _n(radar, "inimigo") == 0, "n=%d" % _n(radar, "inimigo"))
	_check("companheiro fora de 40 m não aparece", _n(radar, "aliado") == 0)

	# 2) sem a parede, o inimigo entra no quadro com linha livre: aparece
	parede.queue_free()
	await _quadros(3)
	radar = RadarModel.new()
	_atualiza(radar, jog, cam, 0.1)
	_check("inimigo visto (quadro e linha livre) aparece", _n(radar, "inimigo") == 1, "n=%d" % _n(radar, "inimigo"))

	# 3) de volta à parede: fica marcado por 3 s no último lugar visto, depois some
	_parede(mundo, Vector3(0.0, 1.5, -5.0))
	await _quadros(3)
	for i in 20:
		_atualiza(radar, jog, cam, 0.1)
	_check("inimigo marcado 2 s depois de sair da vista", _n(radar, "inimigo") == 1)
	for i in 15:
		_atualiza(radar, jog, cam, 0.1)
	_check("inimigo some depois da memória de 3 s", _n(radar, "inimigo") == 0)

	# 4) o jogador não vê o inimigo (parede), mas um companheiro vê: a equipe compartilha e aparece
	aliado.position = Vector3(-12.0, 0.0, -4.0)
	await _quadros(3)
	radar = RadarModel.new()
	_atualiza(radar, jog, cam, 0.1)
	_check("companheiro com linha livre revela o inimigo", _n(radar, "inimigo") == 1, "n=%d" % _n(radar, "inimigo"))
	_check("companheiro perto aparece como aliado", _n(radar, "aliado") == 1)

	# 5) inimigo caído não aparece, mesmo visível
	inimigo.hp = 0.0
	radar = RadarModel.new()
	_atualiza(radar, jog, cam, 0.1)
	_check("inimigo caído não aparece", _n(radar, "inimigo") == 0)
	inimigo.queue_free()
	aliado.position = Vector3(-12.0, 0.0, 80.0)
	await _quadros(3)

	# 6) inimigo visível a mais de 40 m: não entra no radar (alcance)
	var parede_antiga := mundo.get_children().filter(func(n: Node) -> bool: return n is StaticBody3D)
	for p in parede_antiga:
		(p as Node).queue_free()
	await _quadros(3)
	var distante := _inimigo(mundo, Vector3(0.0, 0.0, -50.0))
	await _quadros(3)
	radar = RadarModel.new()
	_atualiza(radar, jog, cam, 0.1)
	_check("inimigo a mais de 40 m não entra no radar", _n(radar, "inimigo") == 0, "n=%d" % _n(radar, "inimigo"))
	distante.queue_free()
	await _quadros(3)

	# 7) companheiro atrás do jogador, fora do quadro e sem inimigo: aparece sempre
	var atras := _aliado(mundo, Vector3(0.0, 0.0, 10.0))
	await _quadros(3)
	radar = RadarModel.new()
	_atualiza(radar, jog, cam, 0.1)
	_check("companheiro fora do quadro aparece (equipe)", _n(radar, "aliado") == 1)
	atras.queue_free()
	await _quadros(3)

	# 8) níveis: companheiro no túnel aparece com o nível subterrâneo; a superfície fica em 0
	var no_tunel := _aliado(mundo, Vector3(3.0, -3.2, 0.0))
	await _quadros(3)
	radar = RadarModel.new()
	_atualiza(radar, jog, cam, 0.1)
	var nivel_do_tunel := -99
	for p in radar.pontos:
		if p["tipo"] == "aliado" and p["nivel"] == -1:
			nivel_do_tunel = -1
	_check("companheiro no túnel aparece no nível subterrâneo", nivel_do_tunel == -1)
	_check("nivel_de: superfície é 0 e subterrâneo é -1",
		RadarModel.nivel_de(Vector3(0.0, 0.0, 0.0)) == 0 and RadarModel.nivel_de(Vector3(0.0, -3.2, 0.0)) == -1)
	no_tunel.queue_free()

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)


func _atualiza(radar: RadarModel, jog: Node3D, cam: Camera3D, dt: float) -> void:
	radar.atualiza(dt, jog, cam, self, jog.get_world_3d().direct_space_state)


func _n(radar: RadarModel, tipo: String) -> int:
	var k := 0
	for p in radar.pontos:
		if p["tipo"] == tipo:
			k += 1
	return k


func _quadros(n: int) -> void:
	for i in n:
		await physics_frame


func _parede(pai: Node3D, pos: Vector3) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = 16        # muralha: mesma camada que bloqueia a visão no radar
	sb.position = pos
	var cs := CollisionShape3D.new()
	var caixa := BoxShape3D.new()
	caixa.size = Vector3(4.0, 3.0, 0.5)
	cs.shape = caixa
	sb.add_child(cs)
	pai.add_child(sb)
	return sb


func _inimigo(pai: Node3D, pos: Vector3) -> Dummy:
	var d := Dummy.new()
	d.position = pos
	pai.add_child(d)
	return d


func _aliado(pai: Node3D, pos: Vector3) -> Ally:
	var a := Ally.new()
	a.position = pos
	pai.add_child(a)
	return a
