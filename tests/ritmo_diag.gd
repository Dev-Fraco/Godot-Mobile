extends SceneTree
## Calibração (headless): RITMO de cada clipe = velocidade horizontal que um osso de contato percorre no clipe (escala 1)
## enquanto está apoiado. Apoio = intervalo contínuo abaixo de 4 cm; velocidade = deslocamento entre o primeiro e o último
## quadro do intervalo, dividido pela duração. Personagem parado na origem.

const LIMITE := 0.06

func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var anim := AnimCharacter.new()
	root.add_child(anim)
	await process_frame
	await process_frame
	anim.tree.active = false
	var skel := anim._find(anim.model, "Skeleton3D") as Skeleton3D
	var dt := 1.0 / 60.0
	var pes := [skel.find_bone("ball_l"), skel.find_bone("ball_r"), skel.find_bone("hand_l"), skel.find_bone("hand_r"), skel.find_bone("lowerarm_l"), skel.find_bone("lowerarm_r")]
	for nome in ["Crawl_Fwd_Loop", "Crawl_Idle_Loop"]:
		var n: String = nome if anim.anim_player.has_animation(nome) else nome.replace("_Loop", "")
		anim.anim_player.play(n)
		var dur := anim.anim_player.current_animation_length
		var velocidades: Array = []
		var t := 0.0
		var em_apoio := {}
		var inicio := {}
		var ultimo := {}
		var t_ini := {}
		var t_ult := {}
		for b in pes:
			em_apoio[b] = false
		while t <= dur:
			anim.anim_player.seek(t, true)
			for b in pes:
				var p: Vector3 = skel.global_transform * skel.get_bone_global_pose(b).origin
				if p.y < LIMITE:
					if not em_apoio[b]:
						em_apoio[b] = true
						inicio[b] = p
						t_ini[b] = t
					ultimo[b] = p
					t_ult[b] = t
				elif em_apoio[b]:
					em_apoio[b] = false
					var dur_ap: float = t_ult[b] - t_ini[b]
					if dur_ap > 0.05:
						velocidades.append(Vector2(ultimo[b].x - inicio[b].x, ultimo[b].z - inicio[b].z).length() / dur_ap)
			t += dt
		velocidades.sort()
		if velocidades.is_empty():
			print("%-16s sem apoio com duração" % n)
		else:
			print("%-16s apoio: mediana %.2f m/s (p25 %.2f, p75 %.2f, %d apoios)" % [n,
				velocidades[velocidades.size() / 2], velocidades[velocidades.size() / 4],
				velocidades[velocidades.size() * 3 / 4], velocidades.size()])
	quit(0)
