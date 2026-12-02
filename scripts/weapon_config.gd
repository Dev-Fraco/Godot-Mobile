class_name WeaponConfig
extends Resource
## Atributos de uma arma. Ajustáveis no Inspetor (salve como .tres em resources/armas/).

@export var weapon_name := "AR-15"
@export var damage := 25.0
@export var fire_interval := 0.1
@export var magazine := 30
@export var reserve := 120
## Pistolas vão para o slot secundário; as demais (rifles, SMGs, espingardas, snipers) para o slot principal.
@export var is_pistol := false
## Dano por região. Se dano_cabeca / dano_membros forem maiores que zero, valem como valor absoluto; senão
## usa-se o multiplicador do dano base (corpo).
@export var dano_cabeca := -1.0
## Se maior que dano_cabeca, cada projétil da cabeça sorteia um dano entre os dois (espingarda de bomba: 45 a 60).
@export var dano_cabeca_max := -1.0
@export var dano_membros := -1.0
@export var head_multiplier := 2.5
@export var torso_multiplier := 1.0
@export var limb_multiplier := 0.75
## Projéteis por tiro (1 = bala única; espingardas têm vários) e abertura do cone de dispersão, em graus (meio-ângulo).
@export var projeteis := 1
@export var dispersao_graus := 0.0
## Alcance efetivo, em metros, medido a partir do personagem (0 = o alcance padrão do jogo). Passou dele, o projétil não acerta nada.
@export var alcance_efetivo := 0.0
## Espingardas: até esta distância todo projétil que chega ao alvo acerta. Depois, a chance cai até zero no alcance efetivo.
@export var queda_a_partir := 6.0
## Tempo entre apertar o gatilho e sair o primeiro tiro (segundos). Zero = imediato.
@export var atraso_inicial := 0.0
## Tempo de recarga (segundos). Usado pela recarga normal e pela recarga após cada tiro.
@export var tempo_recarga := 2.0
## Recarrega depois de cada tiro, mesmo com pente cheio (ex.: sniper de ferrolho: um tiro, recarga, outro tiro).
@export var recarga_apos_cada_tiro := false
## Enquanto recarrega, a mira é desligada e a câmera volta ao modo normal.
@export var sai_da_mira_na_recarga := false
## Só atira com a mira aberta (snipers): sem mira, o gatilho não dispara.
@export var exige_mira := false
## PUNHO: a "arma" da mão vazia. Não atira, não recarrega e não tem pente.
@export var punho := false
## Mira que vem montada: 0 sem mira, 2 = 2x, 3 = 4x, 4 = 8x. Snipers vêm com 8x.
@export var mira_padrao := 0
## Sem mira (espingardas): o botão MIRAR some e a arma atira só pelo quadril, sem mira montada.
@export var pode_mirar := true
## Mira montada agora (vale só para a cópia da arma que está equipada).
var mira_atual := 0
## Modelo 3D da arma (GLB) e ícone (silhueta branca para o HUD).
@export var model: PackedScene
@export var icon: Texture2D


## Arsenal completo, na ordem das amostras da estante (cada arquivo é um recurso em resources/armas/).
const CATALOGO := [
	"res://resources/armas/pistola_compacta.tres",
	"res://resources/armas/pistola_completa.tres",
	"res://resources/armas/espingarda_bomba.tres",
	"res://resources/armas/smg_compacta.tres",
	"res://resources/armas/smg_completa.tres",
	"res://resources/armas/rifle_assalto.tres",
	"res://resources/armas/rifle_batalha.tres",
	"res://resources/armas/espingarda_automatica.tres",
	"res://resources/armas/sniper.tres",
	"res://resources/armas/sniper_material.tres",
]


## Chance de um projétil que chega ao alvo a essa distância acertar: 1 até queda_a_partir, cai em linha reta e vira 0
## no alcance efetivo. Sem alcance efetivo (0), sempre 1.
func chance_de_acerto(distancia: float) -> float:
	if alcance_efetivo <= 0.0 or distancia <= queda_a_partir:
		return 1.0
	var faixa := alcance_efetivo - queda_a_partir
	if faixa <= 0.0:
		return 1.0 if distancia < alcance_efetivo else 0.0
	return clampf((alcance_efetivo - distancia) / faixa, 0.0, 1.0)


## Caixa que envolve todas as malhas de um modelo, medida no espaço do nó base (para encaixar a arma na mão ou na estante).
static func caixa_no_espaco(no: Node3D, base: Node3D) -> AABB:
	var malhas: Array = []
	_malhas(no, malhas)
	var inv := base.global_transform.affine_inverse()
	var caixa := AABB()
	for i in malhas.size():
		var mi := malhas[i] as MeshInstance3D
		var local := (inv * mi.global_transform) * mi.mesh.get_aabb()
		caixa = local if i == 0 else caixa.merge(local)
	return caixa


static func _malhas(n: Node, saida: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		saida.append(n)
	for c in n.get_children():
		_malhas(c, saida)


static func catalogo() -> Array:
	var lista: Array = []
	for p in CATALOGO:
		lista.append(load(p))
	return lista


## O PUNHO: arma de mentira que ocupa um slot da HUD quando não há arma na mão.
static func punho_item() -> WeaponConfig:
	var c := WeaponConfig.new()
	c.weapon_name = "PUNHO"
	c.punho = true
	c.magazine = 0
	c.reserve = 0
	c.damage = 0.0
	c.fire_interval = 1.0
	return c
