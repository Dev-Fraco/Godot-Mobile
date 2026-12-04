extends Node
## Configurações globais: 60 FPS, sombras, sensibilidade (barras de 0 a 200) e modo de precisão da mira.
## Salvo em user://settings.cfg.

const FILE := "user://settings.cfg"
## Graus por pixel de arrasto para a barra em 100. Referência inicial de calibração.
const BASE_DEG_PER_PX := 0.12
## Ganho da Sensibilidade de movimento: a mesma posição da barra anda 6 vezes o ganho base (o triplo do ganho anterior, 2). A barra continua de 0 a 200.
const GANHO_MOVIMENTO := 6.0
## Opções de sensibilidade, na ordem da tela: id e nome exibido.
const OPTIONS := [
	["general", "Sensibilidade de movimento"],
	["red_dot", "Ponto vermelho"],
	["scope_2x", "Mira 2x"],
	["scope_4x", "Mira 4x"],
	["scope_8x", "Mira 8x"],
	["sens_x", "Sens X"],
	["sens_y", "Sens Y"],
	["freelook", "Olhadinha"],
]
## Valores padrão (0 a 200).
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
## Qualidade gráfica do Comboio Fantasma (ComboioQualidade.Nivel: 0 Baixo, 1 Médio, 2 Ultra). Vale na próxima partida.
var graficos: int = ComboioQualidade.nivel_inicial()
## Efeitos visuais (SHADERS E EFEITOS VISUAIS): valores de ShaderCatalog, salvos na seção [shaders].
var fx: Dictionary = {}
## Perfil de desempenho escolhido: BAIXO, EQUILIBRADO ou ALTO (PERSONALIZADO é calculado pelos valores).
var perfil := "EQUILIBRADO"
## 0 = Padrão (assistência com ou sem mira), 1 = Preciso na mira (sem assistência com mira aberta), 2 = Controle total.
var precision_mode := 0
## Pedido do menu: abrir a cena principal já no modo de edição do HUD.
var open_hud_edit := false
## Tela para onde o botão VOLTAR dos ajustes leva (quem abriu os ajustes escolhe).
var cena_de_volta := "res://scenes/lobby.tscn"


func _ready() -> void:
	Engine.max_fps = 60
	sens = DEFAULTS.duplicate()
	fx = ShaderCatalog.padroes()
	load_file()


func deg_per_px(key: String) -> float:
	return BASE_DEG_PER_PX * float(sens.get(key, 100)) / 100.0 * _ganho(key)


## Só a Sensibilidade de movimento tem o ganho. Mira, olhadinha e os eixos de tiro seguem a escala de antes.
func _ganho(key: String) -> float:
	return GANHO_MOVIMENTO if key == "general" else 1.0


## Graus por pixel de um eixo do arrasto de TIRO ("sens_x" = horizontal, "sens_y" = vertical), no contexto key.
## Sens X e Sens Y só valem para o arrasto de tiro; a movimentação normal usa deg_per_px (Sensibilidade de movimento).
## Contexto key:
## "general" (movimento), "red_dot", "scope_2x", "scope_4x", "scope_8x" (mira) ou "freelook" (olhadinha).
## Eixo relativo ao padrão (180 em X, 170 em Y): com os padrões, o valor é o mesmo de deg_per_px(key).
func deg_per_axis(axis: String, key: String) -> float:
	var norm := float(sens.get(axis, DEFAULTS[axis])) / float(DEFAULTS[axis])
	return BASE_DEG_PER_PX * float(sens.get(key, 100)) / 100.0 * norm * _ganho(key)


func save_file() -> void:
	var cfg := ConfigFile.new()
	for k in sens:
		cfg.set_value("sens", k, sens[k])
	cfg.set_value("sens", "versao", 3)     # 3: barras de 0 a 200; o movimento tem o ganho GANHO_MOVIMENTO
	cfg.set_value("graphics", "shadows", shadows_on)
	cfg.set_value("graficos", "nivel", graficos)
	cfg.set_value("aim", "mode", precision_mode)
	for k in fx:
		cfg.set_value("shaders", k, fx[k])
	cfg.set_value("shaders", "perfil", perfil)
	cfg.save(FILE)


func load_file() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(FILE) != OK:
		# primeira abertura: perfil sugerido pelo aparelho
		perfil = ShaderCatalog.perfil_inicial()
		ShaderCatalog.aplicar_perfil(fx, perfil)
		ShaderFX.aplicar(fx)
		return
	# versão 2 (APK de 3ad32e6): a movimentação estava numa barra de 0 a 400. Passa para 0 a 200, com o mesmo efeito.
	# Sem versão (antes): a barra já era de 0 a 200 e o ganho novo dobra o efeito sem alterar o valor salvo.
	var versao := int(cfg.get_value("sens", "versao", 1))
	for k in sens:
		sens[k] = cfg.get_value("sens", k, sens[k])
	if versao == 2 and cfg.has_section_key("sens", "general"):
		sens["general"] = float(sens["general"]) / 2.0
	shadows_on = cfg.get_value("graphics", "shadows", false)
	graficos = clampi(int(cfg.get_value("graficos", "nivel", graficos)), 0, ComboioQualidade.NOMES.size() - 1)
	precision_mode = cfg.get_value("aim", "mode", 0)
	for k in fx:
		fx[k] = cfg.get_value("shaders", k, fx[k])
	perfil = cfg.get_value("shaders", "perfil", ShaderCatalog.perfil_inicial())
	ShaderFX.aplicar(fx)


## Volta os efeitos visuais ao perfil EQUILIBRADO (os outros ajustes do jogo não mudam).
func restaurar_efeitos() -> void:
	fx = ShaderCatalog.padroes()
	perfil = "EQUILIBRADO"
	ShaderFX.aplicar(fx)
