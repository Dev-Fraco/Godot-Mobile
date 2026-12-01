extends SceneTree
## Cena de teste visual (não entra no jogo): personagens idênticos a 10, 20, 40, 60, 80 e 100 m.
## Uso: godot --path . -s res://tests/visual/cena_visibilidade.gd -- --config=atual|comprimida|ortografica|adaptativa --out=<prefixo>
## Gera <prefixo>_normal.png e <prefixo>_silhueta.png (corpos em vermelho sólido) e imprime uma linha RESULT com as medições.

const DISTS := [10.0, 20.0, 40.0, 60.0, 80.0, 100.0]
## Ângulo de cada alvo em relação à câmera (graus): fixo na tela em todas as configurações; longe do jogador (que fica no centro).
const ANGLES := [-16.0, 9.0, -7.5, 13.0, -10.0, 7.5]
const JOGADOR_X := 0.0
const WALL_Z := -35.0
const WALL_H := 1.6
const BODY_H := 1.8

var _config := "atual"
var _out := "/tmp/visibilidade"
var _chars := []      # dicts: {name, root, visual, dist}
var _rig: CameraRig
var _boosts := []
var _parede := false    # muro de oclusão (só no teste de parede)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--config="):
			_config = a.trim_prefix("--config=")
		elif a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a == "--parede=1":
			_parede = true
	_run()


func _run() -> void:
	_build_world()
	_setup_camera()
	_build_characters()
	if _config == "adaptativa":
		_attach_boosts()
	await _frames(40)
	var shot_n := _out + "_normal.png"
	await _capture(shot_n)
	var normal := _measure_projection()
	_apply_silhouette()
	# o jogador (corpo largo, no centro) esconderia os alvos de 40 m em diante: na passada de medição ele some;
	# a altura dele já foi medida pela projeção e pela silhueta na captura normal.
	_chars[0]["root"].visible = false
	await _frames(3)
	var shot_s := _out + "_silhueta.png"
	await _capture(shot_s)
	var sil := _measure_silhouette(root.get_texture().get_image())
	_chars[0]["root"].visible = true
	var res := {"config": _config, "fov": _rig.camera.fov, "arm": _rig.arm_length, "ortho": _rig.camera.projection == Camera3D.PROJECTION_ORTHOGONAL,
		"vp": [get_root().size.x, get_root().size.y], "chars": []}
	for i in _chars.size():
		var c: Dictionary = _chars[i]
		var e: Dictionary = {"dist": c["dist"], "px_geom": normal[i]["px"], "px_silhueta": sil[i], "escala": c["visual"].scale.y,
			"px_hitbox": normal[i]["hitbox_px"], "oculto_parede": bool(c.get("behind_wall", false))}
		res["chars"].append(e)
	print("RESULT " + JSON.stringify(res))
	quit(0)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _capture(path: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(path)


func _build_world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.55, 0.7, 0.85)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.65, 0.65, 0.68)
	env.environment = e
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, 30.0, 0.0)
	root.add_child(sun)
	_box(Vector3(400, 0.2, 400), Vector3(0, -0.1, -50), Color(0.3, 0.36, 0.28), 1)
	if _parede:
		_box(Vector3(40, WALL_H, 0.5), Vector3(0, WALL_H * 0.5, WALL_Z), Color(0.45, 0.45, 0.42), 1)


func _box(size: Vector3, pos: Vector3, color: Color, layer: int) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = layer
	sb.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	sb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	mi.material_override = m
	sb.add_child(mi)
	root.add_child(sb)


## Personagem idêntico: boneco articulado (o mesmo do jogador) + hitbox de referência na altura real.
## O ramo 'Visual' é o único que pode ser ampliado; a hitbox fica fixa.
func _make_char(pos: Vector3, name_: String) -> Dictionary:
	var r := Node3D.new()
	r.name = name_
	r.position = pos
	root.add_child(r)
	var vis := Node3D.new()
	vis.name = "Visual"
	r.add_child(vis)
	vis.add_child(AnimCharacter.new())
	var hb := StaticBody3D.new()
	hb.name = "Hitbox"
	hb.collision_layer = 4
	hb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = BODY_H
	cs.shape = cap
	cs.position = Vector3(0, BODY_H * 0.5, 0)
	hb.add_child(cs)
	r.add_child(hb)
	return {"name": name_, "root": r, "visual": vis, "dist": pos.distance_to(Vector3(JOGADOR_X, 0, 0))}


func _build_characters() -> void:
	var arm: float = _rig.arm_length
	var shoulder := 0.55
	for i in DISTS.size():
		var d: float = DISTS[i]
		# x tal que o alvo fique no ângulo ANGLES[i] visto da câmera (que está em z = arm, deslocada pelo ombro)
		var x := shoulder + tan(deg_to_rad(ANGLES[i])) * (arm + d)
		if _config == "ortografica":
			# projeção ortográfica: a largura visível é fixa; os alvos ficam nas mesmas posições relativas, dentro do quadro
			x = tan(deg_to_rad(ANGLES[i])) * (arm + 10.0) * 0.7
		var c := _make_char(Vector3(x, 0, -d), "alvo_%dm" % int(d))
		c["dist"] = d
		c["behind_wall"] = _parede and d >= 40.0
		_chars.append(c)


func _setup_camera() -> void:
	_chars.append(_make_char(Vector3(JOGADOR_X, 0, 0), "jogador"))
	_rig = CameraRig.new()
	root.add_child(_rig)
	_rig.setup(_chars[0]["root"])
	var fov := 70.0
	var arm := EnemyVisibility.REF_ARM
	match _config:
		"comprimida":
			fov = 30.0
			arm = EnemyVisibility.compressed_arm(fov)
		"ortografica":
			fov = 70.0
			arm = EnemyVisibility.REF_ARM
		"adaptativa":
			fov = 30.0
			arm = EnemyVisibility.compressed_arm(fov)
		"comprimida20":
			fov = 20.0
			arm = EnemyVisibility.compressed_arm(fov)
	_rig.arm_length = arm
	_rig.fov_target = fov
	_rig.camera.fov = fov
	if _config == "ortografica":
		# referência: tamanho do corpo igual em qualquer distância (não é projeção de jogo)
		_rig.camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		_rig.camera.size = 2.0 * EnemyVisibility.REF_ARM * tan(deg_to_rad(EnemyVisibility.REF_FOV) * 0.5)


## Ampliação visual adaptativa: um VisualBoost por alvo (o jogador não é ampliado).
func _attach_boosts() -> void:
	for c in _chars.slice(1):
		var vb := VisualBoost.new()
		vb.visual = c["visual"]
		vb.camera = _rig.camera
		vb.body_h = BODY_H
		(c["root"] as Node3D).add_child(vb)
		_boosts.append(vb)


## Projeção geométrica: pixels da altura do corpo (topo e base) com o escalonamento atual.
func _measure_projection() -> Array:
	var out := []
	var cam := _rig.camera
	for c in _chars:
		var r: Node3D = c["root"]
		var s: float = (c["visual"] as Node3D).scale.y
		var base := cam.unproject_position(r.global_position)
		var top := cam.unproject_position(r.global_position + Vector3(0, 1.82 * s, 0))
		var hb_base := cam.unproject_position(r.global_position)
		var hb_top := cam.unproject_position(r.global_position + Vector3(0, BODY_H, 0))
		out.append({"px": absf(base.y - top.y), "hitbox_px": absf(hb_base.y - hb_top.y), "cx": base.x, "cy": base.y})
	return out


## Cada personagem recebe uma cor de silhueta própria (sem sombreamento): a medição conta só a cor dele.
const SIL_COLORS := [Color(1, 0, 0), Color(0, 1, 0), Color(0, 0, 1), Color(1, 1, 0), Color(1, 0, 1), Color(0, 1, 1), Color(1, 0.5, 0)]


func _apply_silhouette() -> void:
	for i in _chars.size():
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = SIL_COLORS[i % SIL_COLORS.size()]
		for mi in (_chars[i]["visual"] as Node3D).find_children("*", "MeshInstance3D", true, false):
			(mi as MeshInstance3D).material_override = m


## Altura visível de cada personagem: linhas com a cor dele numa janela em torno da projeção (cor única = sem contaminação).
func _measure_silhouette(img: Image) -> Array:
	var out := []
	var cam := _rig.camera
	var w := img.get_width()
	var h := img.get_height()
	for i in _chars.size():
		var c: Dictionary = _chars[i]
		var r: Node3D = c["root"]
		var s: float = (c["visual"] as Node3D).scale.y
		var cp := cam.unproject_position(r.global_position + Vector3(0, 0.9 * s, 0))
		var col: Color = SIL_COLORS[i % SIL_COLORS.size()]
		var cx := int(cp.x)
		var top := -1
		var bot := -1
		for y in range(0, h):
			var hit := false
			for x in range(maxi(0, cx - 90), mini(w, cx + 91)):
				var p := img.get_pixel(x, y)
				if absf(p.r - col.r) < 0.2 and absf(p.g - col.g) < 0.2 and absf(p.b - col.b) < 0.2:
					hit = true
					break
			if hit:
				if top < 0:
					top = y
				bot = y
		out.append(float(bot - top + 1) if top >= 0 else 0.0)
	return out
