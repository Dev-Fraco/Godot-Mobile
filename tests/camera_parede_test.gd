extends SceneTree
## Teste (headless, 8x8): a câmera de terceira pessoa não atravessa parede. Para cada célula andável com parede
## vizinha, o jogador fica ali com a câmera do lado da parede (olhando para longe dela). Depois de assentar, um raio
## do ombro da câmera até a câmera não pode achar geometria antes da própria câmera: se achar, a câmera está do outro lado.
## Rodar: godot --headless --path . -s res://tests/camera_parede_test.gd

const DADOS := preload("res://scripts/dust2_dados.gd")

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


## Quantos metros de geometria há entre o ombro da câmera e a própria câmera (0 = nenhuma). Só paredes e a grama.
func _atravessou(jog: Player) -> float:
	var rig: CameraRig = jog.cam_rig
	var piv: Vector3 = rig._arm.global_position
	var cam: Vector3 = rig.camera.global_position
	var q := PhysicsRayQueryParameters3D.create(piv, cam, 1 | 16)
	q.exclude = [jog.get_rid()]
	var hit := jog.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return 0.0
	var dentro := piv.distance_to(cam) - piv.distance_to(hit.position)
	return maxf(0.0, dentro)


## Quanto a parede corta o raio do centro do jogador até a câmera (0 = nenhuma). O centro nunca está dentro de parede,
## então qualquer corte aqui é o ombro ou a própria câmera do outro lado.
func _cruza_do_centro(jog: Player) -> float:
	var rig: CameraRig = jog.cam_rig
	var centro: Vector3 = rig.global_position
	var cam: Vector3 = rig.camera.global_position
	var q := PhysicsRayQueryParameters3D.create(centro, cam, 1 | 16)
	q.exclude = [jog.get_rid()]
	var hit := jog.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return 0.0
	return maxf(0.0, centro.distance_to(cam) - centro.distance_to(hit.position))


## Verdadeiro se o ponto está dentro de parede ou muralha (uma esfera pequena encosta em geometria).
func _em_parede(jog: Player, ponto: Vector3) -> bool:
	var forma := SphereShape3D.new()
	forma.radius = 0.05
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = forma
	q.transform = Transform3D(Basis(), ponto)
	q.collision_mask = 1 | 16
	q.exclude = [jog.get_rid()]
	return not jog.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


func _run() -> void:
	await process_frame
	var mapa: Node = load("res://scenes/dust2.tscn").instantiate()
	root.add_child(mapa)
	await _quadros(5)
	var jog: Player = null
	for c in mapa.get_children():
		if c is Player:
			jog = c
	if jog == null:
		print("FALHA sem jogador no 8x8")
		quit(1)
		return
	await _quadros(20)

	var grade: Array = DADOS.GRADE
	var dirs := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	var casos := []
	for r in grade.size():
		var linha: String = grade[r]
		for c in linha.length():
			if linha[c] == "#":
				continue
			for d in dirs:
				var rc: int = r + d.y
				var cc: int = c + d.x
				if rc < 0 or rc >= grade.size() or cc < 0 or cc >= linha.length():
					continue
				if (grade[rc] as String)[cc] == "#":
					casos.append([c, r, d])

	var batidos := 0
	var ruins := []
	var pior := 0.0
	for i in range(0, casos.size(), 2):
		var caso: Array = casos[i]
		var c: int = caso[0]
		var r: int = caso[1]
		var d: Vector2i = caso[2]
		var parede := Vector3(d.x, 0.0, d.y)
		jog.global_position = Vector3(-60.0 + 2.0 * c + 1.0, 0.3, -50.0 + 2.0 * r + 1.0)
		jog.velocity = Vector3.ZERO
		jog.cam_rig.yaw = atan2(parede.x, parede.z)     # câmera olha para longe da parede
		jog.cam_rig.pitch = 0.1
		await _quadros(12)
		var dentro := _atravessou(jog)
		batidos += 1
		if dentro > 0.01:
			ruins.append("c%d r%d parede %s: %.2f m" % [c, r, str(d), dentro])
			pior = maxf(pior, dentro)

	print("diag: %d casos (parede vizinha), %d testados" % [casos.size(), batidos])

	# andando de costas para a parede (joystick para trás), a câmera do lado da parede: conferido a cada quadro
	var ruins_mov := []
	var pior_mov := 0.0
	for i in range(0, casos.size(), 6):
		var caso: Array = casos[i]
		var c: int = caso[0]
		var r: int = caso[1]
		var d: Vector2i = caso[2]
		var parede := Vector3(d.x, 0.0, d.y)
		jog.global_position = Vector3(-60.0 + 2.0 * c + 1.0, 0.3, -50.0 + 2.0 * r + 1.0)
		jog.velocity = Vector3.ZERO
		jog.cam_rig.yaw = atan2(parede.x, parede.z)
		jog.cam_rig.pitch = 0.1
		await _quadros(8)
		jog.move_vec = Vector2(0.0, -1.0)
		var pior_caso := 0.0
		for f in 90:
			await physics_frame
			await process_frame
			pior_caso = maxf(pior_caso, _atravessou(jog))
		jog.move_vec = Vector2.ZERO
		if pior_caso > 0.01:
			ruins_mov.append("c%d r%d parede %s: %.2f m" % [c, r, str(d), pior_caso])
			pior_mov = maxf(pior_mov, pior_caso)
	_check("câmera não atravessa andando de costas para a parede", ruins_mov.is_empty(),
		"%d casos; pior %.2f m; ex.: %s" % [ruins_mov.size(), pior_mov, str(ruins_mov.slice(0, 4))])
	_check("câmera não atravessa parede parada, em nenhum caso", ruins.is_empty(),
		"%d casos; pior %.2f m; ex.: %s" % [ruins.size(), pior, str(ruins.slice(0, 4))])

	# parede do LADO: o jogador anda encostado (cápsula de 0,35 m) com a parede à direita ou à esquerda. O ombro da
	# câmera fica 0,55 m para o lado, então pode cair dentro da parede. Confere-se o ombro e a própria câmera.
	var lado_ruim := []
	var lado_casos := 0
	for i in range(0, casos.size(), 3):
		var caso: Array = casos[i]
		var c: int = caso[0]
		var r: int = caso[1]
		var d: Vector2i = caso[2]
		var w := Vector3(d.x, 0.0, d.y)
		for lado in [1.0, -1.0]:
			# direita da câmera = (cos yaw, 0, -sin yaw). Com lado 1 a parede fica à direita (= w); com -1, à esquerda.
			var direita: Vector3 = w * lado
			var yaw := atan2(-direita.z, direita.x)
			var centro := Vector3(-60.0 + 2.0 * c + 1.0, 0.3, -50.0 + 2.0 * r + 1.0)
			jog.global_position = centro + w * (1.0 - 0.37)     # faces da parede a 0,37 m do centro: cápsula encostando
			jog.velocity = Vector3.ZERO
			jog.cam_rig.yaw = yaw
			jog.cam_rig.pitch = 0.1
			await _quadros(8)
			lado_casos += 1
			var pior_lado := 0.0
			var dentro_lado := false
			jog.move_vec = Vector2(0.0, 1.0)      # anda para a frente, junto da parede
			for f in 60:
				await physics_frame
				await process_frame
				pior_lado = maxf(pior_lado, _atravessou(jog))
				var cruza := _cruza_do_centro(jog)
				if cruza > 0.05:
					dentro_lado = true
					pior_lado = maxf(pior_lado, cruza)
			jog.move_vec = Vector2.ZERO
			if pior_lado > 0.01 or dentro_lado:
				lado_ruim.append("c%d r%d parede %s lado %d: %.2f m%s" % [c, r, str(d), int(lado), pior_lado, " (ombro ou câmera dentro)" if dentro_lado else ""])
	_check("câmera não atravessa andando encostada na parede lateral", lado_ruim.is_empty(),
		"%d de %d casos; ex.: %s" % [lado_ruim.size(), lado_casos, str(lado_ruim.slice(0, 4))])

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
