class_name PainelShaders
extends Control
## Painel SHADERS E EFEITOS VISUAIS (aberto pela aba Gráficos). Cada controle aplica na hora (ShaderFX) e é salvo
## ao voltar (_st.save_file). Perfis BAIXO, EQUILIBRADO e ALTO; a partir daí, qualquer ajuste vira PERSONALIZADO.

const SECOES := [
	["personagens", "PERSONAGENS"],
	["armas", "ARMAS"],
	["armas_emissivo", "EMISSIVO POR ARMA (ativação individual)"],
	["parede", "PAREDE DE PROTEÇÃO"],
	["android", "DESEMPENHO NO ANDROID"],
]
## Texto informativo das otimizações que são automáticas (não têm controle, mas estão aplicadas e são verificáveis).
const AUTOMATICO := [
	"Otimização de shaders: instruções simples, sem laços e sem cálculo por pixel desnecessário.",
	"Compartilhamento de materiais: um shader por tipo; dano, flash e validade são parâmetros de cada instância.",
	"Memória: materiais em cache (sem criar a cada quadro); a prévia da parede é liberada ao cancelar ou confirmar.",
	"Renderização: Forward Mobile preservado (nenhuma troca automática; sem recursos exclusivos do Forward+).",
	"Texturas: mipmaps e compressão VRAM (ETC2/ASTC no Android) aplicados na importação dos arquivos.",
]

var _controles := {}
var _valores := {}
var _st: Node
var _perfil_btn: OptionButton
var _perfil_texto: Label


func _ready() -> void:
	_st = get_node("/root/Settings")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var fundo := ColorRect.new()
	fundo.color = Color(0.05, 0.05, 0.06, 0.97)
	fundo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fundo)
	var raiz := VBoxContainer.new()
	raiz.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for lado in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		raiz.add_theme_constant_override(lado, 24)
	add_child(raiz)

	var titulo := Label.new()
	titulo.text = "SHADERS E EFEITOS VISUAIS"
	titulo.add_theme_font_size_override("font_size", 32)
	raiz.add_child(titulo)

	var barra := HBoxContainer.new()
	barra.add_theme_constant_override("separation", 14)
	raiz.add_child(barra)
	var rotulo := Label.new()
	rotulo.text = "Perfil de desempenho:"
	barra.add_child(rotulo)
	_perfil_btn = OptionButton.new()
	for nome in ShaderCatalog.PERFIS:
		_perfil_btn.add_item(nome)
	_perfil_btn.set_item_disabled(ShaderCatalog.PERFIS.find("ALTO"), not ShaderCatalog.dispositivo_suporta_alto())
	_perfil_btn.item_selected.connect(_escolher_perfil)
	barra.add_child(_perfil_btn)
	_perfil_texto = Label.new()
	_perfil_texto.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	barra.add_child(_perfil_texto)
	var restaurar := Button.new()
	restaurar.text = "RESTAURAR PADRÃO"
	restaurar.pressed.connect(_restaurar)
	barra.add_child(restaurar)
	var voltar := Button.new()
	voltar.text = "VOLTAR"
	voltar.pressed.connect(_voltar)
	barra.add_child(voltar)

	var rolagem := ScrollContainer.new()
	rolagem.size_flags_vertical = Control.SIZE_EXPAND_FILL
	raiz.add_child(rolagem)
	var lista := VBoxContainer.new()
	lista.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lista.add_theme_constant_override("separation", 6)
	rolagem.add_child(lista)
	for secao in SECOES:
		var cab := Label.new()
		cab.text = secao[1]
		cab.add_theme_font_size_override("font_size", 22)
		cab.add_theme_color_override("font_color", Color(1.0, 0.8, 0.2))
		lista.add_child(cab)
		if secao[0] == "armas_emissivo":
			for id in ShaderCatalog.ARMAS_IDS:
				_linha(lista, "emissivo_" + id)
		else:
			for e in ShaderCatalog.EFEITOS:
				if e[1] == secao[0]:
					_linha(lista, e[0])
		if secao[0] == "android":
			for texto in AUTOMATICO:
				var t := Label.new()
				t.text = "• " + texto
				t.autowrap_mode = TextServer.AUTOWRAP_WORD
				t.add_theme_font_size_override("font_size", 16)
				t.add_theme_color_override("font_color", Color(0.7, 0.85, 0.75))
				lista.add_child(t)
	_sincronizar()


## Uma linha: nome, controle (interruptor, barra ou cor) e descrição curta.
func _linha(pai: Control, id: String) -> void:
	var e := ShaderCatalog.entrada(id)
	var caixa := VBoxContainer.new()
	var linha := HBoxContainer.new()
	linha.add_theme_constant_override("separation", 12)
	var nome := Label.new()
	nome.text = str(e["nome"])
	nome.custom_minimum_size = Vector2(300, 0)
	linha.add_child(nome)
	var tipo := str(e["tipo"])
	if tipo == "bool":
		var c := CheckButton.new()
		c.toggled.connect(func(ligado: bool) -> void: _mudar(id, ligado))
		linha.add_child(c)
		_controles[id] = c
	elif tipo == "color":
		var c := ColorPickerButton.new()
		c.custom_minimum_size = Vector2(160, 40)
		c.color_changed.connect(func(cor: Color) -> void: _mudar(id, cor))
		linha.add_child(c)
		_controles[id] = c
	else:
		var s := HSlider.new()
		s.min_value = float(e["minimo"])
		s.max_value = float(e["maximo"])
		s.step = 1.0 if tipo == "int" else 0.01
		s.custom_minimum_size = Vector2(320, 0)
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var v := Label.new()
		v.custom_minimum_size = Vector2(70, 0)
		s.value_changed.connect(func(x: float) -> void:
			v.text = _formatar(x, tipo)
			_mudar(id, int(round(x)) if tipo == "int" else x))
		linha.add_child(s)
		linha.add_child(v)
		_controles[id] = s
		_valores[id] = v
	caixa.add_child(linha)
	var desc := Label.new()
	desc.text = str(e["desc"])
	desc.add_theme_font_size_override("font_size", 16)
	desc.add_theme_color_override("font_color", Color(0.6, 0.6, 0.65))
	caixa.add_child(desc)
	pai.add_child(caixa)


func _formatar(x: float, tipo: String) -> String:
	return str(int(round(x))) if tipo == "int" else "%.2f" % x


## Muda um efeito: guarda, aplica na hora e atualiza o nome do perfil (vira PERSONALIZADO se foi ajustado à mão).
func _mudar(id: String, v: Variant) -> void:
	_st.fx[id] = v
	ShaderFX.aplicar(_st.fx)
	_atualizar_texto_perfil()


func _escolher_perfil(i: int) -> void:
	var nome: String = ShaderCatalog.PERFIS[i]
	ShaderCatalog.aplicar_perfil(_st.fx, nome)
	_st.perfil = nome
	ShaderFX.aplicar(_st.fx)
	_sincronizar()


func _restaurar() -> void:
	_st.restaurar_efeitos()
	_sincronizar()


func _voltar() -> void:
	_st.save_file()
	queue_free()


## Reflete os valores atuais nos controles (sem disparar as mudanças de novo).
func _sincronizar() -> void:
	for id in _controles:
		var c: Object = _controles[id]
		var valor: Variant = _st.fx.get(id)
		c.set_block_signals(true)
		if c is CheckButton:
			(c as CheckButton).button_pressed = bool(valor)
		elif c is ColorPickerButton:
			(c as ColorPickerButton).color = valor as Color
		elif c is HSlider:
			(c as HSlider).value = float(valor)
			var v := _valores[id] as Label
			v.text = _formatar(float(valor), "int" if id == "rastros_max" else "float")
		c.set_block_signals(false)
	var atual := ShaderCatalog.perfil_de(_st.fx)
	_perfil_btn.set_block_signals(true)
	var idx := ShaderCatalog.PERFIS.find(atual)
	if idx >= 0:
		_perfil_btn.select(idx)
	_perfil_btn.set_block_signals(false)
	_atualizar_texto_perfil()


func _atualizar_texto_perfil() -> void:
	var atual := ShaderCatalog.perfil_de(_st.fx)
	if atual == "PERSONALIZADO":
		_perfil_texto.text = "PERSONALIZADO (ajustado à mão a partir de %s)" % _st.perfil
	else:
		_perfil_texto.text = "Perfil atual: %s" % atual
