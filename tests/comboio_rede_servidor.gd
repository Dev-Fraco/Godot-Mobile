extends SceneTree
## Servidor do teste de rede do Comboio Fantasma (processo headless separado). Monta a partida perto da cidade, com o
## caminhão 38 m ao sul da zona de extração, três peças perto dele e uma peça longe (na base B). Assenta o caminhão,
## abre a porta, imprime SERVIDOR_PRONTO e espera a partida acabar. Rodado pelo tests/comboio_rede.sh.

const G = preload("res://scripts/comboio/terreno_gerador.gd")
const LIMITE_FRAMES := 150 * 60   # 150 s de simulação


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var cen := ComboioCenario.new()
	cen.construir(1234, true)
	root.add_child(cen)
	await process_frame
	await physics_frame
	var ter := cen.terreno
	var zona := ComboioPartida.ZONA_EXTRACAO
	var t_z := zona.z - 40.0
	var t_x := _x_com_caminho_livre(cen, ter, zona, t_z)
	if is_nan(t_x):
		print("FALHA: sem caminho livre até a zona a partir de z=%.1f" % t_z)
		quit(1)
		return
	print("CAMINHO livre: caminhão em (%.1f, %.1f), zona em (%.1f, %.1f)" % [t_x, t_z, zona.x, zona.z])
	var y := ter.altura_em(t_x, t_z)
	var v := ComboioVeiculo.new()
	v.construir()
	v.position = Vector3(t_x, y + 0.6, t_z)
	cen.add_child(v)
	for i in 240:
		await physics_frame

	var rede := ComboioRede.new()
	rede.name = "Rede"
	root.add_child(rede)
	rede.preparar(v, Vector3(t_x + 2.0, y, t_z + 1.0), Vector3(t_x - 2.0, y, t_z - 1.0))
	# três peças perto do caminhão (o time A pega aqui) e uma longe (base B, fora do alcance de todos)
	rede.adicionar_peca("bateria", Vector3(t_x + 2.4, y + 0.6, t_z - 0.6), cen)
	rede.adicionar_peca("bobina", Vector3(t_x + 2.4, y + 0.6, t_z), cen)
	rede.adicionar_peca("combustivel", Vector3(t_x + 2.4, y + 0.6, t_z + 0.6), cen)
	rede.adicionar_peca("bobina", Vector3(416.0, ter.altura_em(416.0, 416.0) + 0.6, 416.0), cen)

	var erro := rede.hospedar(ComboioRede.PORTA_PADRAO)
	if erro != OK:
		print("FALHA ao hospedar: erro %d" % erro)
		quit(1)
		return
	print("SERVIDOR_PRONTO porta=%d" % ComboioRede.PORTA_PADRAO)

	var quadros := 0
	while quadros < LIMITE_FRAMES and not (rede.partida_encerrada() and rede.tempo_desde_fim() > 2.0):
		await physics_frame
		quadros += 1

	var vencedor: int = rede.partida.vencedor
	print("RESULTADO vencedor=%d placar=%s encerrada=%s quadros=%d" % [
		vencedor, str(rede.partida.placar), str(rede.partida_encerrada()), quadros])
	quit(0 if rede.partida_encerrada() else 1)


## Procura uma coluna de x perto da zona em que três raios, rentes ao chão, vão de z0 até perto da zona sem bater em
## nada. O caminhão só anda para a frente (+Z) e um prédio no caminho o trava, então a coluna precisa estar livre.
func _x_com_caminho_livre(cen: ComboioCenario, ter: ComboioTerreno, zona: Vector3, z0: float) -> float:
	var espaco := cen.get_world_3d().direct_space_state
	for dx in [0.0, 4.0, -4.0, 8.0, -8.0, 12.0, -12.0, 16.0, -16.0, 20.0, -20.0]:
		var x: float = zona.x + dx
		var livre := true
		for lado in [-1.2, 0.0, 1.2]:
			var a := Vector3(x + lado, ter.altura_em(x + lado, z0) + 1.0, z0)
			var b := Vector3(x + lado, ter.altura_em(x + lado, zona.z - 6.0) + 1.0, zona.z - 6.0)
			if not espaco.intersect_ray(PhysicsRayQueryParameters3D.create(a, b)).is_empty():
				livre = false
				break
		if livre:
			return x
	return NAN
