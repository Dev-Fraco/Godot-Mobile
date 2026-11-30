class_name Humanoid
extends Node3D
## Personagem articulado feito de caixas e esferas (original, sem ativos de terceiros).
## Duas camadas independentes:
##  - pernas: andar, correr, pular (pernas para trás), agachar;
##  - tronco, cabeça e braços: mira (braços à frente), postura de corrida (cano para cima) e inclinação pela mira.
## Quando houver um modelo CC0 com animações, esta classe pode ser trocada por um AnimationTree com a mesma interface.

const HIP_Y := 0.92
const CROUCH_DROP := 0.34

var _hips: Node3D
var _torso: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _fore_l: Node3D
var _fore_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _shin_l: Node3D
var _shin_r: Node3D
var _gun: Node3D
var _phase := 0.0
var _crouch := 0.0
var _run := 0.0
var _carry := 0.0
var _aim := 0.0
var _air := 0.0


func _ready() -> void:
	var skin := _mat(Color(0.85, 0.68, 0.55))
	var shirt := _mat(Color(0.2, 0.26, 0.2))
	var pants := _mat(Color(0.62, 0.55, 0.38))
	var boots := _mat(Color(0.08, 0.08, 0.08))
	var gunmat := _mat(Color(0.12, 0.12, 0.13))

	_hips = Node3D.new()
	_hips.position.y = HIP_Y
	add_child(_hips)
	# pelve
	_hips.add_child(_box(Vector3(0.42, 0.18, 0.26), Vector3(0, 0.02, 0), pants))

	_torso = Node3D.new()
	_torso.position.y = 0.08
	_hips.add_child(_torso)
	_torso.add_child(_box(Vector3(0.5, 0.6, 0.28), Vector3(0, 0.3, 0), shirt))
	var head := _sphere(0.14, Vector3(0, 0.74, 0), skin)
	_torso.add_child(head)

	_arm_l = _limb_top(_torso, Vector3(-0.32, 0.52, 0))
	_arm_l.add_child(_box(Vector3(0.12, 0.3, 0.12), Vector3(0, -0.15, 0), shirt))
	_fore_l = _limb_top(_arm_l, Vector3(0, -0.3, 0))
	_fore_l.add_child(_box(Vector3(0.11, 0.28, 0.11), Vector3(0, -0.14, 0), skin))

	_arm_r = _limb_top(_torso, Vector3(0.32, 0.52, 0))
	_arm_r.add_child(_box(Vector3(0.12, 0.3, 0.12), Vector3(0, -0.15, 0), shirt))
	_fore_r = _limb_top(_arm_r, Vector3(0, -0.3, 0))
	_fore_r.add_child(_box(Vector3(0.11, 0.28, 0.11), Vector3(0, -0.14, 0), skin))

	# arma na mão direita: cano ao longo de -Z do antebraço
	_gun = Node3D.new()
	_gun.position = Vector3(0, -0.28, -0.2)
	_fore_r.add_child(_gun)
	_gun.add_child(_box(Vector3(0.08, 0.12, 0.7), Vector3(0, 0, -0.2), gunmat))
	_gun.add_child(_box(Vector3(0.07, 0.16, 0.12), Vector3(0, -0.1, 0.12), gunmat))

	_leg_l = _limb_top(_hips, Vector3(-0.12, 0, 0))
	_leg_l.add_child(_box(Vector3(0.16, 0.44, 0.16), Vector3(0, -0.22, 0), pants))
	_shin_l = _limb_top(_leg_l, Vector3(0, -0.44, 0))
	_shin_l.add_child(_box(Vector3(0.14, 0.42, 0.14), Vector3(0, -0.21, 0), pants))
	_shin_l.add_child(_box(Vector3(0.16, 0.1, 0.28), Vector3(0, -0.46, -0.06), boots))

	_leg_r = _limb_top(_hips, Vector3(0.12, 0, 0))
	_leg_r.add_child(_box(Vector3(0.16, 0.44, 0.16), Vector3(0, -0.22, 0), pants))
	_shin_r = _limb_top(_leg_r, Vector3(0, -0.44, 0))
	_shin_r.add_child(_box(Vector3(0.14, 0.42, 0.14), Vector3(0, -0.21, 0), pants))
	_shin_r.add_child(_box(Vector3(0.16, 0.1, 0.28), Vector3(0, -0.46, -0.06), boots))


## Uma frame de animação. speed_ms: velocidade horizontal; run/aim/carry/crouch/air: blends de 0 a 1.
func update_pose(dt: float, speed_ms: float, run: float, air: float, crouch: float, aim: float, carry: float, pitch: float) -> void:
	var k := clampf(dt * 12.0, 0.0, 1.0)
	_run = lerpf(_run, run, k)
	_air = lerpf(_air, air, k)
	_crouch = lerpf(_crouch, crouch, k)
	_aim = lerpf(_aim, aim, k)
	_carry = lerpf(_carry, carry, k)
	var moving := clampf(speed_ms / 4.0, 0.0, 1.0)
	_phase += dt * (5.0 + 4.0 * _run) * (0.25 + moving)

	# pernas (camada inferior)
	var amp := lerpf(0.35, 0.8, _run) * moving * (1.0 - _air) * (1.0 - _crouch * 0.6)
	var s := sin(_phase)
	_leg_l.rotation.x = s * amp + _crouch * 0.9 - _air * 0.6
	_leg_r.rotation.x = -s * amp + _crouch * 0.9 - _air * 0.6
	_shin_l.rotation.x = maxf(0.0, -s) * 0.9 * moving * (1.0 - _air) - _crouch * 1.3 + _air * 0.5
	_shin_r.rotation.x = maxf(0.0, s) * 0.9 * moving * (1.0 - _air) - _crouch * 1.3 + _air * 0.5
	_hips.position.y = HIP_Y - _crouch * CROUCH_DROP

	# tronco e braços (camada superior)
	_torso.rotation.x = clampf(pitch, -0.6, 0.6) * 0.35 * _aim + _crouch * 0.25
	var swing := -s * 0.45 * moving * (1.0 - _aim) * (1.0 - _carry)
	# mira: braços à frente, apoiando a arma; corrida: cotovelo dobrado com o cano para cima
	_arm_l.rotation.x = lerpf(swing, 1.45, _aim) * (1.0 - _carry) + _carry * 0.75
	_arm_r.rotation.x = lerpf(-swing, 1.45, _aim) * (1.0 - _carry) + _carry * 0.85
	_fore_l.rotation.x = lerpf(0.1, 0.25, _aim) * (1.0 - _carry) + _carry * 0.6
	_fore_r.rotation.x = lerpf(0.1, 0.1, _aim) * (1.0 - _carry) + _carry * 0.9
	_gun.rotation.x = _carry * 1.2
	_gun.position.z = -0.2 + _carry * 0.05


func set_prone(on: bool) -> void:
	rotation_degrees.x = 90.0 if on else 0.0
	position.y = 0.3 if on else 0.0


func _limb_top(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	return m


func _box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = pos
	mi.material_override = mat
	return mi


func _sphere(r: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	mi.mesh = s
	mi.position = pos
	mi.material_override = mat
	return mi
