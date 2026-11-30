extends Node3D
## Campo de treino: chão, muros, cobertura, alvos parados e em patrulha, jogador e HUD.

const PLAYER_SCENE := preload("res://scenes/player.tscn")


func _ready() -> void:
	_build_environment()
	_build_field()
	var player := PLAYER_SCENE.instantiate() as Player
	add_child(player)
	player.global_position = Vector3(0.0, 0.0, 12.0)
	for e in get_tree().get_nodes_in_group("enemies"):
		(e as Enemy).player = player
	var ally := Ally.new()
	add_child(ally)
	ally.global_position = player.global_position + Ally.FOLLOW_OFFSET
	ally.bind(player)
	var layer := CanvasLayer.new()
	add_child(layer)
	var hud := Hud.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	hud.bind(player)
	hud.set_squad([ally])
	hud.config_requested.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/settings.tscn"))
	var st := get_node("/root/Settings")
	if st.open_hud_edit:
		st.open_hud_edit = false
		hud.set_edit(true)


func _build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.7, 0.85)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.65, 0.65, 0.68)
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, 30.0, 0.0)
	sun.shadow_enabled = get_node("/root/Settings").shadows_on
	add_child(sun)


func _build_field() -> void:
	make_box(Vector3(80, 0.2, 80), Vector3(0, -0.1, 0), Color(0.3, 0.36, 0.28), 1)
	make_box(Vector3(80, 4, 1), Vector3(0, 2, -40), Color(0.45, 0.45, 0.42), 1)
	make_box(Vector3(80, 4, 1), Vector3(0, 2, 40), Color(0.45, 0.45, 0.42), 1)
	make_box(Vector3(1, 4, 80), Vector3(-40, 2, 0), Color(0.45, 0.45, 0.42), 1)
	make_box(Vector3(1, 4, 80), Vector3(40, 2, 0), Color(0.45, 0.45, 0.42), 1)
	# coberturas
	make_box(Vector3(2.4, 1.2, 0.7), Vector3(-6, 0.6, 2), Color(0.36, 0.27, 0.18), 1)
	make_box(Vector3(2.4, 1.2, 0.7), Vector3(6, 0.6, 0), Color(0.36, 0.27, 0.18), 1)
	make_box(Vector3(0.7, 1.2, 2.4), Vector3(0, 0.6, -8), Color(0.36, 0.27, 0.18), 1)
	make_box(Vector3(3.0, 1.2, 0.7), Vector3(-4, 0.6, -18), Color(0.36, 0.27, 0.18), 1)
	# alvos parados
	for i in 5:
		var t := Target.new()
		t.position = Vector3(-12.0 + i * 6.0, 0.0, -24.0)
		add_child(t)
	# alvos em patrulha (cabeça e torso separados, como os parados)
	var moving := Target.new()
	add_child(moving)
	moving.set_patrol(Vector3(-14, 0, -34), Vector3(14, 0, -34), 3.0)
	var runner := Target.new()
	add_child(runner)
	runner.set_patrol(Vector3(-22, 0, -14), Vector3(22, 0, -14), 6.0)
	# inimigos que revidam (ainda sem vincular ao jogador: isso é feito depois que o jogador existe)
	for x in [-16.0, 16.0]:
		var e := Enemy.new()
		e.position = Vector3(x, 0, -20)
		add_child(e)
	# equipamentos no chão (capacete e colete), perto do início
	_place_pickup("helmet", 2, Vector3(-8, 0, 6))
	_place_pickup("vest", 2, Vector3(8, 0, 6))
	_place_pickup("helmet", 3, Vector3(-3, 0, -4))


func _place_pickup(kind: String, level: int, pos: Vector3) -> void:
	var p := ArmorPickup.new()
	p.kind = kind
	p.level = level
	p.position = pos
	add_child(p)


func make_box(size: Vector3, pos: Vector3, color: Color, layer: int) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = layer
	sb.position = pos
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	sb.add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mesh.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material_override = mat
	sb.add_child(mesh)
	add_child(sb)
	return sb
