class_name WeaponConfig
extends Resource
## Atributos de uma arma. Ajustáveis no Inspetor (salve como .tres em resources/).

@export var weapon_name := "Rifle de treino"
@export var damage := 25.0
@export var fire_interval := 0.1
@export var magazine := 30
## Multiplicadores por região (referência inicial; a AWM usa 2,5x na cabeça na especificação).
@export var head_multiplier := 2.5
@export var torso_multiplier := 1.0
@export var limb_multiplier := 0.75
