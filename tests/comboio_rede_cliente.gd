extends SceneTree
## Cliente do teste de rede do Comboio Fantasma (processo headless separado). Com --time=0 entra no time A: é o
## motorista (pega, instala, liga e dirige o carro até a base inimiga) e também tenta coisas recusadas. Com
## --time=1 entra no time B: tenta agir sem alcance e sem ser o motorista logo no começo, enquanto a partida corre, e
## depois espera o fim. Imprime OK/FALHA; sai com 0 se tudo passou. Uma recusa só conta se o servidor respondeu com
## ok = false: silêncio (sem resposta) é falha.

const TEMPO_ESPERA := 30.0   # s reais de espera por cada resposta ou estado

var _falhas := 0
var _time := 0
var _rede: ComboioRede
var _respostas: Array = []
var _estado: Dictionary = {}
var _spawn := Vector3.ZERO


func _initialize() -> void:
	_run()


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


## Espera até a condição virar verdadeira (em segundos reais). Devolve false se estourar o limite.
func _esperar(cond: Callable, limite: float = TEMPO_ESPERA) -> bool:
	var inicio := Time.get_ticks_msec()
	while not cond.call():
		if float(Time.get_ticks_msec() - inicio) > limite * 1000.0:
			return false
		await process_frame
	return true


## Espera a próxima resposta do servidor para esta ação. Sem resposta, devolve ok = false.
func _resposta(acao: String, limite: float = TEMPO_ESPERA) -> Dictionary:
	var inicio := Time.get_ticks_msec()
	var achou := {}
	while achou.is_empty() and float(Time.get_ticks_msec() - inicio) <= limite * 1000.0:
		for i in _respostas.size():
			if _respostas[i]["acao"] == acao:
				achou = _respostas[i]
				_respostas.remove_at(i)
				break
		if achou.is_empty():
			await process_frame
	if achou.is_empty():
		return {"acao": acao, "ok": false, "motivo": "sem resposta do servidor", "dados": {}}
	return achou


## Verdadeiro só se o servidor respondeu e recusou. Silêncio (sem resposta) não conta como recusa.
func _recusou(r: Dictionary) -> bool:
	return not r["ok"] and r["motivo"] != "sem resposta do servidor"


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--time="):
			_time = int(arg.substr(7))
	await process_frame
	_rede = ComboioRede.new()
	_rede.name = "Rede"
	root.add_child(_rede)
	_rede.estado_recebido.connect(func(d: Dictionary) -> void: _estado = d)
	_rede.resposta_recebida.connect(func(acao: String, ok: bool, motivo: String, dados: Dictionary) -> void:
		_respostas.append({"acao": acao, "ok": ok, "motivo": motivo, "dados": dados}))
	var erro := _rede.conectar("127.0.0.1", ComboioRede.PORTA_PADRAO)
	_check("conexão com o servidor começa", erro == OK, "erro %d" % erro)
	var ligado := await _esperar(func() -> bool: return _rede.conectado())
	_check("conexão com o servidor estabelecida", ligado)
	if not ligado:
		quit(1)
		return

	_rede.pedir_entrar(_time)
	var entrou := await _resposta("entrar")
	_check("entrada no time %d aceita" % _time, entrou["ok"], entrou["motivo"])
	_spawn = entrou["dados"].get("spawn", Vector3.ZERO)
	var em_jogo := await _esperar(func() -> bool: return int(_estado.get("fase", -1)) == ComboioPartida.Fase.EM_JOGO)
	_check("partida em jogo com os dois times", em_jogo)

	if _time == 0:
		await _jogar_motorista()
	else:
		await _jogar_sem_motorista()

	print("---")
	print("FALHAS: %d" % _falhas if _falhas > 0 else "TODOS OS CHECAGENS DO CLIENTE %d PASSARAM" % _time)
	quit(1 if _falhas > 0 else 0)


## Time A: pega, instala e liga; recusas de alcance e de teleporte; depois dirige até a zona.
func _jogar_motorista() -> void:
	_rede.pedir_posicao(_spawn)
	var tem_pecas := await _esperar(func() -> bool: return _pecas_perto(_spawn, 5.0).size() >= ComboioPartida.NUM_PECAS)
	var longe := _peca_mais_longe(_spawn)
	_rede.pedir_pegar(longe)
	var r := await _resposta("pegar")
	_check("alcance: a peça mais longe do motorista (a isca, a 6 m) não pode ser pega",
		longe >= 0 and _recusou(r), r["motivo"])
	_rede.pedir_posicao(_spawn + Vector3(-200.0, 0.0, 0.0))
	var rp := await _resposta("posicao")
	_check("teleporte: posição a 200 m do ponto anterior é recusada", _recusou(rp), rp["motivo"])
	_rede.pedir_posicao(_spawn)

	var perto := _pecas_perto(_spawn, 5.0)
	var pegou_todas := tem_pecas and perto.size() >= ComboioPartida.NUM_PECAS
	for id in perto:
		_rede.pedir_pegar(id)
		var a := await _resposta("pegar")
		print("  peça %d: pegar ok=%s (%s)" % [id, a["ok"], a["motivo"]])
		_rede.pedir_instalar()
		var b := await _resposta("instalar")
		print("  peça %d: instalar ok=%s (%s)" % [id, b["ok"], b["motivo"]])
		pegou_todas = pegou_todas and a["ok"] and b["ok"]
	_check("peças: o motorista pega e instala as cinco obrigatórias", pegou_todas, "%d peças perto" % perto.size())

	_rede.pedir_ligar()
	var rl := await _resposta("ligar")
	_check("ignição: o motorista liga com as cinco peças", rl["ok"], rl["motivo"])
	var ligou := await _esperar(func() -> bool: return _carro_a_estado() == ComboioVeiculo.Estado.LIGADO)
	_check("ignição: o carro fica LIGADO", ligou)

	# dirigir para +X (o carro está virado para a base B, 30 m a leste) até entrar na base inimiga
	var inicio := Time.get_ticks_msec()
	while not _fim() and float(Time.get_ticks_msec() - inicio) < 90000.0:
		_rede.pedir_dirigir(1.0, 0.0, 0.0)
		await process_frame
	_check("chegada: o motorista leva o carro à base B e o time A vence",
		_fim() and _vencedor() == 0, "fase %d vencedor %d, carro em %s a %.2f m/s, estado %d" % [
			int(_estado.get("fase", -1)), _vencedor(), str(_carro_a_pos()), _carro_a_velocidade(), _carro_a_estado()])


## Time B: logo no começo, enquanto a partida corre, tenta pegar peça de longe, ligar sem as peças e dirigir sem ser o
## motorista. Cada recusa precisa vir do servidor (ok = false com motivo). Depois espera o fim da partida.
func _jogar_sem_motorista() -> void:
	_rede.pedir_posicao(_spawn)
	var ha_pecas := await _esperar(func() -> bool: return not (_estado.get("pecas", []) as Array).is_empty())
	var longe := _peca_mais_longe(_spawn)
	_rede.pedir_pegar(longe)
	var rp := await _resposta("pegar")
	_check("alcance: o jogador do time B não pega peça fora do seu alcance", ha_pecas and longe >= 0 and _recusou(rp), rp["motivo"])
	_rede.pedir_ligar()
	var rl := await _resposta("ligar")
	_check("ignição: quem não tem as peças não liga o caminhão", _recusou(rl), rl["motivo"])
	_rede.pedir_dirigir(1.0, 0.0, 0.0)
	var rd := await _resposta("dirigir")
	_check("direção: quem não é o motorista não dirige", _recusou(rd), rd["motivo"])

	var fim := await _esperar(func() -> bool: return _fim(), 120.0)
	_check("fim: o time B vê a partida acabar com vitória do time A", fim and _vencedor() == 0,
		"vencedor %d" % _vencedor())


## Estado do carro do time A (o do motorista): o estado público traz uma lista, um carro por time.
func _carro_a() -> Dictionary:
	var lista: Array = _estado.get("carros", [])
	return lista[0] if lista.size() > 0 else {}


func _carro_a_pos() -> Vector3:
	return _carro_a().get("pos", Vector3.ZERO)


func _carro_a_velocidade() -> float:
	return float(_carro_a().get("velocidade", -1.0))


func _carro_a_estado() -> int:
	return int(_carro_a().get("estado", -1))


func _fim() -> bool:
	return int(_estado.get("fase", -1)) == ComboioPartida.Fase.ENCERRADA


func _vencedor() -> int:
	return int(_estado.get("vencedor", -9))


func _pecas_perto(centro: Vector3, raio: float) -> Array:
	var ids: Array = []
	for p in _estado.get("pecas", []):
		var pos: Vector3 = p["pos"]
		if pos.distance_to(centro) <= raio:
			ids.append(int(p["id"]))
	return ids


func _peca_mais_longe(centro: Vector3) -> int:
	var melhor := -1
	var melhor_d := -1.0
	for p in _estado.get("pecas", []):
		var pos: Vector3 = p["pos"]
		var d := pos.distance_to(centro)
		if d > melhor_d:
			melhor_d = d
			melhor = int(p["id"])
	return melhor
