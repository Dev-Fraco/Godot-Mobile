extends SceneTree
## Teste (headless, Dust2): um tiro que acerta um adversário conta a qualquer distância que ele esteja à vista:
## registra o acerto, mostra o número de dano e tira vida do alvo. Mede a 20, 50, 70 e 82 m (a LOD do mapa desliga o
## processamento a partir de 60 m, então é ali que o dano tinha que continuar aparecendo).
## Rodar: godot --headless --path . -s res://tests/dano_longe_test.gd

const DISTANCIAS := [20.0, 50.0, 70.0, 82.0]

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
		await process_frame


func _run() -> void:
	await process_frame
	var mapa: Node = load("res://scenes/dust2.tscn").instantiate()
	root.add_child(mapa)
	await _quadros(5)
	var jog: Player = null
	var alvo: Target = null
	for c in mapa.find_children("*", "", true, false):
		if c is Player:
			jog = c
		if c is Target and (alvo == null or (c as Node3D).global_position.distance_to(Vector3(36, 0, -26)) < (alvo.global_position.distance_to(Vector3(36, 0, -26)))):
			alvo = c
	if jog == null or alvo == null:
		print("FALHA cena sem jogador ou alvo")
		quit(1)
		return
	await _quadros(30)

	var popups := [0]
	jog.damage_popup.connect(func(_p: Vector2, _t: String, _h: bool) -> void: popups[0] += 1)

	for d in DISTANCIAS:
		jog.global_position = Vector3(36.0 - d, 0.0, -26.0)
		jog.velocity = Vector3.ZERO
		jog.cam_rig.yaw = -PI * 0.5
		jog.cam_rig.pitch = 0.0
		await _quadros(40)
		# o alvo vai para a altura e a linha de mira da câmera (o ombro fica ~0,5 m fora do eixo do jogador)
		var cam := jog.cam_rig.camera
		alvo.global_position = Vector3(36.0, cam.global_position.y - 1.2, cam.global_position.z)
		await _quadros(3)
		print("mira: câmera a %.1f m do alvo; process_mode=%d" % [36.0 - cam.global_position.x, alvo.process_mode])
		var qd := PhysicsRayQueryParameters3D.create(cam.global_position, Vector3(36.0, cam.global_position.y, cam.global_position.z), 1 | 4 | 8 | 16)
		qd.exclude = [jog.get_rid()]
		var hd: Dictionary = root.get_world_3d().direct_space_state.intersect_ray(qd)
		print("  raio ate o alvo bateu em: %s" % str(hd.get("collider", null)))
		var acertos_antes := alvo.hits_taken
		var vida_antes := alvo.hp
		popups[0] = 0
		jog._disparar()
		await _quadros(2)
		_check("a %d m: o tiro acerta o adversário" % int(d), alvo.hits_taken > acertos_antes,
			"acertos %d -> %d" % [acertos_antes, alvo.hits_taken])
		_check("a %d m: o número de dano aparece" % int(d), popups[0] > 0, "popups %d" % popups[0])
		_check("a %d m: a vida do adversário cai" % int(d), alvo.hp < vida_antes,
			"vida %.0f -> %.0f" % [vida_antes, alvo.hp])

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
