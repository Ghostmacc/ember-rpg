extends Control
## Ember RPG title — warm Zelda energy, then create or continue.

@onready var banner: TextureRect = %Banner
@onready var start_button: Button = %StartButton
@onready var continue_button: Button = %ContinueButton
@onready var subtitle: Label = %Subtitle


func _ready() -> void:
	if ArtKit != null:
		var tex := ArtKit.ui_texture("title_banner")
		if tex != null:
			banner.texture = tex
	subtitle.text = "Create a hero that feels like YOURS.\nLittle stories. Fast fights. Warm light."
	var has_save := HeroData != null and HeroData.has_save()
	continue_button.visible = has_save
	if has_save:
		var f := FileAccess.open(HeroData.SAVE_PATH, FileAccess.READ)
		if f != null:
			var data = JSON.parse_string(f.get_as_text())
			f.close()
			if typeof(data) == TYPE_DICTIONARY:
				var hero: Dictionary = data.get("hero", {})
				var n := String(hero.get("name", "")).strip_edges()
				var lv := int(hero.get("level", 1))
				if not n.is_empty():
					continue_button.text = "Continue as %s  (Lv %d)" % [n, lv]
	start_button.grab_focus()
	if Sfx != null and Sfx.has_stream("level_up"):
		# Soft welcome chime — not the full level-up fanfare volume.
		Sfx.play("level_up", 1.0, -8.0)


func _on_start() -> void:
	get_tree().change_scene_to_file("res://scenes/character_create.tscn")


func _on_continue() -> void:
	if HeroData == null or not HeroData.load_game() or not HeroData.is_complete():
		get_tree().change_scene_to_file("res://scenes/character_create.tscn")
		return
	get_tree().change_scene_to_file("res://scenes/village.tscn")
