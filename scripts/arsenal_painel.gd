class_name ArsenalPainel
extends Control
## Painel do arsenal, aberto pela estante de amostras: lista as armas com ícone e atributos.
## Tocar numa arma mostra os dados; EQUIPAR manda a arma para a mão (pistola no slot 2, as demais no slot 1).

signal arma_escolhida(arma)   # WeaponConfig (equipar) ou ScopeConfig (montar mira)
signal fechado

var _atual = null
var _icone: TextureRect
var _nome: Label
var _dados: Label
var _equipar: Button


## Monta a tela com a lista de armas (o painel vai para a árvore antes de montar).
func montar(armas: Array) -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var fundo := ColorRect.new()
	fundo.color = Color(0.0, 0.0, 0.0, 0.9)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fundo.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(fundo)

	var margem := MarginContainer.new()
	margem.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for lado in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margem.add_theme_constant_override(lado, 24)
	add_child(margem)

	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 24)
	margem.add_child(linha)

	# lista das armas (duas colunas, com rolagem)
	var rolagem := ScrollContainer.new()
	rolagem.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	linha.add_child(rolagem)
	var grade := GridContainer.new()
	grade.columns = 2
	grade.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grade.add_theme_constant_override("h_separation", 12)
	grade.add_theme_constant_override("v_separation", 12)
	rolagem.add_child(grade)
	for cfg in armas:
		var b := Button.new()
		b.text = _nome_item(cfg)
		b.icon = _icone_item(cfg)
		b.expand_icon = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(250, 64)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_mostrar.bind(cfg))
		grade.add_child(b)

	# detalhes da arma escolhida, num quadro escuro próprio
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.07, 0.08, 0.09, 0.97)
	estilo.border_color = Color(1.0, 0.7, 0.2, 0.9)
	estilo.set_border_width_all(2)
	estilo.set_corner_radius_all(12)
	estilo.set_content_margin_all(16)
	var quadro := PanelContainer.new()
	quadro.custom_minimum_size = Vector2(340, 0)
	quadro.add_theme_stylebox_override("panel", estilo)
	linha.add_child(quadro)
	var direita := VBoxContainer.new()
	direita.add_theme_constant_override("separation", 10)
	quadro.add_child(direita)
	_icone = TextureRect.new()
	_icone.custom_minimum_size = Vector2(0, 180)
	_icone.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icone.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	direita.add_child(_icone)
	_nome = Label.new()
	_nome.add_theme_font_size_override("font_size", 26)
	_nome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	direita.add_child(_nome)
	_dados = Label.new()
	_dados.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	direita.add_child(_dados)
	_equipar = Button.new()
	_equipar.text = "EQUIPAR"
	_equipar.custom_minimum_size = Vector2(0, 56)
	_equipar.pressed.connect(_escolher)
	direita.add_child(_equipar)
	var fechar := Button.new()
	fechar.text = "FECHAR"
	fechar.custom_minimum_size = Vector2(0, 48)
	fechar.pressed.connect(_fechar)
	direita.add_child(fechar)

	if not armas.is_empty():
		_mostrar(armas[0] as WeaponConfig)


func _mostrar(cfg) -> void:
	_atual = cfg
	_icone.texture = _icone_item(cfg)
	_nome.text = _nome_item(cfg)
	if cfg is ScopeConfig:
		var zoom: int = [2, 4, 8][clampi((cfg as ScopeConfig).ampliacao - 2, 0, 2)]
		_dados.text = "Zoom %dx: só dentro da lente.\nMonta na arma que está na mão.\nSnipers já vêm com a 8x." % zoom
		return
	var tipo := "pistola (slot 2)" if cfg.is_pistol else "arma longa (slot 1)"
	var cabeca := str(int(cfg.dano_cabeca))
	if cfg.dano_cabeca_max > cfg.dano_cabeca:
		cabeca = "%d a %d" % [int(cfg.dano_cabeca), int(cfg.dano_cabeca_max)]
	var linhas := PackedStringArray()
	linhas.append("Dano corpo: %d   cabeça: %s   membros: %d" % [int(cfg.damage), cabeca, int(cfg.dano_membros)])
	if cfg.projeteis > 1:
		linhas.append("Projéteis por tiro: %d (dispersão %.1f°)" % [cfg.projeteis, cfg.dispersao_graus])
	linhas.append("Cadência: %.2f s entre tiros" % cfg.fire_interval)
	if cfg.atraso_inicial > 0.0:
		linhas.append("Atraso do 1º tiro: %.1f s" % cfg.atraso_inicial)
	linhas.append("Pente: %d   Reserva: %d" % [cfg.magazine, cfg.reserve])
	if cfg.recarga_apos_cada_tiro:
		linhas.append("Recarga após cada tiro: %.1f s" % cfg.tempo_recarga)
	else:
		linhas.append("Recarga: %.1f s" % cfg.tempo_recarga)
	linhas.append("Tipo: %s" % tipo)
	_dados.text = "\n".join(linhas)


func _escolher() -> void:
	if _atual != null:
		arma_escolhida.emit(_atual)
	_fechar()


func _fechar() -> void:
	fechado.emit()
	queue_free()


func _nome_item(item) -> String:
	if item is ScopeConfig:
		return (item as ScopeConfig).mira_nome
	return (item as WeaponConfig).weapon_name


func _icone_item(item) -> Texture2D:
	if item is ScopeConfig:
		return (item as ScopeConfig).foto
	return (item as WeaponConfig).icon
