extends Node3D

var _arsenal: ArsenalPainel = null
## Campo de treino: chão, muros, cobertura, um bot parado (só recebe tiro), jogador e HUD.

const PLAYER_SCENE := preload("res://scenes/player.tscn")


func _ready() -> void:
	_build_environment()
	_build_field()
	var player := PLAYER_SCENE.instantiate() as Player
	add_child(player)
	var realce := RealceInimigos.new()
	realce.jogador = player
	add_child(realce)
	add_child(CargaFX.new())
	player.global_position = _posicao_inicial()
	var layer := CanvasLayer.new()
	add_child(layer)
	var hud := Hud.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	hud.bind(player)
	hud.set_squad([])
	hud.config_requested.connect(func() -> void:
		get_node("/root/Settings").cena_de_volta = scene_file_path
		get_tree().change_scene_to_file("res://scenes/settings.tscn"))
	player.arsenal_pedido.connect(_abrir_arsenal.bind(layer, hud, player))
	var st := get_node("/root/Settings")
	if st.open_hud_edit:
		st.open_hud_edit = false
		hud.set_edit(true)


## Arsenal sobre o HUD: o HUD para de receber toques enquanto o painel está aberto.
func _abrir_arsenal(layer: CanvasLayer, hud: Hud, player: Player) -> void:
	if _arsenal != null:
		return
	hud.set_bloqueado(true)
	_arsenal = ArsenalPainel.new()
	layer.add_child(_arsenal)
	_arsenal.montar(WeaponConfig.catalogo() + ScopeConfig.catalogo())
	_arsenal.arma_escolhida.connect(_equipar_do_arsenal.bind(player))
	_arsenal.fechado.connect(_fechar_arsenal.bind(hud))


## Item escolhido no arsenal: arma vai para a mão; mira é montada na arma da mão.
func _equipar_do_arsenal(item, player: Player) -> void:
	if item is ScopeConfig:
		player.equipar_mira(item)
	else:
		player.equipar(item)


func _fechar_arsenal(hud: Hud) -> void:
	hud.set_bloqueado(false)
	_arsenal = null


func _build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.7, 0.85)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.65, 0.65, 0.68)
	env.glow_enabled = bool(ShaderFX.cfg.get("glow_on", false))     # efeito de tela inteira: só se o perfil pede
	ShaderFX.ambiente = env
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55.0, 30.0, 0.0)
	sun.shadow_enabled = get_node("/root/Settings").shadows_on
	# sombra mais real: borda suave (desfoque) e mais clara. Sem isso, a borda fica serrilhada e preta.
	sun.shadow_blur = 3.0
	sun.shadow_opacity = 0.6
	add_child(sun)


## Onde o jogador nasce (o mapa de Dust 2 sobrescreve).
func _posicao_inicial() -> Vector3:
	return Vector3(0.0, 0.0, 12.0)


func _build_field() -> void:
	make_box(Vector3(80, 0.2, 80), Vector3(0, -0.1, 0), Color(0.3, 0.36, 0.28), 1)
	make_box(Vector3(80, 4, 1), Vector3(0, 2, -40), Color(0.45, 0.45, 0.42), 1)
	make_box(Vector3(80, 4, 1), Vector3(0, 2, 40), Color(0.45, 0.45, 0.42), 1)
	make_box(Vector3(1, 4, 80), Vector3(-40, 2, 0), Color(0.45, 0.45, 0.42), 1)
	# estante encostada na parede esquerda (fundo a 0,3 m da parede, frente voltada para o campo)
	var estante := Prateleira.new()
	estante.name = "Prateleira"
	add_child(estante)
	estante.expor(WeaponConfig.catalogo(), ScopeConfig.catalogo())
	estante.position = Vector3(-38.75, 0.0, 0.0)
	make_box(Vector3(1, 4, 80), Vector3(40, 2, 0), Color(0.45, 0.45, 0.42), 1)
	# coberturas
	make_box(Vector3(2.4, 1.2, 0.7), Vector3(-6, 0.6, 2), Color(0.36, 0.27, 0.18), 1)
	make_box(Vector3(2.4, 1.2, 0.7), Vector3(6, 0.6, 0), Color(0.36, 0.27, 0.18), 1)
	make_box(Vector3(0.7, 1.2, 2.4), Vector3(0, 0.6, -8), Color(0.36, 0.27, 0.18), 1)
	make_box(Vector3(3.0, 1.2, 0.7), Vector3(-4, 0.6, -18), Color(0.36, 0.27, 0.18), 1)
	# bot parado com o boneco do jogador: não atira, só recebe tiro
	var dummy := Dummy.new()
	dummy.position = Vector3(0, 0, -24.0)
	add_child(dummy)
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
