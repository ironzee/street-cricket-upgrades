extends RefCounted
# Fixed storage; clear starts a new logical recording without allocating another array.
var values := PackedVector3Array()
var capacity: int
var count := 0
var head := 0
func _init(n: int):
	capacity = maxi(1,n)
	values.resize(capacity)
func clear():
	count = 0
	head = 0
func size() -> int:
	return count
func append(p: Vector3):
	values[head] = p
	head = (head+1)%capacity
	count = mini(count+1,capacity)
func sample(index: int) -> Vector3:
	assert(index>=0 and index<count)
	return values[posmod(head-count+index,capacity)]
