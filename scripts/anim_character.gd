class_name AnimCharacter
extends Node3D
## Personagem animado: modelo Superhero masculino (CC0, Quaternius) com clipes da Universal Animation Library (CC0).
## Árvore de animação em código:
##  - "stand" / "crouch": mistura por velocidade (parado, andando, correndo, sprint);
##  - "air": pulo em loop; "down": caído (nocaute);
##  - camada de mira (Blend2): só a parte de cima do corpo vai para a pose de mirar, com o filtro de ossos.

const MODEL := "res://assets/characters/superhero_male/Superhero_Male_FullBody.gltf"
const ANIM_LIB := "res://assets/animations/UAL1_Standard.glb"
const XFADE := 0.15
const UPPER_BONES := ["spine_01", "spine_02", "spine_03", "neck_01", "Head",
	"clavicle_l", "clavicle_r", "upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "hand_l", "hand_r"]

var model: Node3D
var anim_player: AnimationPlayer
var tree: AnimationTree
var _playback: AnimationNodeStateMachinePlayback
var _state := ""
var _gun: BoneAttachment3D
var _gun_holder: Node3D
var _muzzle_z := 0.0            # ponta do cano no eixo local do suporte da arma


func _ready() -> void:
	model = (load(MODEL) as PackedScene).instantiate()
	model.rotation.y = PI   # o modelo olha para +Z; o corpo do jogador olha para -Z
	add_child(model)
	anim_player = AnimationPlayer.new()
	model.add_child(anim_player)
	anim_player.add_animation_library("", _load_clips())
	_build_tree()
	tree.active = true
	_playback = tree.get("parameters/sm/playback")
	_playback.start("stand")
	_state = "stand"


## Copia todos os clipes do arquivo da biblioteca para o AnimationPlayer do modelo (mesmo esqueleto, mesma ordem de ossos).
func _load_clips() -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	var src_scene := (load(ANIM_LIB) as PackedScene).instantiate()
	var src := _find(src_scene, "AnimationPlayer") as AnimationPlayer
	if src != null:
		for n in src.get_animation_list():
			lib.add_animation(n, src.get_animation(n))
	src_scene.free()
	return lib


func _build_tree() -> void:
	var sm := AnimationNodeStateMachine.new()
	var stand := AnimationNodeBlendSpace1D.new()
	stand.add_blend_point(_clip("Idle_Loop"), 0.0)
	stand.add_blend_point(_clip("Walk_Loop"), 1.5)
	stand.add_blend_point(_clip("Jog_Fwd_Loop"), 4.0)
	stand.add_blend_point(_clip("Sprint_Loop"), 7.0)
	var crouch := AnimationNodeBlendSpace1D.new()
	crouch.add_blend_point(_clip("Crouch_Idle_Loop"), 0.0)
	crouch.add_blend_point(_clip("Crouch_Fwd_Loop"), 1.5)
	sm.add_node("stand", stand)
	sm.add_node("crouch", crouch)
	sm.add_node("air", _clip("Jump_Loop"))
	sm.add_node("down", _clip("Death01"))
	var names := ["stand", "crouch", "air", "down"]
	for a in names:
		for b in names:
			if a != b:
				var t := AnimationNodeStateMachineTransition.new()
				t.xfade_time = XFADE
				sm.add_transition(a, b, t)

	var blend := AnimationNodeBlend2.new()
	blend.filter_enabled = true
	for b in UPPER_BONES:
		blend.set_filter_path(NodePath("Armature/Skeleton3D:" + b), true)

	var root := AnimationNodeBlendTree.new()
	root.add_node("sm", sm)
	root.add_node("aim_pose", _clip("Pistol_Aim_Neutral"))
	root.add_node("aim", blend)
	root.connect_node("aim", 0, "sm")
	root.connect_node("aim", 1, "aim_pose")
	root.connect_node("output", 0, "aim")

	tree = AnimationTree.new()
	add_child(tree)
	tree.tree_root = root
	tree.anim_player = tree.get_path_to(anim_player)


## O importador do Godot tira o sufixo "_Loop" dos nomes e marca o loop sozinho: aceita os dois nomes.
func _clip(clip_name: String) -> AnimationNodeAnimation:
	var n := AnimationNodeAnimation.new()
	n.animation = clip_name if anim_player.has_animation(clip_name) else clip_name.replace("_Loop", "")
	return n


## Atualiza a pose a cada quadro. speed em m/s (velocidade horizontal), aiming 0..1 (camada de mira).
func update(speed: float, airborne: bool, crouching: bool, aiming: float, down: bool) -> void:
	if _playback == null:
		return
	var target := "stand"
	if down:
		target = "down"
	elif airborne:
		target = "air"
	elif crouching:
		target = "crouch"
	if target != _state:
		_playback.travel(target)
		_state = target
	tree.set("parameters/aim/blend_amount", clampf(aiming, 0.0, 1.0))
	tree.set("parameters/sm/stand/blend_position", speed)
	tree.set("parameters/sm/crouch/blend_position", speed)


func _process(_delta: float) -> void:
	# a arma segue a frente do corpo, na horizontal, independente da pose da mão
	if _gun_holder != null and model != null:
		var fwd := model.global_transform.basis.z.normalized()
		_gun_holder.global_basis = Basis.looking_at(-fwd, Vector3.UP)


func _find(n: Node, cls: String) -> Node:
	if n.is_class(cls):
		return n
	for c in n.get_children():
		var r := _find(c, cls)
		if r != null:
			return r
	return null


## Arma na mão direita: caixas presas ao osso da mão. long_gun = fuzil (longo), senão pistola (curta).
func set_weapon(long_gun: bool) -> void:
	var skel := _find(model, "Skeleton3D") as Skeleton3D
	if skel == null:
		return
	if _gun == null:
		_gun = BoneAttachment3D.new()
		_gun.bone_name = "hand_r"
		skel.add_child(_gun)
	for c in _gun.get_children():
		c.queue_free()
	_gun_holder = Node3D.new()
	# o cano aponta para a frente do personagem: a direção "frente" (+Z do esqueleto) vista pelo osso da mão
	var bone_basis := skel.get_bone_global_rest(skel.find_bone("hand_r")).basis
	var forward_in_bone := (bone_basis.inverse() * Vector3(0, 0, 1)).normalized()
	_gun_holder.quaternion = Quaternion(Vector3.BACK, forward_in_bone)
	_gun.add_child(_gun_holder)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.15, 0.15, 0.17)
	var length := 0.62 if long_gun else 0.30
	_muzzle_z = (length + 0.19) if long_gun else (length + 0.02)   # cano (ou corpo da pistola) até a ponta
	_gun_part(Vector3(0.05, 0.08, length), Vector3(0.0, 0.0, length * 0.5), metal)   # corpo
	_gun_part(Vector3(0.035, 0.09, 0.035), Vector3(0.0, -0.08, -0.02), metal)       # empunhadura
	if long_gun:
		_gun_part(Vector3(0.03, 0.03, 0.22), Vector3(0.0, 0.02, length + 0.08), metal)  # cano
		_gun_part(Vector3(0.04, 0.08, 0.20), Vector3(0.0, 0.0, -0.12), metal)            # coronha


## Ponto de saída da bala: a ponta do cano. Sem arma, a altura do peito.
func muzzle_position() -> Vector3:
	if _gun_holder == null:
		return global_position + Vector3(0, 1.4, 0)
	return _gun_holder.global_transform * Vector3(0, 0.02, _muzzle_z)


func _gun_part(size: Vector3, pos: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	_gun_holder.add_child(mi)
