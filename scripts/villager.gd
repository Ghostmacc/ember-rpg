extends Area2D
## A person with a story. Walk close, press E, listen.

signal interaction_available_changed(villager: Node, available: bool)

@export var villager_id: String = "mira"
@export var display_name: String = "Mira"
@export var role_line: String = "the baker"
@export var body_color: Color = Color(0.85, 0.55, 0.45)
@export var quest_id: String = "ember_berry"

var player_near: bool = false

@onready var body_visual: Polygon2D = $BodyVisual
@onready var sprite: Sprite2D = $Sprite
@onready var name_label: Label = $NameLabel
@onready var prompt_label: Label = $PromptLabel


func _ready() -> void:
	add_to_group("villager")
	_apply_art()
	name_label.text = display_name
	prompt_label.visible = false
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _apply_art() -> void:
	var tex: Texture2D = null
	if ArtKit != null:
		tex = ArtKit.villager_texture(villager_id)
	if tex != null:
		sprite.texture = tex
		sprite.visible = true
		body_visual.visible = false
	else:
		body_visual.color = body_color
		body_visual.visible = true
		sprite.visible = false


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		player_near = true
		prompt_label.visible = true
		prompt_label.text = "E — talk to %s" % display_name
		interaction_available_changed.emit(self, true)


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		player_near = false
		prompt_label.visible = false
		interaction_available_changed.emit(self, false)


func get_quest_id() -> String:
	return quest_id
