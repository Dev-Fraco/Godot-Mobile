extends SceneTree
## Teste (headless): modelos Superhero (CC0, Quaternius) carregam com esqueleto e malhas.
## Rodar: godot --headless --path . -s res://tests/character_test.gd

const MODELS := [
	"res://assets/characters/superhero_female/Superhero_Female_FullBody.gltf",
	"res://assets/characters/superhero_male/Superhero_Male_FullBody.gltf",
]
const NEEDED_BONES := ["upperarm_l", "upperarm_r", "thigh_l", "thigh_r", "spine_01", "spine_03", "pelvis", "Head"]

var _failed := 0


func _initialize() -> void:
	_run()


func _check(name: String, ok: bool, info: String = "") -> void:
	print(("OK    " if ok else "FALHA ") + name + ("" if info == "" else "  [" + info + "]"))
	if not ok:
		_failed += 1


func _run() -> void:
	for path in MODELS:
		var scene := load(path) as PackedScene
		_check("carrega " + path.get_file(), scene != null)
		if scene == null:
			continue
		var inst := scene.instantiate()
		root.add_child(inst)
		await process_frame
		var skel := _find(inst, "Skeleton3D") as Skeleton3D
		_check("tem Skeleton3D", skel != null)
		if skel != null:
			var names := []
			for i in skel.get_bone_count():
				names.append(skel.get_bone_name(i))
			var missing := []
			for b in NEEDED_BONES:
				if not names.has(b):
					missing.append(b)
			_check("ossos principais presentes", missing.is_empty(), "faltam=%s total=%d" % [str(missing), names.size()])
		var meshes := _count(inst, "MeshInstance3D")
		_check("malhas carregadas", meshes >= 2, "malhas=%d" % meshes)
		inst.queue_free()
		await process_frame

	print("---")
	print("FALHAS: %d" % _failed if _failed > 0 else "TODOS OS TESTES PASSARAM")
	quit(1 if _failed > 0 else 0)


func _find(n: Node, cls: String) -> Node:
	if n.get_class() == cls:
		return n
	for c in n.get_children():
		var r := _find(c, cls)
		if r != null:
			return r
	return null


func _count(n: Node, cls: String) -> int:
	var k := 1 if n.get_class() == cls else 0
	for c in n.get_children():
		k += _count(c, cls)
	return k
