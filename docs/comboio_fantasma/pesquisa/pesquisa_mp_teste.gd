extends Node
## Sonda de PESQUISA (autoload do clone de pesquisa, não do repositório do jogo). Roda junto com a cena principal, que faz
## o --host/--join/--server pelo Boot.gd. Depois de 8 s confere o estado real da conexão e encerra com código de saída.
## Servidor: `-- --server --papel=servidor`   Cliente: `-- --join=127.0.0.1 --papel=cliente`

var _falhas := 0


func _check(nome: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + nome + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_falhas += 1


func _papel() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--papel="):
			return a.substr("--papel=".length())
	return ""


func _ready() -> void:
	var visto := 0    # pico de peers observado no servidor durante o teste
	# acompanha a conexão a cada segundo (servidor 40 s, cliente 20 s: o servidor vive mais que o cliente)
	for s in (40 if _papel() == "servidor" else 20):
		await get_tree().create_timer(1.0).timeout
		var mp0: MultiplayerAPI = get_tree().get_multiplayer()
		var p0: MultiplayerPeer = mp0.multiplayer_peer
		var st0 := -9 if p0 == null else p0.get_connection_status()
		visto = maxi(visto, mp0.get_peers().size())
		print("[t=%02ds] %s status=%s id=%d peers=%s last_error=%s" % [s + 1, p0.get_class() if p0 != null else "nenhum", str(st0), mp0.get_unique_id(), str(mp0.get_peers()), str(get_node("/root/Net").last_error)])
	var net: Node = get_node("/root/Net")
	var mp: MultiplayerAPI = get_tree().get_multiplayer()
	var peer: MultiplayerPeer = mp.multiplayer_peer
	var tipo := "nenhum" if peer == null else peer.get_class()
	print("[sonda] peer=%s id=%d peers=%s has_session=%s" % [tipo, mp.get_unique_id(), str(mp.get_peers()), str(net.has_session())])
	print("[sonda] args_user=%s" % str(OS.get_cmdline_user_args()))
	print("[sonda] is_connecting=%s last_error=%s" % [str(net.is_connecting()), str(net.last_error)])
	if _papel() == "cliente" and tipo == "OfflineMultiplayerPeer":
		var erro = net.join_game("127.0.0.1", 7654)
		print("[sonda] join_game direto retornou erro=%s (0 = OK)" % str(erro))
		await get_tree().create_timer(4.0).timeout
		print("[sonda] depois do join direto: peer=%s status=%s id=%d" % [get_tree().get_multiplayer().multiplayer_peer.get_class(), str(get_tree().get_multiplayer().multiplayer_peer.get_connection_status()), get_tree().get_multiplayer().get_unique_id()])
		peer = get_tree().get_multiplayer().multiplayer_peer
		tipo = peer.get_class()
		mp = get_tree().get_multiplayer()
	if _papel() == "servidor":
		_check("servidor: hospedando (ENetMultiplayerPeer, autoridade 1)", peer is ENetMultiplayerPeer and mp.get_unique_id() == 1,
			"peer=%s id=%d" % [tipo, mp.get_unique_id()])
		_check("servidor: recebeu pelo menos 1 cliente", visto >= 1, "pico de peers durante o teste=%d" % visto)
	else:
		_check("cliente: peer ENet criado", peer is ENetMultiplayerPeer, "peer=%s" % tipo)
		_check("cliente: conectado de verdade (CONNECTION_CONNECTED e ID > 1)",
			peer != null and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED and mp.get_unique_id() > 1,
			"status=%s id=%d" % [str(peer.get_connection_status()) if peer != null else "-", mp.get_unique_id()])
		_check("cliente: sessão ativa no autoload Net", net.has_session())
	print("---")
	print("FALHAS: %d" % _falhas if _falhas > 0 else "TODOS OS TESTES DE CONEXÃO PASSARAM")
	get_tree().quit(1 if _falhas > 0 else 0)
