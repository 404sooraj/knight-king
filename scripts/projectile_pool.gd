class_name ProjectilePool
extends RefCounted
## Static pool: ProjectilePool.fire(scene_key, pos, velocity, damage). pos is in world coordinates.
## scene_key: "" / "default" -> assets/scenes/projectile.tscn, or any res:// scene path (root = Projectile).
## Projectiles are created lazily, then recycled (no allocation after warm-up; use warm() to pre-fill).

const DEFAULT_SCENE := "res://assets/scenes/projectile.tscn"

static var _free := {} # key -> Array[Projectile]
static var _root: Node2D


static func _key(scene_key: String) -> String:
	return DEFAULT_SCENE if scene_key == "" or scene_key == "default" else scene_key


static func _get_root() -> Node2D:
	if _root == null or not is_instance_valid(_root):
		_root = Node2D.new()
		_root.name = "ProjectilePool"
		(Engine.get_main_loop() as SceneTree).root.add_child.call_deferred(_root)
	return _root


static func _make(key: String) -> Projectile:
	var p: Projectile = (load(key) as PackedScene).instantiate()
	p._pool = _free[key]
	_get_root().add_child(p)
	return p


static func warm(scene_key: String, count: int) -> void:
	var key := _key(scene_key)
	if not _free.has(key):
		_free[key] = []
	var arr: Array = _free[key]
	for i in count:
		arr.append(_make(key))


static func fire(scene_key: String, pos: Vector2, velocity: Vector2, damage := 1) -> Projectile:
	var key := _key(scene_key)
	if not _free.has(key):
		_free[key] = []
	var arr: Array = _free[key]
	var p: Projectile = null
	while not arr.is_empty():
		var c: Projectile = arr.pop_back()
		if is_instance_valid(c):
			p = c
			break
	if p == null:
		p = _make(key)
	p.launch(pos, velocity, damage)
	return p
