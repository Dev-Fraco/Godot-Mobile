extends GutTest
## Muralha em U: distância de implantação, curva, janela (fechada bloqueia o tiro, aberta deixa passar).


func test_sem_parede_na_frente_usa_distancia_maxima() -> void:
	assert_almost_eq(Muralha.placement_distance(false, 0.0), Muralha.MAX_DIST, 0.001)


func test_parede_muito_perto_usa_distancia_minima() -> void:
	assert_almost_eq(Muralha.placement_distance(true, 0.5), Muralha.MIN_DIST, 0.001)


func test_curva_tem_centro_reto_e_pontas_avancadas() -> void:
	assert_eq(Muralha.offset(0.0), 0.0)
	assert_almost_eq(Muralha.offset(Muralha.WIDTH / 2.0), Muralha.DEPTH, 0.001)


func test_janela_fechada_bloqueia_tiro_e_aberta_deixa_passar() -> void:
	var m := Muralha.new()
	m.setup(false)
	add_child_autofree(m)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space: PhysicsDirectSpaceState3D = m.get_world_3d().direct_space_state
	var from := Vector3(-0.5, 1.5, 6.0)
	var to := Vector3(-0.5, 1.5, -6.0)
	var closed := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 16))
	assert_false(closed.is_empty(), "janela fechada bloqueia")
	m.toggle_window()
	for i in 120:
		await get_tree().physics_frame
	var opened := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 16))
	assert_true(opened.is_empty(), "janela aberta deixa passar")
	var sill := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-0.5, 0.4, 6.0), Vector3(-0.5, 0.4, -6.0), 16))
	assert_false(sill.is_empty(), "peitoril sempre bloqueia")
