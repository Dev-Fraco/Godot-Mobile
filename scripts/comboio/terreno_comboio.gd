class_name ComboioTerreno
extends Node3D
## Nó do relevo do Comboio Fantasma: um HTerrain com os dados e as texturas de ComboioTerrenoGerador. A colisão do
## terreno é ligada aqui (ray casts e o chão para os jogadores e veículos). O nível de gráficos escolhe as texturas
## (procedurais no Baixo, PBR reais no Médio e no Ultra) e o shader (padrão no Médio, próprio no Ultra).

const SHADER_ULTRA := "res://shaders/terreno_ultra.gdshader"

var gerador: ComboioTerrenoGerador
var terreno: HTerrain
var dados: HTerrainData


func _init(semente: int = 1234) -> void:
	gerador = ComboioTerrenoGerador.new(semente)


## Monta o terreno: gera os dados, aplica as texturas e o shader do nível, e liga a colisão. Chame antes de adicionar à
## árvore.
func construir(com_colisao: bool = true, nivel: int = ComboioQualidade.Nivel.BAIXO) -> void:
	dados = gerador.gerar_dados()
	terreno = HTerrain.new()
	terreno.set_collision_enabled(com_colisao)
	terreno.set_data(dados)
	var cfg := ComboioQualidade.config(nivel)
	if cfg.textura_px == 0:
		terreno.set_texture_set(gerador.texture_set())
	else:
		terreno.set_texture_set(ComboioTexturasSolo.conjunto(cfg.textura_px))
		if cfg.shader_proprio:
			terreno.set_shader_type(HTerrain.SHADER_CUSTOM)
			terreno.set_custom_shader(load(SHADER_ULTRA) as Shader)
			terreno.set_shader_param("u_ground_uv_scale_per_texture", ComboioTexturasSolo.escala_por_slot())
			terreno.set_shader_param("u_molhado", float(cfg.molhado))
		else:
			terreno.set_shader_param("u_ground_uv_scale", ComboioTexturasSolo.METROS_POR_LADRILHO_MEDIO)
	add_child(terreno)


## Altura do terreno (m) no ponto (x, z), lida dos dados do HTerrain (com interpolação entre pixels).
func altura_em(x: float, z: float) -> float:
	return dados.get_interpolated_height_at(Vector3(x, 0.0, z))


## Peso dos 4 materiais do solo no ponto (x, z), lido do splatmap (1 pixel por metro): x = grama, y = rocha,
## z = terra, w = asfalto. Usado para pôr o gramado e as rochas só onde cabem.
func pesos_em(x: float, z: float) -> Color:
	var img: Image = dados.get_image(HTerrainData.CHANNEL_SPLAT)
	var px := clampi(int(round(x)), 0, img.get_width() - 1)
	var py := clampi(int(round(z)), 0, img.get_height() - 1)
	return img.get_pixel(px, py)
