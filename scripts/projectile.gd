extends Area2D
## Simple bow bolt. Flies until it hits an enemy or leaves the arena.

var direction: Vector2 = Vector2.RIGHT
var speed: float = 420.0
var damage: int = 1
var owner_node: Node = null
var _life: float = 1.6


func setup(dir: Vector2, dmg: int, shooter: Node) -> void:
	direction = dir.normalized()
	damage = dmg
	owner_node = shooter
	rotation = direction.angle()


func _physics_process(delta: float) -> void:
	position += direction * speed * delta
	_life -= delta
	if _life <= 0.0:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if body == owner_node:
		return
	if body.is_in_group("player"):
		return
	if body.is_in_group("enemy") and body.has_method("take_damage"):
		body.take_damage(damage, global_position)
		queue_free()
		return
	# Walls / world.
	if body is StaticBody2D or body is TileMapLayer:
		queue_free()
