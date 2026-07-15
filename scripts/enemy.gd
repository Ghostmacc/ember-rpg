extends CharacterBody2D
## One simple monster. Chases the hero, dies when HP hits 0.

signal died
signal health_changed(current: int, maximum: int)
signal hurt

const SPEED := 95.0
const MAX_HP := 4
const CONTACT_DAMAGE := 1
const HIT_COOLDOWN := 0.55
const KNOCKBACK_FORCE := 260.0

var hp: int = MAX_HP
var _hit_cd: float = 0.0
var _flash: float = 0.0
var _alive: bool = true
var _knock: Vector2 = Vector2.ZERO

@onready var body_visual: Polygon2D = $BodyVisual
@onready var sprite: Sprite2D = $Sprite
@onready var hp_label: Label = $HpLabel


func _ready() -> void:
	add_to_group("enemy")
	_apply_art()
	_update_hp_label()
	health_changed.emit(hp, MAX_HP)


func _apply_art() -> void:
	var tex: Texture2D = null
	if ArtKit != null:
		tex = ArtKit.monster_texture()
	if tex != null:
		sprite.texture = tex
		sprite.visible = true
		body_visual.visible = false
	else:
		body_visual.visible = true
		sprite.visible = false


func _physics_process(delta: float) -> void:
	if not _alive:
		return

	_hit_cd = maxf(0.0, _hit_cd - delta)
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
		var flash_col := Color(2.2, 2.2, 2.2) if fmod(_flash, 0.07) < 0.035 else Color.WHITE
		body_visual.modulate = flash_col if sprite.visible else (Color(2.2, 2.2, 2.2) if fmod(_flash, 0.07) < 0.035 else Color(0.85, 0.2, 0.2))
		sprite.modulate = flash_col
	else:
		body_visual.modulate = Color(0.85, 0.2, 0.2)
		sprite.modulate = Color.WHITE

	_knock = _knock.move_toward(Vector2.ZERO, 800.0 * delta)

	var player := _find_player()
	var desired := Vector2.ZERO
	if player != null:
		desired = (player.global_position - global_position).normalized() * SPEED

	velocity = desired + _knock
	move_and_slide()

	if player != null and _hit_cd <= 0.0:
		if global_position.distance_to(player.global_position) < 28.0:
			if player.has_method("take_damage"):
				player.take_damage(CONTACT_DAMAGE, global_position)
				_hit_cd = HIT_COOLDOWN


func _find_player() -> Node2D:
	var nodes := get_tree().get_nodes_in_group("player")
	if nodes.is_empty():
		return null
	return nodes[0] as Node2D


func take_damage(amount: int, from_pos: Vector2 = Vector2.ZERO) -> void:
	if not _alive:
		return
	hp = maxi(0, hp - amount)
	_flash = 0.18
	_update_hp_label()
	health_changed.emit(hp, MAX_HP)
	hurt.emit()
	if Sfx != null:
		Sfx.play("hit", randf_range(0.92, 1.1))
	if from_pos != Vector2.ZERO:
		_knock = (global_position - from_pos).normalized() * KNOCKBACK_FORCE
	if hp <= 0:
		_die()


func _update_hp_label() -> void:
	hp_label.text = "HP %d" % hp


func _die() -> void:
	_alive = false
	velocity = Vector2.ZERO
	body_visual.modulate = Color(0.25, 0.1, 0.1)
	sprite.modulate = Color(0.7, 0.55, 0.45)
	hp_label.text = "DOWN"
	if Sfx != null:
		Sfx.play("kill")
	died.emit()
	# Brief corpse, then free.
	await get_tree().create_timer(0.35).timeout
	if is_instance_valid(self):
		queue_free()


func is_alive() -> bool:
	return _alive
