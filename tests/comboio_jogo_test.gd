extends SceneTree
## Teste (headless) da partida local do Comboio Fantasma no celular: o jogador pega e instala as três peças, liga, dirige,
## freia, lança o drone, pilota (subir, guinar, arfar, rolar), detona, repara e vence levando o caminhão ligado até a
## zona. Os sentidos dos comandos são medidos em relação à própria orientação, não por um número chutado.
## Rodar: godot --headless --path . -s res://tests/comboio_jogo_test.gd

const CENA := "res://scenes/comboio.tscn"
const CAMINHAO := ComboioHud.Modo.CAMINHAO
const DRONE := ComboioHud.Modo.DRONE

var _failed := 0
var _jogo: ComboioJogo


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _quadros(n: int) -> void:
	for i in n:
		await physics_frame


func _rumo(caminhao: ComboioVeiculo) -> float:
	# rumo do caminhão em radianos: positivo gira para a esquerda do motorista (ele olha para +Z)
	var f := caminhao.global_transform.basis.z
	return atan2(f.x, f.z)


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_jogo = load(CENA).instantiate()
	root.add_child(_jogo)
	await _quadros(120)   # 2 s: o caminhão assenta e as peças caem no chão
	var c := _jogo.caminhao
	var partida := _jogo.partida

	# 1) início
	_check("início: partida em jogo", partida.fase == ComboioPartida.Fase.EM_JOGO)
	_check("início: três peças soltas ao lado do caminhão", c.ejetadas.size() == 3, str(c.ejetadas.size()))
	_check("início: caminhão desligado e sem peças instaladas", c.estado == ComboioVeiculo.Estado.DESLIGADO and c.pecas.is_empty())
	_check("início: o HUD mostra a tela do caminhão", _jogo.modo == CAMINHAO)

	# 2) ligar sem peças é recusado
	_jogo.pressionar_acao("ligar")
	_check("ligar sem peças é recusado", c.estado == ComboioVeiculo.Estado.DESLIGADO)

	# 3) pegar e instalar as três
	for i in 3:
		_jogo.pressionar_acao("pegar")
		await _quadros(3)
		_jogo.pressionar_acao("instalar")
		await _quadros(3)
	_check("pegar e instalar: as três peças estão no caminhão", c.tem_pecas_obrigatorias(), str(c.pecas))
	_check("pegar e instalar: nenhuma peça sobra solta", c.ejetadas.is_empty(), str(c.ejetadas.size()))

	# 4) ligar: ignição de 1,5 s
	_jogo.pressionar_acao("ligar")
	_check("ligar: com as três peças o caminhão entra em LIGANDO", c.estado == ComboioVeiculo.Estado.LIGANDO)
	await _quadros(120)
	_check("ligar: depois de 2 s o caminhão fica LIGADO", c.estado == ComboioVeiculo.Estado.LIGADO)

	# 5) dirigir: acelerador anda para a frente
	var x0 := c.global_position
	_jogo.definir_analogico("principal", Vector2(0.0, 1.0))
	await _quadros(180)
	var andou := c.global_position.distance_to(x0)
	_check("dirigir: acelerador total anda mais de 5 m em 3 s", andou > 5.0, "%.1f m, %.1f m/s" % [andou, c.velocidade()])

	# 6) volante: analógico para a direita vira o caminhão para a direita (rumo diminui)
	var rumo0 := _rumo(c)
	_jogo.definir_analogico("principal", Vector2(1.0, 0.6))
	await _quadros(60)
	var giro := _rumo(c) - rumo0
	_check("volante: analógico para a direita vira o caminhão para a direita", giro < -0.15, "giro = %.2f rad" % giro)
	_jogo.definir_analogico("principal", Vector2(0.0, 0.0))
	await _quadros(60)

	# 7) freio: analógico para baixo pára o caminhão
	_jogo.definir_analogico("principal", Vector2(0.0, -1.0))
	await _quadros(150)
	_check("freio: analógico para baixo pára o caminhão", c.velocidade() < 1.0, "%.2f m/s" % c.velocidade())
	_jogo.definir_analogico("principal", Vector2.ZERO)
	await _quadros(10)

	# 8) drone: lança, a tela muda, e não lança outro
	_jogo.pressionar_acao("drone")
	_check("drone: lançado e a tela passa para o drone", _jogo.drone != null and _jogo.modo == DRONE)
	await _quadros(30)
	var d := _jogo.drone
	_check("drone: fica no ar parado sem comando (não cai nem sobe em 0,5 s)", is_instance_valid(d) and d.global_position.y > 0.0)

	# 9) subir: acelerador para cima
	var y0 := d.global_position.y
	_jogo.definir_analogico("acelerador", Vector2(0.0, 1.0))
	await _quadros(60)
	_jogo.definir_analogico("acelerador", Vector2.ZERO)
	await _quadros(10)
	var subiu := d.global_position.y - y0
	_check("drone: acelerador para cima sobe mais de 1 m em 1 s", subiu > 1.0, "%.2f m" % subiu)

	# 10) guinada: analógico da esquerda para a direita gira o nariz do drone para a direita
	var direita0: Vector3 = d.global_transform.basis.x
	var nariz0 := -d.global_transform.basis.z
	_jogo.definir_analogico("acelerador", Vector2(1.0, 0.0))
	await _quadros(12)
	_jogo.definir_analogico("acelerador", Vector2.ZERO)
	await _quadros(20)
	var nariz1 := -d.global_transform.basis.z
	_check("guinada: esquerda-direita gira o nariz para a direita", nariz1.dot(direita0) > 0.2,
		"nariz %s -> %s, direita %s" % [str(nariz0), str(nariz1), str(direita0)])

	# 11) arfagem: analógico da direita para cima inclina o nariz para baixo
	var nariz2 := -d.global_transform.basis.z
	_jogo.definir_analogico("atitude", Vector2(0.0, 1.0))
	await _quadros(10)
	_jogo.definir_analogico("atitude", Vector2.ZERO)
	await _quadros(20)
	var nariz3 := -d.global_transform.basis.z
	_check("arfagem: direita para cima inclina o nariz para baixo", nariz3.y < nariz2.y - 0.1,
		"y %.2f -> %.2f" % [nariz2.y, nariz3.y])

	# 12) rolagem: analógico da direita para a direita rola o drone para a direita (a asa direita desce)
	var direita1: Vector3 = d.global_transform.basis.x
	var cima1: Vector3 = d.global_transform.basis.y
	_jogo.definir_analogico("atitude", Vector2(1.0, 0.0))
	await _quadros(10)
	_jogo.definir_analogico("atitude", Vector2.ZERO)
	await _quadros(20)
	var cima2: Vector3 = d.global_transform.basis.y
	_check("rolagem: direita-direita rola para a direita (o topo do drone vai para a direita)", cima2.dot(direita1) > cima1.dot(direita1) + 0.1,
		"topo %s -> %s, direita %s" % [str(cima1), str(cima2), str(direita1)])

	# 13) detonar: o drone explode e a tela volta ao caminhão
	_jogo.pressionar_acao("detonar")
	await _quadros(20)
	_check("detonar: o drone explode e a tela volta ao caminhão", _jogo.drone == null and _jogo.modo == CAMINHAO)
	_jogo.pressionar_acao("drone")
	_check("drone: depois de usado não lança outro nesta partida", _jogo.drone == null)

	# 14) reparo: zona da frente com dano, caminhão parado e desligado, segurar o botão
	c.aplicar_dano(ComboioVeiculo.Zona.FRENTE, 50.0)
	_jogo.pressionar_acao("ligar")   # desliga (o motor estava ligado)
	await _quadros(60)
	_check("reparo: caminhão parado e desligado para reparar", c.estado == ComboioVeiculo.Estado.DESLIGADO and c.velocidade() < ComboioVeiculo.VELOC_REPARO_MAX, "%.2f m/s" % c.velocidade())
	_jogo.pressionar_acao("reparar")
	await _quadros(120)
	_jogo.soltar_acao("reparar")
	_check("reparo: segurar 2 s recupera a zona da frente (vida ≥ 65)", c.vida[ComboioVeiculo.Zona.FRENTE] >= 65.0, "vida = %.1f" % c.vida[ComboioVeiculo.Zona.FRENTE])
	var antes := c.vida[ComboioVeiculo.Zona.FRENTE]
	await _quadros(60)
	_check("reparo: soltar o botão para o reparo", c.vida[ComboioVeiculo.Zona.FRENTE] == antes, "%.1f -> %.1f" % [antes, c.vida[ComboioVeiculo.Zona.FRENTE]])

	# 15) vitória: ligado e na zona de extração
	_jogo.pressionar_acao("ligar")
	await _quadros(120)
	_check("vitória: caminhão ligado de novo", c.estado == ComboioVeiculo.Estado.LIGADO)
	var zona := ComboioPartida.ZONA_EXTRACAO
	c.global_position = Vector3(zona.x, _jogo.cenario.terreno.altura_em(zona.x, zona.z) + 1.0, zona.z)
	await _quadros(5)
	_check("vitória: levar o caminhão ligado à zona dá a vitória ao time A",
		partida.fase == ComboioPartida.Fase.ENCERRADA and partida.vencedor == 0, "fase %d vencedor %d" % [partida.fase, partida.vencedor])

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES DA PARTIDA DO COMBOIO NO CELULAR PASSARAM")
	quit(1 if _failed > 0 else 0)
