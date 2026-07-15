extends CharacterBody2D
## Controllable hero. Class changes the attack: sword swing or bow shot.
## Mission 003: max HP + damage grow from Heart / Sword level picks.

signal died
signal health_changed(current: int, maximum: int)
signal attacked

const SPEED := 200.0
const SWORD_RANGE := 42.0
const ATTACK_COOLDOWN := 0.28
const I_FRAME_TIME := 0.45
const KNOCKBACK_FORCE := 220.0

@export var projectile_scene: PackedScene

var hp: int = 5
var facing: Vector2 = Vector2.RIGHT
var _attack_cd: float = 0.0
var _i_frames: float = 0.0
var _hit_flash: float = 0.0
var _alive: bool = true
var _tracked_max_hp: int = 5

@onready var body_visual: Polygon2D = $BodyVisual
@onready var sprite: Sprite2D = $Sprite
@onready var name_tag: Label = $NameTag
@onready var sword_hit: Area2D = $SwordHit
@onready var sword_shape: CollisionShape2D = $SwordHit/CollisionShape2D
@onready var sword_visual: Polygon2D = $SwordVisual
@onready var bow_visual: Polygon2D = $BowVisual


func _ready() -> void:
	add_to_group("player")
	_apply_hero_art()
	name_tag.text = HeroData.hero_name if not HeroData.hero_name.is_empty() else "Hero"
	sword_shape.disabled = true
	## Weapon is drawn on the sprite; keep polygon weapons hidden.
	sword_visual.visible = false
	bow_visual.visible = false
	_update_weapon_aim(facing)
	hp = get_max_hp()
	_tracked_max_hp = hp
	if HeroData.stats_changed.is_connected(_on_stats_changed) == false:
		HeroData.stats_changed.connect(_on_stats_changed)
	if HeroData.hero_changed.is_connected(_on_hero_changed) == false:
		HeroData.hero_changed.connect(_on_hero_changed)
	health_changed.emit(hp, get_max_hp())


func _apply_hero_art() -> void:
	var tex: Texture2D = null
	if ArtKit != null:
		tex = ArtKit.hero_texture(HeroData.look_index, HeroData.hero_class)
	if tex != null:
		sprite.texture = tex
		sprite.visible = true
		body_visual.visible = false
	else:
		## Fallback graybox if art pack missing.
		body_visual.visible = true
		body_visual.color = HeroData.get_look_color()
		sprite.visible = false
		sword_visual.visible = HeroData.hero_class == "sword"
		bow_visual.visible = HeroData.hero_class == "bow"


func _on_hero_changed() -> void:
	_apply_hero_art()
	name_tag.text = HeroData.hero_name if not HeroData.hero_name.is_empty() else "Hero"


func get_max_hp() -> int:
	return HeroData.get_max_hp() if HeroData else 5


func get_attack_damage() -> int:
	return HeroData.get_damage() if HeroData else 1


func _on_stats_changed() -> void:
	if not _alive:
		return
	var new_max := get_max_hp()
	var delta := new_max - _tracked_max_hp
	if delta > 0 and hp > 0:
		hp = mini(new_max, hp + delta)
	_tracked_max_hp = new_max
	hp = mini(hp, new_max)
	health_changed.emit(hp, new_max)


func _physics_process(delta: float) -> void:
	if not _alive:
		return

	_attack_cd = maxf(0.0, _attack_cd - delta)
	_i_frames = maxf(0.0, _i_frames - delta)
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta)
		var flash_col := Color(2.0, 2.0, 2.0) if fmod(_hit_flash, 0.08) < 0.04 else Color.WHITE
		body_visual.modulate = flash_col
		sprite.modulate = flash_col
	else:
		body_visual.modulate = Color.WHITE
		sprite.modulate = Color.WHITE

	var input_vec := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if input_vec.length() > 0.1:
		facing = input_vec.normalized()
		_update_weapon_aim(facing)

	velocity = input_vec * SPEED
	move_and_slide()

	# Village sets meta "peaceful" so talk-first space doesn't swing at bakers.
	if get_meta("peaceful", false):
		return
	if Input.is_action_just_pressed("attack") and _attack_cd <= 0.0:
		_do_attack()


func _update_weapon_aim(dir: Vector2) -> void:
	var angle := dir.angle()
	sword_hit.rotation = angle
	sword_visual.rotation = angle
	bow_visual.rotation = angle
	# Offset weapon visuals slightly toward facing.
	sword_visual.position = dir * 18.0
	bow_visual.position = dir * 16.0


func _do_attack() -> void:
	_attack_cd = ATTACK_COOLDOWN
	attacked.emit()
	if Sfx != null:
		if HeroData.hero_class == "sword":
			Sfx.play("swing", randf_range(0.95, 1.08))
		else:
			Sfx.play("bow", randf_range(0.95, 1.08))
	if HeroData.hero_class == "sword":
		_sword_attack()
	else:
		_bow_attack()


func _sword_attack() -> void:
	sword_visual.modulate = Color(1.4, 1.4, 0.6)
	sword_shape.disabled = false
	# Instant hit for already-overlapping targets (reliable graybox feel).
	for body in sword_hit.get_overlapping_bodies():
		_try_sword_hit(body)
	# Brief active window (~100ms) then recovery.
	await get_tree().create_timer(0.10).timeout
	if not is_instance_valid(self):
		return
	sword_shape.disabled = true
	sword_visual.modulate = Color.WHITE


func _try_sword_hit(body: Node) -> void:
	if body == self:
		return
	if body.is_in_group("enemy") and body.has_method("take_damage"):
		body.take_damage(get_attack_damage(), global_position)


func _bow_attack() -> void:
	if projectile_scene == null:
		return
	var bolt: Node2D = projectile_scene.instantiate()
	bolt.global_position = global_position + facing * 20.0
	if bolt.has_method("setup"):
		bolt.setup(facing, get_attack_damage(), self)
	get_tree().current_scene.add_child(bolt)
	bow_visual.modulate = Color(1.3, 1.1, 0.7)
	await get_tree().create_timer(0.08).timeout
	if is_instance_valid(bow_visual):
		bow_visual.modulate = Color.WHITE


func _on_sword_hit_body_entered(body: Node) -> void:
	_try_sword_hit(body)


func take_damage(amount: int, from_pos: Vector2 = Vector2.ZERO) -> void:
	if not _alive or _i_frames > 0.0:
		return
	hp = maxi(0, hp - amount)
	_i_frames = I_FRAME_TIME
	_hit_flash = I_FRAME_TIME
	health_changed.emit(hp, get_max_hp())
	if from_pos != Vector2.ZERO:
		var kb := (global_position - from_pos).normalized() * KNOCKBACK_FORCE
		velocity = kb
		move_and_slide()
	if hp <= 0:
		_die()


func _die() -> void:
	_alive = false
	velocity = Vector2.ZERO
	body_visual.modulate = Color(0.4, 0.4, 0.4)
	sprite.modulate = Color(0.4, 0.4, 0.4)
	died.emit()


func is_alive() -> bool:
	return _alive
