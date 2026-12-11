extends RefCounted
# Lazily fill a small, fixed set. Recycle the oldest visible instance if the budget is exhausted.
var items: Array[MeshInstance3D] = []
var free: Array[MeshInstance3D] = []
var active: Array[MeshInstance3D] = []
var limit: int
var owner: Node3D
var mesh: Mesh
var surface: StandardMaterial3D

func _init(parent: Node3D, count: int, geometry: Mesh, material: StandardMaterial3D):
	owner = parent
	limit = count
	mesh = geometry
	surface = material

func acquire(at: Vector3) -> MeshInstance3D:
	var node: MeshInstance3D
	if not free.is_empty():
		node = free.pop_back()
	elif items.size() < limit:
		node = MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = surface.duplicate()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		owner.add_child(node)
		items.append(node)
	else:
		node = active.pop_front()
	node.global_position = at
	node.rotation = Vector3.ZERO
	node.scale = Vector3.ONE
	node.show()
	active.append(node)
	return node

func release_at(i: int):
	var node := active[i]
	node.hide()
	active.remove_at(i)
	free.append(node)
