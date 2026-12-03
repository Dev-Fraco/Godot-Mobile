class_name ComboioExplosao
extends RefCounted
## Explosão do Comboio Fantasma: empurra os corpos do grupo "alvo_explosao" dentro do raio e causa dano em quem tiver o
## método receber_dano. O empurrão e o dano caem linearmente até zero na borda do raio.


static func aplicar(arvore: SceneTree, origem: Node3D, centro: Vector3, raio: float, forca: float, dano: float) -> int:
	var atingidos := 0
	for no in arvore.get_nodes_in_group(&"alvo_explosao"):
		if no == origem or not (no is Node3D):
			continue
		var d: Vector3 = (no as Node3D).global_position - centro
		var dist: float = d.length()
		if dist > raio:
			continue
		var fator: float = 1.0 - dist / raio
		if no is RigidBody3D:
			(no as RigidBody3D).apply_central_impulse(d.normalized() * forca * fator + Vector3.UP * forca * 0.2 * fator)
		if no.has_method("receber_dano"):
			no.call("receber_dano", dano * fator)
		atingidos += 1
	return atingidos
