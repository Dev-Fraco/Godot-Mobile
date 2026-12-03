class_name ComboioTunel
extends Node3D
## Passagem coberta do Comboio Fantasma. O relevo (HTerrain) não tem furos, então um túnel sob a montanha não dá para
## abrir: a passagem é uma trincheira. A trincheira desce em rampa de 14 m até 10 m, e o trecho do meio tem teto.
## O piso é o próprio terreno (com asfalto, pelo splat); o teto e as paredes são caixas com colisão.

const G = preload("res://scripts/comboio/terreno_gerador.gd")
const LARGURA := 4.0     # largura interna (m): as paredes ficam em z = eixo ± 2
const ESP := 0.3

var _mat: StandardMaterial3D


func construir() -> void:
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = Color(0.3, 0.29, 0.28)
	_mat.roughness = 0.95
	var corpo := StaticBody3D.new()
	add_child(corpo)
	var z: float = G.TUNEL_Z
	var x0: float = G.TUNEL_TETO_X0
	var x1: float = G.TUNEL_TETO_X1
	var comp: float = x1 - x0
	var meio: float = (x0 + x1) * 0.5
	var altura_livre: float = G.TUNEL_TETO - G.TUNEL_PISO
	# laje do teto, com a base em TUNEL_TETO
	_caixa(corpo, Vector3(meio, G.TUNEL_TETO + ESP * 0.5, z), Vector3(comp, ESP, LARGURA + 0.6))
	# paredes laterais, do piso até a laje
	_caixa(corpo, Vector3(meio, G.TUNEL_PISO + altura_livre * 0.5, z - LARGURA * 0.5), Vector3(comp, altura_livre, ESP))
	_caixa(corpo, Vector3(meio, G.TUNEL_PISO + altura_livre * 0.5, z + LARGURA * 0.5), Vector3(comp, altura_livre, ESP))


func _caixa(corpo: StaticBody3D, pos: Vector3, tam: Vector3) -> void:
	var no := MeshInstance3D.new()
	var malha := BoxMesh.new()
	malha.size = tam
	no.mesh = malha
	no.material_override = _mat
	no.position = pos
	corpo.add_child(no)
	var col := CollisionShape3D.new()
	var forma := BoxShape3D.new()
	forma.size = tam
	col.shape = forma
	col.position = pos
	corpo.add_child(col)
