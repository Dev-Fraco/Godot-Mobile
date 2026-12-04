extends Control
## Lobby: a primeira tela do jogo. Três modos: TREINAMENTO (campo de tiro, scenes/main.tscn), 8X8 (mapa estilo
## Dust 2, scenes/dust2.tscn) e COMBOIO (caminhão e drone no celular, scenes/comboio.tscn). O JOGAR entra no último
## modo escolhido (começa em treinamento). Os outros botões
## já estão no layout, mas ainda não têm função: mostram "em breve".

const MODOS := {
	"treinamento": "res://scenes/main.tscn",
	"8x8": "res://scenes/dust2.tscn",
	"comboio": "res://scenes/comboio.tscn",
}
const LOBBY := "res://scenes/lobby.tscn"
const ACENTO := Color(1.0, 0.62, 0.1)
const TEXTO := Color(0.96, 0.96, 0.96)
const TEXTO_SUAVE := Color(0.7, 0.7, 0.72)
const FUNDO_PAINEL := Color(0.09, 0.1, 0.11, 0.94)
const FUNDO_BOTAO := Color(0.1, 0.25, 0.27, 0.9)

## Último modo escolhido: o JOGAR entra nele (vale durante a sessão do app).
static var ultimo_modo := "treinamento"

var _aviso: Label
var _aviso_t := 0.0


## Caminho da cena de um modo, sem trocar de cena.
static func caminho_do_modo(modo: String) -> String:
	return MODOS.get(modo, MODOS["treinamento"])


## Escolhe o modo e devolve a cena dele. Quem chama é que troca de cena.
func modo_escolhido(modo: String) -> String:
	ultimo_modo = modo
	return caminho_do_modo(modo)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var fundo := ColorRect.new()
	fundo.color = Color(0.05, 0.05, 0.06)
	_ancora(fundo, 0.0, 0.0, 1.0, 1.0)
	_monta_perfil()
	_monta_moedas()
	_monta_atalhos()
	_monta_menu()
	_monta_modos()
	_monta_barra_de_baixo()
	_aviso = Label.new()
	_aviso.visible = false
	_aviso.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso.add_theme_font_size_override("font_size", 20)
	_aviso.add_theme_color_override("font_color", ACENTO)
	_ancora(_aviso, 0.3, 0.84, 0.7, 0.9)


func _process(delta: float) -> void:
	if _aviso_t > 0.0:
		_aviso_t -= delta
		if _aviso_t <= 0.0:
			_aviso.visible = false


# ---------- montagem ----------

func _monta_perfil() -> void:
	var caixa := _painel(0.015, 0.03, 0.31, 0.2)
	_texto(caixa, "NICKNAME", 0.1, 0.1, 0.95, 0.42, 26, TEXTO)
	_texto(caixa, "Nv. 52", 0.1, 0.45, 0.6, 0.7, 16, TEXTO_SUAVE)
	var barra := ProgressBar.new()
	barra.max_value = 100
	barra.value = 60
	barra.show_percentage = false
	barra.add_theme_stylebox_override("fill", _estilo(ACENTO, ACENTO, 4, 0))
	barra.add_theme_stylebox_override("background", _estilo(Color(0.2, 0.2, 0.22), Color(0.2, 0.2, 0.22), 4, 0))
	_ancora_em(caixa, barra, 0.1, 0.76, 0.9, 0.9)


func _monta_moedas() -> void:
	_pilula(0.42, 0.04, 0.57, 0.14, "● 32.500", Color(1.0, 0.8, 0.2))
	_pilula(0.59, 0.04, 0.74, 0.14, "◆ 1.240", Color(0.4, 0.85, 1.0))


func _monta_atalhos() -> void:
	var nomes := ["AMIGOS", "MSG", "AJUSTES", "SAIR"]
	for i in nomes.size():
		var x0 := 0.8 + i * 0.05
		var b := _botao(nomes[i], x0, 0.04, x0 + 0.045, 0.16, _estilo(FUNDO_PAINEL, ACENTO, 8, 2), 11)
		match nomes[i]:
			"AJUSTES":
				b.pressed.connect(_abrir_ajustes)
			"SAIR":
				b.pressed.connect(func() -> void: get_tree().quit())
			_:
				b.pressed.connect(_em_breve.bind(nomes[i]))


func _monta_menu() -> void:
	var itens := ["LOJA", "PASSE DE BATALHA", "EVENTOS", "MISSÕES", "INVENTÁRIO", "PERSONALIZAÇÃO", "ARMAS", "COFRE"]
	for i in itens.size():
		var y0 := 0.22 + i * 0.082
		var estilo := _estilo(ACENTO, ACENTO, 8, 0) if i == 0 else _estilo(FUNDO_PAINEL, Color(0.3, 0.3, 0.32), 8, 1)
		var b := _botao(itens[i], 0.025, y0, 0.3, y0 + 0.07, estilo, 18)
		b.pressed.connect(_em_breve.bind(itens[i]))


func _monta_modos() -> void:
	_cartao(0.6, 0.20, 0.975, 0.35, "TREINAMENTO", "Campo de tiro com bot parado", "treinamento", _estilo(FUNDO_BOTAO, ACENTO, 12, 3))
	_cartao(0.6, 0.37, 0.975, 0.52, "8X8", "Mapa estilo Dust 2 · dois sites", "8x8", _estilo(FUNDO_BOTAO, ACENTO, 12, 3))
	_cartao(0.6, 0.54, 0.975, 0.69, "COMBOIO", "Caminhão e drone · partida local", "comboio", _estilo(FUNDO_BOTAO, ACENTO, 12, 3))
	var jogar := _botao("JOGAR", 0.6, 0.745, 0.975, 0.905, _estilo(ACENTO, ACENTO, 12, 0), 40)
	jogar.add_theme_color_override("font_color", Color(0.1, 0.07, 0.02))
	jogar.pressed.connect(func() -> void: _entrar(ultimo_modo))


func _monta_barra_de_baixo() -> void:
	var barra := _painel(0.02, 0.93, 0.98, 0.99)
	var nomes := ["CHAT", "CLÃ", "RANQUEADA", "TEMPORADA", "PLACAR"]
	for i in nomes.size():
		var x0 := 0.01 + i * 0.192
		var b := Button.new()
		b.text = nomes[i]
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 16)
		b.add_theme_color_override("font_color", TEXTO)
		b.pressed.connect(_em_breve.bind(nomes[i]))
		_ancora_em(barra, b, x0, 0.0, x0 + 0.19, 1.0)


# ---------- peças ----------

func _ancora(c: Control, x0: float, y0: float, x1: float, y1: float) -> Control:
	c.anchor_left = x0
	c.anchor_top = y0
	c.anchor_right = x1
	c.anchor_bottom = y1
	c.offset_left = 0.0
	c.offset_top = 0.0
	c.offset_right = 0.0
	c.offset_bottom = 0.0
	add_child(c)
	return c


## Posiciona um filho dentro de um painel (as áreas são frações do painel).
func _ancora_em(pai: Control, c: Control, x0: float, y0: float, x1: float, y1: float) -> void:
	c.anchor_left = x0
	c.anchor_top = y0
	c.anchor_right = x1
	c.anchor_bottom = y1
	c.offset_left = 0.0
	c.offset_top = 0.0
	c.offset_right = 0.0
	c.offset_bottom = 0.0
	pai.add_child(c)


func _painel(x0: float, y0: float, x1: float, y1: float) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", _estilo(FUNDO_PAINEL, ACENTO, 10, 2))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ancora(p, x0, y0, x1, y1)
	return p


func _texto(pai: Control, texto: String, x0: float, y0: float, x1: float, y1: float, tamanho: int, cor: Color) -> Label:
	var l := Label.new()
	l.text = texto
	l.add_theme_font_size_override("font_size", tamanho)
	l.add_theme_color_override("font_color", cor)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ancora_em(pai, l, x0, y0, x1, y1)
	return l


func _botao(texto: String, x0: float, y0: float, x1: float, y1: float, estilo: StyleBoxFlat, tamanho: int) -> Button:
	var b := Button.new()
	b.text = texto
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", tamanho)
	b.add_theme_color_override("font_color", TEXTO)
	for estado in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(estado, estilo)
	_ancora(b, x0, y0, x1, y1)
	return b


func _pilula(x0: float, y0: float, x1: float, y1: float, texto: String, cor: Color) -> void:
	var caixa := _painel(x0, y0, x1, y1)
	var valor := _texto(caixa, texto, 0.08, 0.1, 0.84, 0.9, 22, cor)
	valor.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	# botão de comprar mais (ainda sem loja)
	var mais := Button.new()
	mais.text = "+"
	mais.focus_mode = Control.FOCUS_NONE
	mais.add_theme_font_size_override("font_size", 20)
	mais.add_theme_color_override("font_color", Color(0.1, 0.07, 0.02))
	for estado in ["normal", "hover", "pressed", "focus"]:
		mais.add_theme_stylebox_override(estado, _estilo(ACENTO, ACENTO, 8, 0))
	_ancora_em(caixa, mais, 0.84, 0.14, 0.97, 0.86)
	mais.pressed.connect(_em_breve.bind("Loja"))


func _cartao(x0: float, y0: float, x1: float, y1: float, titulo: String, sub: String, modo: String, estilo: StyleBoxFlat) -> void:
	var b := _botao("", x0, y0, x1, y1, estilo, 10)
	_texto(b, titulo, 0.05, 0.12, 0.95, 0.58, 34, TEXTO)
	_texto(b, sub, 0.05, 0.6, 0.95, 0.9, 16, TEXTO_SUAVE)
	b.pressed.connect(_entrar.bind(modo))


func _estilo(fundo: Color, borda: Color, raio: int, largura: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fundo
	s.border_color = borda
	s.set_border_width_all(largura)
	s.set_corner_radius_all(raio)
	return s


# ---------- ações ----------

func _entrar(modo: String) -> void:
	get_tree().change_scene_to_file(modo_escolhido(modo))


func _abrir_ajustes() -> void:
	# a tela de ajustes volta para o lobby quando fechada
	get_node("/root/Settings").cena_de_volta = LOBBY
	get_tree().change_scene_to_file("res://scenes/settings.tscn")


func _em_breve(nome: String) -> void:
	_aviso.text = "%s: em breve" % nome
	_aviso.visible = true
	_aviso_t = 1.5
