class_name ComboioTerreno
extends Node3D
## Nó do relevo do Comboio Fantasma: um HTerrain com os dados e as texturas de ComboioTerrenoGerador. A colisão do
## terreno é ligada aqui (ray casts e o chão para os jogadores e veículos).

var gerador: ComboioTerrenoGerador
var terreno: HTerrain
var dados: HTerrainData


func _init(semente: int = 1234) -> void:
	gerador = ComboioTerrenoGerador.new(semente)


## Monta o terreno: gera os dados, aplica as texturas e liga a colisão. Chame antes de adicionar à árvore.
func construir(com_colisao: bool = true) -> void:
	dados = gerador.gerar_dados()
	terreno = HTerrain.new()
	terreno.set_collision_enabled(com_colisao)
	terreno.set_data(dados)
	terreno.set_texture_set(gerador.texture_set())
	add_child(terreno)


## Altura do terreno (m) no ponto (x, z), lida dos dados do HTerrain (com interpolação entre pixels).
func altura_em(x: float, z: float) -> float:
	return dados.get_interpolated_height_at(Vector3(x, 0.0, z))
