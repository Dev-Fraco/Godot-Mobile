class_name VisualBoost
extends Node
## Experimento: amplia só o ramo visual de um personagem para ele ficar com tamanho mínimo na tela.
## Não toca no CharacterBody, nos hitboxes nem em nada replicado: muda só a escala do nó 'visual' (pivô nos pés).
## Só amplia com linha de visão livre até o personagem: quem está atrás de parede ou obstáculo não é ampliado.

const OCCLUDERS := 1 | 16     # ambiente e muralha/gel (hitboxes e jogador não bloqueiam)

@export var visual: Node3D            # ramo visual do personagem (filho direto da raiz); nunca o corpo nem as hitboxes
@export var body_h := 1.8             # altura de pé do corpo (postura em pé)
@export var min_px_frac := 0.04       # tamanho mínimo: fração da altura da tela
@export var max_scale := 2.0          # teto da ampliação
var camera: Camera3D
var enabled := true
var last_scale := 1.0


func _process(_delta: float) -> void:
	if camera == null or visual == null:
		return
	var s := 1.0
	if enabled:
		var vp_h := camera.get_viewport().get_visible_rect().size.y
		var from := camera.global_position
		var to := visual.global_position + Vector3(0.0, body_h * 0.5, 0.0)
		if EnemyVisibility.clear_line(visual.get_world_3d().direct_space_state, from, to, OCCLUDERS):
			s = EnemyVisibility.scale_for_min_px(body_h, from.distance_to(to), camera.fov, vp_h, min_px_frac * vp_h, max_scale)
	visual.scale = Vector3.ONE * s
	last_scale = s
