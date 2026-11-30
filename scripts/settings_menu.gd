extends Control
## Configurações: sensibilidades (barras de 0 a 200), modo de precisão da mira, sombras e editor do HUD.

const ROWS := [
	["general", "Sensibilidade de movimento"],
	["red_dot", "Ponto vermelho"],
	["scope_2x", "Mira 2x"],
	["scope_4x", "Mira 4x"],
	["scope_8x", "Mira 8x (sniper)"],
	["freelook", "Olhadinha"],
]
const PRECISION := ["Padrão (assistência com e sem mira)", "Preciso na mira (sem assistência com mira)", "Controle total (sem assistência)"]

var _labels := {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var st := get_node("/root/Settings")
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 40
	box.offset_top = 30
	box.offset_right = -40
	box.offset_bottom = -30
	box.add_theme_constant_override("separation", 10)
	add_child(box)

	var title := Label.new()
	title.text = "CONFIGURAÇÕES"
	title.add_theme_font_size_override("font_size", 30)
	box.add_child(title)

	for row in ROWS:
		var key: String = row[0]
		var line := HBoxContainer.new()
		box.add_child(line)
		var name_label := Label.new()
		name_label.text = row[1]
		name_label.custom_minimum_size = Vector2(300, 0)
		line.add_child(name_label)
		var slider := HSlider.new()
		slider.min_value = 0
		slider.max_value = 200
		slider.step = 1
		slider.value = float(st.sens.get(key, 100))
		slider.custom_minimum_size = Vector2(420, 36)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(slider)
		var value_label := Label.new()
		value_label.text = str(int(slider.value))
		value_label.custom_minimum_size = Vector2(50, 0)
		line.add_child(value_label)
		slider.value_changed.connect(func(v: float) -> void:
			st.sens[key] = v
			value_label.text = str(int(v)))

	var sep := HSeparator.new()
	box.add_child(sep)

	var prec := OptionButton.new()
	for i in PRECISION.size():
		prec.add_item(PRECISION[i], i)
	prec.select(st.precision_mode)
	prec.item_selected.connect(func(i: int) -> void: st.precision_mode = i)
	box.add_child(prec)

	var shadows := CheckButton.new()
	shadows.text = "Sombras (desligadas são mais leves)"
	shadows.button_pressed = st.shadows_on
	shadows.toggled.connect(func(on: bool) -> void: st.shadows_on = on)
	box.add_child(shadows)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 16)
	box.add_child(buttons)
	var hud_btn := Button.new()
	hud_btn.text = "EDITAR HUD"
	hud_btn.custom_minimum_size = Vector2(220, 56)
	hud_btn.pressed.connect(func() -> void:
		st.save_file()
		st.open_hud_edit = true
		get_tree().change_scene_to_file("res://scenes/main.tscn"))
	buttons.add_child(hud_btn)
	var back := Button.new()
	back.text = "VOLTAR"
	back.custom_minimum_size = Vector2(220, 56)
	back.pressed.connect(func() -> void:
		st.save_file()
		get_tree().change_scene_to_file("res://scenes/main.tscn"))
	buttons.add_child(back)
