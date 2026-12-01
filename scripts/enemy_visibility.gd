class_name EnemyVisibility
extends RefCounted
## Matemática da câmera com perspectiva comprimida e do tamanho mínimo aparente (experimento; não é usada no jogo ainda).
## Perspectiva comprimida: FOV mais estreito e câmera mais longe, com a mesma altura do jogador na tela.
## Os ângulos são o FOV vertical (Camera3D.fov com keep_aspect KEEP_HEIGHT).

const REF_FOV := 70.0    # FOV atual da câmera
const REF_ARM := 3.2     # distância atual do braço da câmera


## Distância do braço que mantém a altura do jogador na tela com o novo FOV.
static func compressed_arm(fov_new: float, fov_ref: float = REF_FOV, arm_ref: float = REF_ARM) -> float:
	return arm_ref * tan(deg_to_rad(fov_ref) * 0.5) / tan(deg_to_rad(fov_new) * 0.5)


## FOV de mira comprimido: mesma ampliação relativa do FOV atual de mira (mesma razão das tangentes).
static func compressed_fov(fov_old: float, fov_new: float, fov_ref: float = REF_FOV) -> float:
	var k := tan(deg_to_rad(fov_new) * 0.5) / tan(deg_to_rad(fov_ref) * 0.5)
	return rad_to_deg(2.0 * atan(tan(deg_to_rad(fov_old) * 0.5) * k))


## Altura em pixels de um corpo de altura body_h a dist metros da câmera.
static func height_px(body_h: float, dist: float, fov_v: float, vp_h: float) -> float:
	return body_h * (vp_h * 0.5) / tan(deg_to_rad(fov_v) * 0.5) / dist


## Escala visual mínima para o corpo atingir min_px. Nunca reduz (mínimo 1) e para em max_scale.
static func scale_for_min_px(body_h: float, dist: float, fov_v: float, vp_h: float, min_px: float, max_scale: float) -> float:
	var px := height_px(body_h, dist, fov_v, vp_h)
	if px >= min_px or px <= 0.0:
		return 1.0
	return minf(min_px / px, max_scale)


## Linha livre entre dois pontos: nenhum obstáculo da máscara. Usada para não ampliar quem está atrás de parede.
static func clear_line(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, mask: int, exclude: Array = []) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, mask)
	q.exclude = exclude
	return space.intersect_ray(q).is_empty()
