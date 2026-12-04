extends Control
## Configurações sobre a arte do menu (assets/settings/fundo_configuracoes.png).
## Coordenadas da arte (1870x841): os controles reais ficam sobre as áreas da imagem; o toque usa o mesmo caminho dos demais controles.
## Abas: SENSIBILIDADE (barras), CONTROLES (modo de mira), GRÁFICOS (sombras), EXIBIÇÃO, ÁUDIO, SOBRE, EDITAR HUD.

const SettingsScript := preload("res://scripts/settings.gd")
const ART := "res://assets/settings/fundo_configuracoes.png"
const W := 1870.0
const H := 841.0
# posição (y) do trilho de cada opção, na ordem de Settings.OPTIONS (a ordem e os nomes vêm de lá)
const ROW_Y := [205.0, 263.0, 321.0, 380.0, 438.0, 496.0, 552.0, 614.0]
const TRACK_X0 := 785.0
const TRACK_X1 := 1682.0
const VALUE_X0 := 1708.0
const VALUE_X1 := 1808.0
# áreas das abas (x0, y0, x1, y1) e dos botões de baixo
const TABS := {
	"sensibilidade": [25, 140, 320, 218],
	"controles": [33, 226, 318, 298],
	"exibicao": [33, 305, 318, 368],
	"audio": [33, 374, 318, 441],
	"graficos": [33, 448, 318, 515],
	"editar_hud": [33, 522, 318, 590],
	"sobre": [33, 597, 318, 662],
}
const BTN_HUD := [383, 706, 744, 778]
const BTN_VOLTAR := [786, 706, 1121, 778]
const PANEL := [365, 105, 1840, 665]
const PRECISION := ["Padrão (assistência com e sem mira)", "Preciso na mira (sem assistência com mira)", "Controle total (sem assistência)"]
const NOTA_GRAFICOS := "Baixo: como era. Médio: texturas reais e gramado, sem shader (o mais estável). Ultra: tudo, com chão molhado e sombras (o mais pesado). Vale na próxima partida."

var _canvas: Control
var _sens_nodes := []
var _panel_nodes := []
var _highlight: ColorRect
var _tab := "sensibilidade"
var _st: Node


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_st = get_node("/root/Settings")
	var fundo := ColorRect.new()
	fundo.color = Color(0, 0, 0)
	fundo.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(fundo)
	var ratio := AspectRatioContainer.new()
	ratio.ratio = W / H
	ratio.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(ratio)
	_canvas = Control.new()
	ratio.add_child(_canvas)

	var arte := TextureRect.new()
	arte.texture = load(ART)
	arte.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	arte.stretch_mode = TextureRect.STRETCH_SCALE
	arte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(arte, 0, 0, W, H)

	_build_sensibilidade()
	_build_painel_outros()
	_build_abas()
	_build_botoes()
	_show_tab("sensibilidade")


## Coloca um controle na área (x0, y0, x1, y1) da arte; em frações, escala com a tela.
func _place(c: Control, x0: float, y0: float, x1: float, y1: float) -> void:
	c.set_anchors_preset(Control.PRESET_TOP_LEFT)
	c.anchor_left = x0 / W
	c.anchor_top = y0 / H
	c.anchor_right = x1 / W
	c.anchor_bottom = y1 / H
	c.offset_left = 0
	c.offset_top = 0
	c.offset_right = 0
	c.offset_bottom = 0
	_canvas.add_child(c)


func _build_sensibilidade() -> void:
	var knob := _knob_texture()
	var opcoes: Array = SettingsScript.OPTIONS
	assert(opcoes.size() == ROW_Y.size(), "uma posição de trilho para cada opção")
	for i in opcoes.size():
		var key: String = opcoes[i][0]
		var yc: float = ROW_Y[i]
		# faixa escura atrás da barra: esconde a bolinha e o trilho que a arte desenhou (a barra real é desenhada por cima)
		var fundo_barra := ColorRect.new()
		fundo_barra.color = Color(0.05, 0.05, 0.06, 1.0)
		fundo_barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_place(fundo_barra, TRACK_X0 - 14, yc - 22, TRACK_X1 + 14, yc + 22)
		_sens_nodes.append(fundo_barra)
		var slider := HSlider.new()
		slider.min_value = 0
		slider.max_value = 200
		slider.step = 1
		slider.value = float(_st.sens.get(key, 100))
		slider.focus_mode = Control.FOCUS_NONE
		slider.add_theme_stylebox_override("slider", _flat(Color(0.05, 0.05, 0.06, 1.0), 6))
		slider.add_theme_stylebox_override("grabber_area", _flat(Color(1.0, 0.8, 0.1), 6))
		slider.add_theme_stylebox_override("grabber_area_highlight", _flat(Color(1.0, 0.86, 0.2), 6))
		slider.add_theme_icon_override("grabber", knob)
		slider.add_theme_icon_override("grabber_highlight", knob)
		_place(slider, TRACK_X0 - 14, yc - 28, TRACK_X1 + 14, yc + 28)
		var valor := Label.new()
		valor.text = str(int(slider.value))
		valor.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		valor.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		valor.add_theme_font_size_override("font_size", 26)
		valor.add_theme_color_override("font_color", Color(1, 1, 1))
		valor.add_theme_stylebox_override("normal", _flat(Color(0.07, 0.07, 0.08, 1.0), 6))
		valor.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_place(valor, VALUE_X0, yc - 22, VALUE_X1, yc + 22)
		slider.value_changed.connect(func(v: float) -> void:
			_st.sens[key] = v
			valor.text = str(int(v)))
		slider.drag_ended.connect(func(_mudou: bool) -> void: _st.save_file())   # salva ao soltar a barra
		_sens_nodes.append(slider)
		_sens_nodes.append(valor)


## Painéis das outras abas: ocupam a área direita da arte (com fundo escuro e título).
func _build_painel_outros() -> void:
	var fundo := ColorRect.new()
	fundo.color = Color(0.06, 0.06, 0.07, 0.97)
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(fundo, PANEL[0], PANEL[1], PANEL[2], PANEL[3])
	_panel_nodes.append(fundo)

	var titulo := Label.new()
	titulo.name = "titulo"
	titulo.add_theme_font_size_override("font_size", 34)
	titulo.add_theme_color_override("font_color", Color(1, 1, 1))
	titulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(titulo, PANEL[0] + 30, PANEL[1] + 14, PANEL[2] - 30, PANEL[1] + 54)
	_panel_nodes.append(titulo)

	var prec := OptionButton.new()
	for i in PRECISION.size():
		prec.add_item(PRECISION[i], i)
	prec.select(_st.precision_mode)
	prec.item_selected.connect(func(i: int) -> void: _st.precision_mode = i)
	prec.add_theme_font_size_override("font_size", 24)
	_place(prec, PANEL[0] + 60, 260, PANEL[0] + 900, 330)
	prec.name = "precisao"
	_panel_nodes.append(prec)

	var sombras := CheckButton.new()
	sombras.text = "Sombras (desligadas são mais leves)"
	sombras.add_theme_font_size_override("font_size", 24)
	sombras.button_pressed = _st.shadows_on
	sombras.toggled.connect(func(on: bool) -> void: _st.shadows_on = on)
	_place(sombras, PANEL[0] + 60, 354, PANEL[0] + 900, 414)
	sombras.name = "sombras"
	_panel_nodes.append(sombras)

	# qualidade gráfica do Comboio Fantasma: Baixo, Médio e Ultra (vale na próxima partida)
	var qualidade := OptionButton.new()
	for i in ComboioQualidade.NOMES.size():
		qualidade.add_item(ComboioQualidade.NOMES[i], i)
	qualidade.select(_st.graficos)
	qualidade.add_theme_font_size_override("font_size", 24)
	qualidade.item_selected.connect(func(i: int) -> void:
		_st.graficos = i
		_st.save_file())
	_place(qualidade, PANEL[0] + 60, 210, PANEL[0] + 900, 280)
	qualidade.name = "qualidade"
	_panel_nodes.append(qualidade)

	var nota := Label.new()
	nota.name = "nota_graficos"
	nota.text = NOTA_GRAFICOS
	nota.add_theme_font_size_override("font_size", 22)
	nota.add_theme_color_override("font_color", Color(0.85, 0.85, 0.9))
	nota.autowrap_mode = TextServer.AUTOWRAP_WORD
	nota.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(nota, PANEL[0] + 60, 272, PANEL[2] - 60, 342)
	_panel_nodes.append(nota)

	var shaders := Button.new()
	shaders.text = "SHADERS E EFEITOS VISUAIS"
	shaders.add_theme_font_size_override("font_size", 24)
	shaders.focus_mode = Control.FOCUS_NONE
	shaders.pressed.connect(_abrir_shaders)
	_place(shaders, PANEL[0] + 60, 430, PANEL[0] + 900, 500)
	shaders.name = "shaders"
	_panel_nodes.append(shaders)

	var texto := Label.new()
	texto.name = "texto"
	texto.add_theme_font_size_override("font_size", 24)
	texto.add_theme_color_override("font_color", Color(0.85, 0.85, 0.9))
	texto.autowrap_mode = TextServer.AUTOWRAP_WORD
	texto.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(texto, PANEL[0] + 60, 200, PANEL[2] - 60, PANEL[3] - 40)
	_panel_nodes.append(texto)


func _build_abas() -> void:
	_highlight = ColorRect.new()
	_highlight.color = Color(1.0, 0.8, 0.1, 0.22)
	_highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.add_child(_highlight)
	for id in TABS:
		var r: Array = TABS[id]
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void:
			if id == "editar_hud":
				_abrir_editor_hud()
			else:
				_show_tab(id))
		_place(b, r[0], r[1], r[2], r[3])


func _build_botoes() -> void:
	var hud := Button.new()
	hud.flat = true
	hud.focus_mode = Control.FOCUS_NONE
	hud.pressed.connect(func() -> void: _abrir_editor_hud())
	_place(hud, BTN_HUD[0], BTN_HUD[1], BTN_HUD[2], BTN_HUD[3])
	var voltar := Button.new()
	voltar.flat = true
	voltar.focus_mode = Control.FOCUS_NONE
	voltar.pressed.connect(func() -> void:
		_st.save_file()
		get_tree().change_scene_to_file(_st.cena_de_volta))
	_place(voltar, BTN_VOLTAR[0], BTN_VOLTAR[1], BTN_VOLTAR[2], BTN_VOLTAR[3])


func _show_tab(id: String) -> void:
	_tab = id
	var sens := id == "sensibilidade"
	for n in _sens_nodes:
		(n as Control).visible = sens
	for n in _panel_nodes:
		(n as Control).visible = not sens
	if not sens:
		var titulo := _panel_titulo(id)
		var texto := _find_panel("texto") as Label
		var prec := _find_panel("precisao") as Control
		var sombras := _find_panel("sombras") as Control
		var shaders := _find_panel("shaders") as Control
		shaders.visible = id == "graficos"
		prec.visible = id == "controles"
		sombras.visible = id == "graficos"
		(_find_panel("qualidade") as Control).visible = id == "graficos"
		(_find_panel("nota_graficos") as Control).visible = id == "graficos"
		texto.visible =id != "controles" and id != "graficos"
		texto.text = _texto_aba(id)
		(_find_panel("titulo") as Label).text = titulo
	var r: Array = TABS[id]
	_highlight.anchor_left = r[0] / W
	_highlight.anchor_top = r[1] / H
	_highlight.anchor_right = r[2] / W
	_highlight.anchor_bottom = r[3] / H
	_highlight.offset_left = 0
	_highlight.offset_top = 0
	_highlight.offset_right = 0
	_highlight.offset_bottom = 0


## Abre o painel SHADERS E EFEITOS VISUAIS sobre o menu (volta ao menu com VOLTAR).
func _abrir_shaders() -> void:
	var painel := PainelShaders.new()
	add_child(painel)


func _find_panel(nome: String) -> Node:
	for n in _panel_nodes:
		if (n as Node).name == nome:
			return n
	return null


func _panel_titulo(id: String) -> String:
	match id:
		"controles": return "CONTROLES"
		"graficos": return "GRÁFICOS"
		"exibicao": return "EXIBIÇÃO"
		"audio": return "ÁUDIO"
		"sobre": return "SOBRE"
	return ""


func _texto_aba(id: String) -> String:
	match id:
		"exibicao": return "Opções de exibição: em breve."
		"audio": return "Opções de áudio: em breve."
		"sobre": return "Sem Limites – Battle Royale\nProtótipo tático para celular (Godot 4.6)."
	return ""


func _abrir_editor_hud() -> void:
	_st.save_file()
	_st.open_hud_edit = true
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _flat(cor: Color, raio: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = cor
	sb.set_corner_radius_all(raio)
	sb.content_margin_top = 7
	sb.content_margin_bottom = 7
	return sb


## Bolinha prateada para o cursor do slider (gerada em código, sem arte de terceiros).
func _knob_texture() -> Texture2D:
	var n := 40
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := (n - 1) * 0.5
	for y in n:
		for x in n:
			var d := Vector2(x - c, y - c).length()
			if d <= c:
				var t := clampf(d / c, 0.0, 1.0)
				img.set_pixel(x, y, Color(0.95, 0.95, 0.97).lerp(Color(0.55, 0.56, 0.6), t * t))
	return ImageTexture.create_from_image(img)
