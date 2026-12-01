class_name ShaderCatalog
extends RefCounted
## Catálogo dos efeitos visuais (SHADERS E EFEITOS VISUAIS): uma tabela só para o painel, os padrões,
## a persistência (Settings.fx) e os três perfis de desempenho. Cada efeito tem função real no jogo (ver ShaderFX).

const PERFIS := ["BAIXO", "EQUILIBRADO", "ALTO"]
const ARMAS_IDS := [
	"Pistol_Compact_West", "Pistol_Full_West", "Shotgun_Pump_West", "SMG_Compact_West", "SMG_Full_West",
	"Rifle_Assault_West", "Rifle_Battle_West", "Shotgun_Auto_West", "Sniper_Rifle_West", "Sniper_Material_West",
]
const ARMAS_NOMES := [
	"Pistola compacta", "Pistola completa", "Espingarda de bomba", "SMG compacta", "SMG completa",
	"Rifle de assalto", "Rifle de batalha", "Espingarda automática", "Sniper", "Sniper de material",
]

# Efeitos: id, secao, tipo (bool | float | color | int), padrão, mínimo, máximo, nome, descrição.
const EFEITOS := [
	["rim_on", "personagens", "bool", true, 0, 1, "Rim Light", "Luz discreta nas bordas do corpo, para destacar a silhueta."],
	["rim_cor", "personagens", "color", Color(0.55, 0.8, 1.0), 0, 1, "Cor do rim", "Cor da luz nas bordas."],
	["rim_intensidade", "personagens", "float", 0.45, 0, 1, "Intensidade do rim", "Quanto a borda fica iluminada."],
	["rim_espessura", "personagens", "float", 0.5, 0, 1, "Espessura do rim", "Faixa de borda: maior = mais larga."],
	["contorno_on", "personagens", "bool", true, 0, 1, "Outline de inimigos", "Contorno só em inimigos à vista. Nunca aparece através de paredes."],
	["contorno_cor", "personagens", "color", Color(1.0, 0.25, 0.2), 0, 1, "Cor do contorno", "Cor do contorno dos inimigos."],
	["contorno_espessura", "personagens", "float", 0.5, 0, 1, "Espessura do contorno", "Largura do contorno em volta do inimigo."],
	["flash_on", "personagens", "bool", true, 0, 1, "Hit Flash", "Piscada vermelha no personagem quando ele recebe dano."],
	["flash_cor", "personagens", "color", Color(1.0, 0.1, 0.1), 0, 1, "Cor do flash", "Cor da piscada de dano."],
	["flash_intensidade", "personagens", "float", 0.75, 0, 1, "Intensidade do flash", "Força da piscada de dano."],
	["flash_duracao", "personagens", "float", 0.18, 0.05, 0.6, "Duração do flash", "Tempo até o personagem voltar à aparência original (segundos)."],

	["metal_on", "armas", "bool", true, 0, 1, "Metal PBR", "Partes cinzas viram metal; madeira e polímero ficam não metálicos."],
	["metal_metalico", "armas", "float", 0.85, 0, 1, "Metálico", "Quanto as partes metálicas refletem como metal."],
	["metal_rugosidade", "armas", "float", 0.35, 0, 1, "Rugosidade", "Metal liso (baixo) ou fosco (alto)."],
	["metal_reflexo", "armas", "float", 0.6, 0, 1, "Intensidade da reflexão", "Força dos reflexos de luz nas armas."],
	["emissivo_on", "armas", "bool", false, 0, 1, "Emissive", "Brilho nos detalhes claros das armas. Desligado por padrão."],
	["emissivo_cor", "armas", "color", Color(0.3, 0.9, 1.0), 0, 1, "Cor do brilho", "Cor do brilho dos detalhes."],
	["emissivo_intensidade", "armas", "float", 0.4, 0, 1, "Intensidade do brilho", "Força do brilho."],

	["pedra_intensidade", "parede", "float", 0.85, 0, 1, "Intensidade da textura", "Contraste e cor da pedra."],
	["pedra_metalico", "parede", "float", 0.0, 0, 1, "Metálico da pedra", "Pedra é não metálica: o padrão é 0."],
	["pedra_rugosidade", "parede", "float", 0.9, 0, 1, "Rugosidade da pedra", "Pedra fosca: quanto maior, menos reflexo."],
	["normal_on", "parede", "bool", true, 0, 1, "Normal Map", "Relevo das pedras com a textura de normais."],
	["normal_forca", "parede", "float", 1.0, 0, 2, "Força do relevo", "Intensidade do relevo do normal map."],
	["musgo_on", "parede", "bool", true, 0, 1, "Moss Shader", "Musgo nas partes baixas da parede, em manchas irregulares."],
	["musgo_cor", "parede", "color", Color(0.36, 0.46, 0.18), 0, 1, "Cor do musgo", "Cor do musgo."],
	["musgo_intensidade", "parede", "float", 0.6, 0, 1, "Intensidade do musgo", "Quanto de musgo aparece."],
	["rachadura_on", "parede", "bool", true, 0, 1, "Crack Shader", "Rachaduras que surgem conforme a parede perde vida."],
	["rachadura_intensidade", "parede", "float", 0.7, 0, 1, "Intensidade das rachaduras", "Força das rachaduras."],
	["preview_on", "parede", "bool", true, 0, 1, "Placement Shader", "Prévia verde (pode construir) ou vermelha (inválido) ao posicionar."],
	["preview_alfa", "parede", "float", 0.55, 0.2, 1.0, "Transparência da prévia", "Quanto a prévia da parede aparece."],
	["dano_on", "parede", "bool", true, 0, 1, "Damage Shader", "Desgaste, sujeira e lascas conforme a vida diminui."],
	["dano_intensidade", "parede", "float", 0.7, 0, 1, "Intensidade do desgaste", "Força do desgaste proporcional à vida perdida."],

	["preview_pontilhado", "android", "bool", false, 0, 1, "Prévia sem transparência", "Prévia em pontos, sem mistura de cores: mais leve na GPU do celular."],
	["glow_on", "android", "bool", false, 0, 1, "Brilho de tela (glow)", "Efeito de tela inteira: é o mais caro e fica só no perfil ALTO."],
	["rastros_max", "android", "int", 10, 2, 30, "Rastros de tiro simultâneos", "Quantos rastros de bala podem existir ao mesmo tempo."],
	["ajuste_automatico", "android", "bool", true, 0, 1, "Ajuste automático de carga", "Se o FPS cair, reduz rastros e contornos; volta quando o FPS melhora."],
]

# Valores de cada perfil (chaves que o perfil controla). Os padrões são os do perfil EQUILIBRADO.
const PERFIL_VALORES := {
	"BAIXO": {"rim_on": false, "rim_intensidade": 0.3, "contorno_espessura": 0.25, "flash_intensidade": 0.6,
		"metal_reflexo": 0.3, "emissivo_on": false, "emissivo_intensidade": 0.2, "normal_on": false,
		"musgo_on": false, "rachadura_intensidade": 0.5, "preview_pontilhado": true, "dano_intensidade": 0.5,
		"glow_on": false, "rastros_max": 4, "ajuste_automatico": true},
	"EQUILIBRADO": {"rim_on": true, "rim_intensidade": 0.45, "contorno_espessura": 0.5, "flash_intensidade": 0.75,
		"metal_reflexo": 0.6, "emissivo_on": false, "emissivo_intensidade": 0.4, "normal_on": true,
		"musgo_on": true, "rachadura_intensidade": 0.7, "preview_pontilhado": false, "dano_intensidade": 0.7,
		"glow_on": false, "rastros_max": 10, "ajuste_automatico": true},
	"ALTO": {"rim_on": true, "rim_intensidade": 0.7, "contorno_espessura": 0.75, "flash_intensidade": 1.0,
		"metal_reflexo": 0.85, "emissivo_on": true, "emissivo_intensidade": 0.8, "normal_on": true,
		"musgo_on": true, "rachadura_intensidade": 0.9, "preview_pontilhado": false, "dano_intensidade": 0.9,
		"glow_on": true, "rastros_max": 24, "ajuste_automatico": false},
}


## Entrada do catálogo de um efeito (dicionário: id, secao, tipo, padrao, minimo, maximo, nome, desc).
static func entrada(id: String) -> Dictionary:
	for e in EFEITOS:
		if e[0] == id:
			return {"id": e[0], "secao": e[1], "tipo": e[2], "padrao": e[3], "minimo": e[4], "maximo": e[5], "nome": e[6], "desc": e[7]}
	for i in ARMAS_IDS.size():
		if id == "emissivo_" + ARMAS_IDS[i]:
			return {"id": id, "secao": "armas_emissivo", "tipo": "bool", "padrao": false, "minimo": 0, "maximo": 1,
				"nome": ARMAS_NOMES[i], "desc": "Brilho nesta arma."}
	return {}


## Valores padrão de todos os efeitos (perfil EQUILIBRADO).
static func padroes() -> Dictionary:
	var d := {}
	for e in EFEITOS:
		d[e[0]] = e[3]
	for i in ARMAS_IDS.size():
		d["emissivo_" + ARMAS_IDS[i]] = false
	for k in PERFIL_VALORES["EQUILIBRADO"]:
		d[k] = PERFIL_VALORES["EQUILIBRADO"][k]
	return d


## Copia os valores do perfil para o dicionário de efeitos (o resto fica como está).
static func aplicar_perfil(fx: Dictionary, nome: String) -> void:
	if not PERFIL_VALORES.has(nome):
		return
	for k in PERFIL_VALORES[nome]:
		fx[k] = PERFIL_VALORES[nome][k]


## Nome do perfil que casa com os valores atuais, ou PERSONALIZADO se algum valor foi mudado à mão.
static func perfil_de(fx: Dictionary) -> String:
	for nome in PERFIS:
		var casa := true
		for k in PERFIL_VALORES[nome]:
			if not _igual(fx.get(k), PERFIL_VALORES[nome][k]):
				casa = false
				break
		if casa:
			return nome
	return "PERSONALIZADO"


static func _igual(a: Variant, b: Variant) -> bool:
	if a is float or b is float:
		return absf(float(a) - float(b)) < 0.0001
	return a == b


## ALTO só é oferecido quando o aparelho tem núcleos de sobra (critério simples e verificável: 6 ou mais núcleos).
static func dispositivo_suporta_alto() -> bool:
	return OS.get_processor_count() >= 6


## Perfil sugerido na primeira abertura: ALTO se o aparelho suporta, senão EQUILIBRADO. BAIXO em aparelhos fracos.
static func perfil_inicial() -> String:
	var n := OS.get_processor_count()
	if n <= 2:
		return "BAIXO"
	if dispositivo_suporta_alto():
		return "ALTO"
	return "EQUILIBRADO"
