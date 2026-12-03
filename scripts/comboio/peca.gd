class_name ComboioPeca
extends RigidBody3D
## Peça do caminhão (bateria, bobina, combustível). Quando sai do caminhão vira um corpo físico com um marcador no mapa
## (o nome da peça, sempre virado para a câmera). Entra no grupo de alvos da explosão e guarda o dano que recebeu.

var nome := ""
var dano_recebido := 0.0
var marcador: Label3D


func construir(nome_peca: String) -> void:
	nome = nome_peca
	mass = 20.0
	add_to_group(&"alvo_explosao")
	var forma := CollisionShape3D.new()
	var caixa := BoxShape3D.new()
	caixa.size = Vector3(0.5, 0.35, 0.5)
	forma.shape = caixa
	add_child(forma)
	var malha := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = caixa.size
	malha.mesh = b
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.8, 0.1)
	malha.material_override = mat
	add_child(malha)
	marcador = Label3D.new()
	marcador.text = nome_peca.to_upper()
	marcador.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marcador.no_depth_test = true
	marcador.pixel_size = 0.01
	marcador.position = Vector3(0.0, 0.8, 0.0)
	add_child(marcador)


## Chamado logo depois de entrar na árvore: põe a peça na posição e dá o impulso de saída.
func soltar(pos: Vector3, impulso: Vector3) -> void:
	global_position = pos
	apply_central_impulse(impulso)


func receber_dano(quantidade: float) -> void:
	dano_recebido += quantidade
