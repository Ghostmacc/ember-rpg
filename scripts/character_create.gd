extends Control
## Create-your-hero screen. Name + look + class, then enter the village.
## Mission 003: Continue loads the saved hero between sessions.

@onready var name_edit: LineEdit = %NameEdit
@onready var look_preview: ColorRect = %LookPreview
@onready var look_sprite: TextureRect = %LookSprite
@onready var look_label: Label = %LookLabel
@onready var class_label: Label = %ClassLabel
@onready var summary: Label = %Summary
@onready var begin_button: Button = %BeginButton
@onready var error_label: Label = %ErrorLabel

var _look: int = 0
var _class: String = "sword"
var _continue_button: Button


func _ready() -> void:
	name_edit.text = HeroData.hero_name
	_look = HeroData.look_index
	_class = HeroData.hero_class
	name_edit.grab_focus()
	begin_button.text = "Enter Emberhollow"
	## Warm backdrop
	if has_node("Backdrop"):
		$Backdrop.color = Color(0.42, 0.58, 0.48, 1)
	_refresh()
	_setup_continue()


func _setup_continue() -> void:
	if not HeroData.has_save():
		return
	## Peek save so the button label is personal — don't clobber create fields yet.
	var f := FileAccess.open(HeroData.SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var data = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(data) != TYPE_DICTIONARY:
		return
	var hero: Dictionary = data.get("hero", {})
	var saved_name := String(hero.get("name", "")).strip_edges()
	if saved_name.is_empty():
		return
	var lv := int(hero.get("level", 1))
	_continue_button = Button.new()
	_continue_button.name = "ContinueButton"
	_continue_button.custom_minimum_size = Vector2(0, 44)
	_continue_button.text = "Continue as %s  (Lv %d)" % [saved_name, lv]
	_continue_button.pressed.connect(_on_continue)
	## Place above Begin so returning heroes see their save first.
	var parent := begin_button.get_parent()
	parent.add_child(_continue_button)
	parent.move_child(_continue_button, begin_button.get_index())


func _refresh() -> void:
	look_preview.color = HeroData.LOOK_COLORS[_look]
	var tex: Texture2D = null
	if ArtKit != null:
		tex = ArtKit.hero_texture(_look, _class)
	if tex != null and look_sprite != null:
		look_sprite.texture = tex
		look_sprite.visible = true
		look_preview.visible = false
	else:
		if look_sprite != null:
			look_sprite.visible = false
		look_preview.visible = true
	look_label.text = HeroData.LOOK_LABELS[_look]
	class_label.text = "Class: Sword (melee)" if _class == "sword" else "Class: Bow (ranged)"
	var preview_name := name_edit.text.strip_edges()
	if preview_name.is_empty():
		preview_name = "…your name…"
	summary.text = "You will be %s · %s · %s" % [
		preview_name,
		HeroData.LOOK_LABELS[_look],
		"Sword" if _class == "sword" else "Bow",
	]
	begin_button.disabled = name_edit.text.strip_edges().is_empty()
	error_label.text = "" if not begin_button.disabled else "Type a name so this hero feels like yours."


func _on_name_changed(_new_text: String) -> void:
	_refresh()


func _on_look_prev() -> void:
	_look = (_look - 1 + HeroData.LOOK_COLORS.size()) % HeroData.LOOK_COLORS.size()
	_refresh()


func _on_look_next() -> void:
	_look = (_look + 1) % HeroData.LOOK_COLORS.size()
	_refresh()


func _on_class_sword() -> void:
	_class = "sword"
	_refresh()


func _on_class_bow() -> void:
	_class = "bow"
	_refresh()


func _on_begin() -> void:
	var n := name_edit.text.strip_edges()
	if n.is_empty():
		error_label.text = "Your hero needs a name."
		name_edit.grab_focus()
		return
	## Fresh dream — new progression, clear quests, write save.
	HeroData.start_new_hero(n, _look, _class)
	get_tree().change_scene_to_file("res://scenes/village.tscn")


func _on_continue() -> void:
	if not HeroData.load_game():
		error_label.text = "Could not load the save. Create a new hero."
		return
	if not HeroData.is_complete():
		error_label.text = "Save is incomplete. Create a new hero."
		return
	get_tree().change_scene_to_file("res://scenes/village.tscn")
