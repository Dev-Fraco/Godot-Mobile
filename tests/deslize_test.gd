extends SceneTree
## Medição do deslize dos pés: com o pé apoiado no chão, a velocidade dele no mundo deveria ser zero.
## Para cada caso (andar, correr, mirando, agachado, deitado), mede a velocidade horizontal do pé nos quadros em que ele
## encosta no chão e mostra a mediana. Quanto maior, mais o pé escorrega.
## Rodar: godot --headless --path . -s res://tests/deslize_test.gd

const CASOS := [
	{"nome": "andar para frente", "dir": Vector2(0, 1), "correr": false, "mirar": false, "postura": 0},
	{"nome": "correr para frente", "dir": Vector2(0, 0), "correr": true, "mirar": false, "postura": 0},
	{"nome": "andar para trás", "dir": Vector2(0, -1), "correr": false, "mirar": false, "postura": 0},
	{"nome": "andar de lado", "dir": Vector2(1, 0), "correr": false, "mirar": false, "postura": 0},
	{"nome": "mirando: andar para frente", "dir": Vector2(0, 1), "correr": false, "mirar": true, "postura": 0},
	{"nome": "mirando: andar para trás", "dir": Vector2(0, -1), "correr": false, "mirar": true, "postura": 0},
	{"nome": "mirando: andar de lado", "dir": Vector2(1, 0), "correr": false, "mirar": true, "postura": 0},
	{"nome": "agachado: andar para frente", "dir": Vector2(0, 1), "correr": false, "mirar": false, "postura": 1},
	{"nome": "deitado: andar para frente", "dir": Vector2(0, 1), "correr": false, "mirar": false, "postura": 2},
]

var _ok := 0


func _initialize() -> void:
	_run()


func _quadros(n: int) -> void:
	for i in n:
		await physics_frame


func _run() -> void:
	await process_frame
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var jogador: Player = null
	for c in main.get_children():
		if c is Player:
			jogador = c
	jogador.global_position = Vector3(-20.0, 0.0, 20.0)
	var anim = jogador._anim
	var skel := anim._find(anim.model, "Skeleton3D") as Skeleton3D
	var pes: Array = []
	for i in skel.get_bone_count():
		var nome := skel.get_bone_name(i).to_lower()
		if nome.contains("foot") or nome.contains("toe"):
			pes.append(i)
	print("ossos dos pés: ", pes.map(func(i: int) -> String: return skel.get_bone_name(i)))
	for caso in CASOS:
		jogador.cam_rig.yaw = 0.0
		jogador.cam_rig.pitch = 0.0
		jogador.set_posture(int(caso["postura"]))
		jogador.aim_on = bool(caso["mirar"])
		jogador.sprint_toggle = bool(caso["correr"])
		jogador.sprint_held = bool(caso["correr"])
		jogador.move_vec = caso["dir"]
		await _quadros(150)
		# amostra cada pé por 180 quadros; apoio = pé abaixo de 12 cm e sem subir/descer
		var alturas := {}
		var posicoes := {}
		var vel_corpo: Array = []
		for k in 180:
			await physics_frame
			vel_corpo.append(Vector2(jogador.velocity.x, jogador.velocity.z).length())
			for i in pes:
				var p: Vector3 = skel.global_transform * skel.get_bone_global_pose(i).origin
				if not alturas.has(i):
					alturas[i] = []
					posicoes[i] = []
				alturas[i].append(p.y)
				posicoes[i].append(p)
		var velocidades: Array = []
		var hz := float(Engine.physics_ticks_per_second)
		for i in pes:
			var ys: Array = alturas[i]
			var ps: Array = posicoes[i]
			for k in range(1, ps.size()):
				var v: Vector3 = (ps[k] - ps[k - 1]) * hz
				# apoiado: pé abaixo de 12 cm e quase parado na vertical
				if float(ys[k]) < 0.12 and absf(v.y) < 0.25:
					velocidades.append(Vector2(v.x, v.z).length())
		velocidades.sort()
		var p10 := float(velocidades[velocidades.size() / 10]) if not velocidades.is_empty() else -1.0
		var mediana := float(velocidades[velocidades.size() / 2]) if not velocidades.is_empty() else -1.0
		var corpo := 0.0
		for v in vel_corpo:
			corpo += float(v)
		corpo /= float(vel_corpo.size())
		print("%-34s corpo %.2f m/s   pé apoiado: p10 %.2f  mediana %.2f m/s  (quadros %d)" % [caso["nome"], corpo, p10, mediana, velocidades.size()])
		jogador.move_vec = Vector2.ZERO
		jogador.sprint_toggle = false
		jogador.sprint_held = false
		jogador.aim_on = false
		await _quadros(60)
	quit(0)
