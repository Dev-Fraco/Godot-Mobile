extends SceneTree
## Servidor do teste de rede do Comboio Fantasma (processo headless separado). Monta a partida com um carro por base, mas
## o carro do time A começa 30 m a oeste da base B (a base inimiga), para o teste de rede ser curto. As cinco peças
## obrigatórias ficam a até 1,9 m do jogador do time A, dentro do alcance de pegar (2,5 m, medido em 3D). Uma sexta peça,
## "isca", fica a 6 m, fora do alcance, só para testar a recusa; ela não é obrigatória. Assenta os carros, abre a porta,
## imprime SERVIDOR_PRONTO e espera a partida acabar. Rodado pelo tests/comboio_rede.sh. As regras completas (sorteio,
## empate, ignição) estão em comboio_partida_test.gd.

const G = preload("res://scripts/comboio/terreno_gerador.gd")
const LIMITE_FRAMES := 150 * 60   # 150 s de simulação
const DISTANCIA_DA_BASE_B := 30.0  # m: o carro do time A começa essa distância a oeste da base B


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
	var base_b: Vector2 = G.BASE_B
	# carro do time A, 30 m a oeste da base B, de frente para ela (+X)
	var xa := base_b.x - DISTANCIA_DA_BASE_B
	var ya := ter.altura_em(xa, base_b.y)
	var carro_a := ComboioVeiculo.new()
	carro_a.construir()
	carro_a.position = Vector3(xa, ya + 0.6, base_b.y)
	carro_a.rotation.y = PI * 0.5
	cen.add_child(carro_a)
	# carro do time B, do outro lado da base B (fica parado)
	var xb := base_b.x + DISTANCIA_DA_BASE_B
	var yb := ter.altura_em(xb, base_b.y)
	var carro_b := ComboioVeiculo.new()
	carro_b.construir()
	carro_b.position = Vector3(xb, yb + 0.6, base_b.y)
	carro_b.rotation.y = -PI * 0.5
	cen.add_child(carro_b)
	for i in 240:
		await physics_frame

	var rede := ComboioRede.new()
	rede.name = "Rede"
	root.add_child(rede)
	var spawn_a := Vector3(xa, ya, base_b.y + 2.5)
	var spawn_b := Vector3(xb, yb, base_b.y + 2.5)
	rede.preparar(carro_a, carro_b, spawn_a, spawn_b)
	# as cinco peças obrigatórias perto do jogador do time A (até 1,9 m, dentro do alcance de 2,5 m)
	var pecas := [["bateria", Vector3(1.6, 0.6, -0.6)], ["bobina", Vector3(1.6, 0.6, 0.0)], ["combustivel", Vector3(1.6, 0.6, 0.6)],
		["alternador", Vector3(-1.6, 0.6, 0.0)], ["radiador", Vector3(-1.6, 0.6, 0.8)]]
	for par in pecas:
		var off: Vector3 = par[1]
		rede.adicionar_peca(par[0], spawn_a + off, cen)
	# peça de recusa: fora do alcance do jogador do time A; não é obrigatória, então não entra na ignição
	rede.adicionar_peca("isca", spawn_a + Vector3(0.0, 0.0, -6.0), cen)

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
