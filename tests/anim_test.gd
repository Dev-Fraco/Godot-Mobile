extends SceneTree
## Teste (headless): personagem animado (AnimationTree + clipes da UAL). Rodar: godot --headless --path . -s res://tests/anim_test.gd

var _failed := 0


func _initialize() -> void:
	_run()


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _find(n: Node, cls: String) -> Node:
	if n.is_class(cls):
		return n
	for c in n.get_children():
		var r := _find(c, cls)
		if r != null:
			return r
	return null


func _run() -> void:
	var ac := AnimCharacter.new()
	root.add_child(ac)
	for i in 3:
		await process_frame
	var ap := ac.anim_player
	var clips := ap.get_animation_list()
	_check("clipes carregados da biblioteca", clips.size() >= 40, "clipes=%d" % clips.size())
	var sample := ap.get_animation("Idle")
	if sample != null and sample.get_track_count() > 0:
		print("  exemplo de trilho: ", sample.track_get_path(0))
	_check("árvore de animação ativa", ac.tree.active and ac.tree.tree_root != null)

	var skel := _find(ac, "Skeleton3D") as Skeleton3D
	_check("esqueleto encontrado", skel != null)
	if skel == null:
		quit(1)
		return
	var thigh := skel.find_bone("thigh_l")
	var arm := skel.find_bone("upperarm_l")

	# parado e andando: a pose das pernas muda
	ac.update(0.0, false, false, 0.0, false)
	for i in 10:
		await process_frame
	var r_idle := skel.get_bone_pose_rotation(thigh)
	ac.update(4.0, false, false, 0.0, false)
	for i in 30:
		await process_frame
	var r_jog := skel.get_bone_pose_rotation(thigh)
	_check("pose das pernas muda ao correr", not r_idle.is_equal_approx(r_jog))

	# agachado
	ac.update(0.0, false, true, 0.0, false)
	for i in 10:
		await process_frame
	_check("estado agachado", ac._playback.get_current_node() == "crouch", ac._playback.get_current_node())

	# no ar, pelo pulo: a subida (Jump_Start) toca primeiro
	ac.marcar_pulo()
	ac.update(0.0, true, false, 0.0, false)
	for i in 10:
		await process_frame
	_check("estado no ar (pulo)", ac._playback.get_current_node() == "air", ac._playback.get_current_node())

	# caído
	ac.update(0.0, false, false, 0.0, true)
	for i in 10:
		await process_frame
	_check("estado caído", ac._playback.get_current_node() == "down", ac._playback.get_current_node())

	# camada de mira: só a parte de cima muda. Dois personagens iniciados juntos: um com mira, outro sem.
	var sem := AnimCharacter.new()
	root.add_child(sem)
	var com := AnimCharacter.new()
	root.add_child(com)
	for i in 3:
		await process_frame
	sem.update(0.0, false, false, 0.0, false)
	com.update(0.0, false, false, 1.0, false)
	for i in 20:
		await process_frame
	var s_skel := _find(sem, "Skeleton3D") as Skeleton3D
	var c_skel := _find(com, "Skeleton3D") as Skeleton3D
	var arm_s := s_skel.get_bone_pose_rotation(s_skel.find_bone("upperarm_l"))
	var arm_c := c_skel.get_bone_pose_rotation(c_skel.find_bone("upperarm_l"))
	var leg_s := s_skel.get_bone_pose_rotation(s_skel.find_bone("thigh_l"))
	var leg_c := c_skel.get_bone_pose_rotation(c_skel.find_bone("thigh_l"))
	_check("mira muda o braço", not arm_s.is_equal_approx(arm_c))
	_check("mira não muda a perna", leg_s.is_equal_approx(leg_c), "")

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)
