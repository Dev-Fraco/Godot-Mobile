extends Node
## Configurações globais: 60 FPS, sombras, sensibilidade (barras de 0 a 200) e modo de precisão da mira.
## Salvo em user://settings.cfg.

const FILE := "user://settings.cfg"
## Graus por pixel de arrasto para a barra em 100. Referência inicial de calibração.
const BASE_DEG_PER_PX := 0.12
## Valores base sugeridos pela especificação (0 a 200).
const DEFAULTS := {
	"general": 180,
	"red_dot": 170,
	"scope_2x": 155,
	"scope_4x": 145,
	"scope_8x": 95,
	"sens_x": 180,
	"sens_y": 170,
	"freelook": 130,
}

var sens: Dictionary = {}
var shadows_on := false
## 0 = Padrão (assistência com ou sem mira), 1 = Preciso na mira (sem assistência com mira aberta), 2 = Controle total.
var precision_mode := 0
## Pedido do menu: abrir a cena principal já no modo de edição do HUD.
var open_hud_edit := false


func _ready() -> void:
	Engine.max_fps = 60
	sens = DEFAULTS.duplicate()
	load_file()


func deg_per_px(key: String) -> float:
	return BASE_DEG_PER_PX * float(sens.get(key, 100)) / 100.0


## Graus por pixel do arrasto de tiro num eixo ("sens_x" ou "sens_y"), escalado pela sensibilidade da mira em uso (key).
## Com sens_x igual a "general" e key "general", dá o mesmo valor que deg_per_px("general").
func deg_per_px_fire(axis: String, key: String) -> float:
	var ref := maxf(float(sens.get("general", 180)), 1.0)
	return BASE_DEG_PER_PX * float(sens.get(axis, 100)) / 100.0 * float(sens.get(key, 100)) / ref


func save_file() -> void:
	var cfg := ConfigFile.new()
	for k in sens:
		cfg.set_value("sens", k, sens[k])
	cfg.set_value("graphics", "shadows", shadows_on)
	cfg.set_value("aim", "mode", precision_mode)
	cfg.save(FILE)


func load_file() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(FILE) != OK:
		return
	for k in sens:
		sens[k] = cfg.get_value("sens", k, sens[k])
	shadows_on = cfg.get_value("graphics", "shadows", false)
	precision_mode = cfg.get_value("aim", "mode", 0)
