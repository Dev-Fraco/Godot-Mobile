extends SceneTree
## Teste (headless): correndo de encontro a uma parede (CORRER sem analógico) e virando a câmera 180° de uma vez, o
## boneco não corre de costas: a corrida começa para onde o corpo está virado, e o corpo gira até a câmera em pouco
## tempo. Antes, a velocidade já apontava para a câmera enquanto o corpo ainda olhava para a parede.
## Rodar: godot --headless --path . -s res://tests/corrida_parede_test.gd

const LIMITE_ALINHAR := 30      # quadros: o corpo tem de estar de frente para a câmera em até ~0,5 s
const VEL_CORRIDA := 6.0        # m/s: a corrida de verdade (o boneco andando dá ~2,6)

var _failed := 0
var jog: Player = null


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _initialize() -> void:
	_run()


func _quadros(n: int) -> void:
	for i in n:
		await physics_frame


## Direção para onde o modelo olha (o modelo gira 180° dentro do nó, então a frente visual é o +Z do modelo).
func _frente_corpo() -> Vector2:
	var f := jog._anim.model.global_basis.z
	return Vector2(f.x, f.z).normalized()


func _run() -> void:
	await process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	for c in main.get_children():
		if c is Player:
			jog = c
	if jog == null:
		print("FALHA sem jogador")
		quit(1)
		return
	jog.global_position = Vector3(0.0, 0.0, 12.0)
	jog.cam_rig.yaw = 0.0
	jog.cam_rig.pitch = 0.0
	await _quadros(30)

	# acha uma parede de frente, a 4..25 m, numa das direções
	var espaco := jog.get_world_3d().direct_space_state
	var parede := {}
	var origem := Vector3(0.0, 1.0, 12.0)
	for k in 24:
		var ang := deg_to_rad(15.0 * k)
		var d := Vector3(sin(ang), 0.0, cos(ang))
		var q := PhysicsRayQueryParameters3D.create(origem, origem + d * 30.0, 1)
		q.exclude = [jog.get_rid()]
		var hit := espaco.intersect_ray(q)
		if not hit.is_empty() and parede.is_empty():
			var dist := origem.distance_to(hit.position)
			if dist > 4.0 and dist < 25.0:
				parede = {"pos": hit.position, "normal": hit.normal}
	if parede.is_empty():
		print("FALHA sem parede para o teste")
		quit(1)
		return

	# encosta de frente na parede, com a câmera olhando para ela
	var normal: Vector3 = parede["normal"]
	var de_frente := -Vector3(normal.x, 0.0, normal.z).normalized()
	jog.global_position = Vector3(parede["pos"].x, 0.0, parede["pos"].z) - de_frente * 1.2
	jog.cam_rig.yaw = atan2(-de_frente.x, -de_frente.z)
	await _quadros(20)
	jog.on_button("sprint", true)
	jog.on_button("sprint", false)     # CORRER liga (sem analógico: corre sozinho para a frente da câmera)
	jog.move_vec = Vector2.ZERO
	await _quadros(90)
	var parado := Vector2(jog.velocity.x, jog.velocity.z).length()
	_check("corre contra a parede e fica encostado", parado < 0.3, "v=%.2f" % parado)

	# gira a câmera 180° de uma vez e segue correndo
	jog.cam_rig.yaw += PI
	var de_costas := 0
	var alinhou := -1
	var corrida := 0.0
	for i in 150:
		await physics_frame
		var v := Vector2(jog.velocity.x, jog.velocity.z)
		var cam_f := Vector2(-sin(jog.cam_rig.yaw), -cos(jog.cam_rig.yaw))
		var f := _frente_corpo()
		if alinhou < 0 and f.dot(cam_f) > 0.95:
			alinhou = i
		if v.length() > 1.0 and f.dot(v.normalized()) < -0.2:
			de_costas += 1
		corrida = v.length()
	_check("depois do giro: nenhum quadro correndo de costas", de_costas == 0, "%d quadros de costas" % de_costas)
	_check("depois do giro: o corpo vira para a câmera em até 0,5 s",
		alinhou >= 0 and alinhou <= LIMITE_ALINHAR, "alinhou no quadro %d" % alinhou)
	_check("depois do giro: volta a correr", corrida > VEL_CORRIDA, "v=%.2f" % corrida)

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
