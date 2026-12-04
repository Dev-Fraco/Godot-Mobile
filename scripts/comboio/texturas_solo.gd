class_name ComboioTexturasSolo
extends RefCounted
## Texturas PBR reais do terreno (CC0, Poly Haven): grama, rocha, terra e asfalto, no formato do HTerrain (albedo +
## altura, e normal + rugosidade). O Médio usa 512 px e o Ultra 1024 px. Os arquivos ficam em
## assets/terreno_cc0/texturas/<px>/ e a origem de cada um está em assets/terreno_cc0/LICENCA.txt.

const PASTA := "res://assets/terreno_cc0/texturas/%d/"
## Slots do HTerrain, na ordem dos pesos do splatmap: 0 grama, 1 rocha, 2 terra, 3 asfalto (igual a ComboioTerrenoGerador).
const SLOTS := ["grama", "rocha", "terra", "asfalto"]
## Um ladrilho da textura cobre esse tanto de chão (m). Usado pelo shader próprio do Ultra, por slot.
const METROS_POR_LADRILHO := [8.0, 12.0, 10.0, 10.0]
## Escala única para o shader padrão do HTerrain (o Médio), que não tem escala por slot.
const METROS_POR_LADRILHO_MEDIO := 10.0


## Conjunto de texturas de um lado em pixels (512 ou 1024). Carrega os arquivos já empacotados.
static func conjunto(px: int) -> HTerrainTextureSet:
	var ts := HTerrainTextureSet.new()
	for i in SLOTS.size():
		ts.insert_slot(-1)
	for slot in SLOTS.size():
		var base: String = (PASTA % px) + SLOTS[slot]
		ts.set_texture(slot, HTerrainTextureSet.TYPE_ALBEDO_BUMP, load(base + "_albedo_altura.webp"))
		ts.set_texture(slot, HTerrainTextureSet.TYPE_NORMAL_ROUGHNESS, load(base + "_normal_rugosidade.webp"))
	return ts


## Escala por slot como vec4 (uniform u_ground_uv_scale_per_texture do shader do Ultra).
static func escala_por_slot() -> Vector4:
	return Vector4(METROS_POR_LADRILHO[0], METROS_POR_LADRILHO[1], METROS_POR_LADRILHO[2], METROS_POR_LADRILHO[3])
