extends SceneTree
## Captura visual do mapa Dust 2 (precisa de tela): grama e pegadas perto do spawn T, uma parede de tijolo e uma vista de cima.
## Rodar: xvfb-run -a godot --path . --rendering-method gl_compatibility -s res://tests/visual/mapa_captura.gd
## As imagens vão para a pasta de dados do usuário (user://capturas_mapa/).

const SAIDA := "user://capturas_mapa"


func _initialize() -> void:
	_run()


func _salva(nome: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(SAIDA)
	img.save_png(SAIDA + "/" + nome + ".png")
	print("salvo ", nome, " -> ", ProjectSettings.globalize_path(SAIDA + "/" + nome + ".png"))


func _camera(pos: Vector3, alvo: Vector3) -> Camera3D:
	var cam := Camera3D.new()
	cam.fov = 60.0
	root.add_child(cam)
	cam.global_position = pos
	cam.look_at(alvo, Vector3.UP)
	cam.make_current()
	return cam


func _run() -> void:
	await process_frame
	var mapa: Node = load("res://scenes/dust2.tscn").instantiate()
	root.add_child(mapa)
	for i in 5:
		await process_frame
	var S = load("res://scripts/dust2.gd")
	var jog: Player = null
	for c in mapa.find_children("*", "", true, false):
		if c is Player:
			jog = c
	jog.visible = false
	jog.set_physics_process(false)

	# 1) vista de cima do mapa inteiro
	var cima := _camera(Vector3(0.0, 95.0, 55.0), Vector3(0.0, 0.0, 0.0))
	await _salva("01_mapa_de_cima")
	cima.queue_free()

	# 2) grama e pegadas perto do spawn T (a câmera olha o chão, de perto)
	for k in 6:
		mapa.marcar_pegada(Vector2(-39.0 + k * 0.45, 37.0 - k * 0.2 + (0.11 if k % 2 == 0 else -0.11)), Vector2(1.0, -0.2).normalized())
	_camera(S.SPAWN_T + Vector3(-3.0, 2.2, 6.0), S.SPAWN_T + Vector3(-1.0, 0.0, 0.0))
	await _salva("02_grama_e_pegadas")
	# close nas pegadas, de cima e de perto (os seis carimbos estão em x -39..-36,75, z 36..37)
	_camera(Vector3(-37.8, 1.2, 39.6), Vector3(-37.8, 0.0, 36.6))
	await _salva("04_pegadas_de_perto")

	# 3) parede de tijolo: primeira parede com o material do tijolo, vista de frente
	var tijolo: MeshInstance3D = null
	for n in mapa.find_children("parede_tijolo", "MeshInstance3D", true, false):
		tijolo = n
	if tijolo != null:
		var centro: Vector3 = tijolo.global_transform * tijolo.mesh.get_aabb().get_center()
		_camera(centro + Vector3(0.0, 1.0, 7.0), centro)
		await _salva("03_parede_tijolo")

	print("FIM")
	quit(0)
