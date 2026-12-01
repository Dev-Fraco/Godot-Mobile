class_name WeaponConfig
extends Resource
## Atributos de uma arma. Ajustáveis no Inspetor (salve como .tres em resources/armas/).

@export var weapon_name := "Rifle de assalto"
@export var damage := 25.0
@export var fire_interval := 0.1
@export var magazine := 30
@export var reserve := 120
## Pistolas vão para o slot secundário; as demais (rifles, SMGs, espingardas, snipers) para o slot principal.
@export var is_pistol := false
## Multiplicadores por região (cabeça, torso, membros).
@export var head_multiplier := 2.5
@export var torso_multiplier := 1.0
@export var limb_multiplier := 0.75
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
