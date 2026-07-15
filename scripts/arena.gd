extends Node2D
## Fight space: free practice OR a story fight from a villager quest.

@onready var player: CharacterBody2D = $Player
@onready var enemy: CharacterBody2D = $Enemy
@onready var hud_name: Label = %HudName
@onready var hud_class: Label = %HudClass
@onready var hud_hp: Label = %HudHp
@onready var hud_hint: Label = %HudHint
@onready var end_panel: PanelContainer = %EndPanel
@onready var end_title: Label = %EndTitle
@onready var end_body: Label = %EndBody
@onready var retry_button: Button = %RetryButton
@onready var recreate_button: Button = %RecreateButton
@onready var feedback_label: Label = %FeedbackLabel

var _ended: bool = false
var _feedback_timer: float = 0.0
var _quest_fight: bool = false
var _quest: Dictionary = {}
var _quest_won: bool = false


func _ready() -> void:
	end_panel.visible = false
	_quest_fight = QuestLog.is_in_quest_fight()
	_quest = QuestLog.current_fight_quest()
	if player.has_meta("peaceful"):
		player.remove_meta("peaceful")
	_dress_arena()
	hud_name.text = HeroData.display_title()
	if _quest_fight and not _quest.is_empty():
		hud_class.text = "%s · %s" % [_quest["title"], _quest.get("enemy_label", "Beast")]
		hud_hint.text = "Story fight · WASD move · Space / click attack · finish the tale"
	else:
		hud_class.text = "Look: %s · %s" % [HeroData.get_look_label(), HeroData.xp_progress_label()]
		hud_hint.text = "WASD move · Space / click attack · %s" % (
			"Sword swings close" if HeroData.hero_class == "sword" else "Bow shoots far"
		)
	if player.has_signal("health_changed"):
		player.health_changed.connect(_on_player_hp)
	if player.has_signal("died"):
		player.died.connect(_on_player_died)
	if player.has_signal("attacked"):
		player.attacked.connect(_on_player_attacked)
	if enemy.has_signal("died"):
		enemy.died.connect(_on_enemy_died)
	if enemy.has_signal("hurt"):
		enemy.hurt.connect(_on_enemy_hurt)
	if HeroData.xp_changed.is_connected(_on_xp_changed) == false:
		HeroData.xp_changed.connect(_on_xp_changed)
	if player.get("hp") != null:
		_on_player_hp(player.hp, player.get_max_hp())
	feedback_label.text = ""
	if _quest_fight and enemy.has_node("HpLabel"):
		enemy.get_node("HpLabel").text = String(_quest.get("enemy_label", "Beast"))
	_refresh_xp_hud()


func _dress_arena() -> void:
	if ArtKit == null:
		return
	var floor_tex := ArtKit.tile_texture("arena_floor")
	if floor_tex == null:
		return
	if has_node("Floor"):
		$Floor.visible = false
	if has_node("FloorEdge"):
		$FloorEdge.visible = false
	var spr := Sprite2D.new()
	spr.name = "FloorArt"
	spr.texture = floor_tex
	spr.centered = true
	spr.position = Vector2.ZERO
	spr.z_index = -3
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(spr)
	move_child(spr, 0)


func _refresh_xp_hud() -> void:
	if _quest_fight and not _quest.is_empty():
		hud_class.text = "%s · %s · %s" % [
			_quest["title"],
			_quest.get("enemy_label", "Beast"),
			HeroData.xp_progress_label(),
		]
	else:
		hud_class.text = "Look: %s · %s · %s" % [
			HeroData.get_look_label(),
			HeroData.stats_summary(),
			HeroData.xp_progress_label(),
		]


func _on_xp_changed(_cur: int, _need: int, _lv: int) -> void:
	_refresh_xp_hud()


func _process(delta: float) -> void:
	if _feedback_timer > 0.0:
		_feedback_timer = maxf(0.0, _feedback_timer - delta)
		if _feedback_timer <= 0.0:
			feedback_label.text = ""


func _show_feedback(text: String, seconds: float = 0.7) -> void:
	feedback_label.text = text
	_feedback_timer = seconds


func _on_player_hp(current: int, maximum: int) -> void:
	hud_hp.text = "Hero HP  %d / %d" % [current, maximum]
	if current < maximum and current > 0:
		_show_feedback("Ouch!", 0.45)


func _on_player_attacked() -> void:
	if HeroData.hero_class == "sword":
		_show_feedback("Swing!", 0.25)
	else:
		_show_feedback("Loose!", 0.25)


func _on_enemy_hurt() -> void:
	_show_feedback("Hit!", 0.35)


func _on_enemy_died() -> void:
	if _ended:
		return
	_ended = true
	## Kill XP always — free fight or story fight.
	if HeroData != null:
		HeroData.award_xp(HeroData.XP_MONSTER, "monster")
	end_panel.visible = true
	if _quest_fight and not _quest.is_empty():
		_quest_won = true
		QuestLog.mark_fight_won()
		end_title.text = "The tale turns..."
		var win_line := QuestLog.format_story(String(_quest.get("win_line", "The beast falls.")))
		var xp_bit := "\n\n(+%d XP from the fight)" % HeroData.XP_MONSTER
		end_body.text = win_line + xp_bit + "\n\nReturn to %s to close this story." % _quest.get("giver", "the villager")
		retry_button.text = "Return to Emberhollow"
		recreate_button.visible = false
		_show_feedback("Story beat! +%d XP" % HeroData.XP_MONSTER, 1.2)
	else:
		end_title.text = "Victory!"
		end_body.text = "%s stands over the fallen beast.\nYour hero. Your fight.\n\n(+%d XP)  ·  %s" % [
			HeroData.hero_name,
			HeroData.XP_MONSTER,
			HeroData.xp_progress_label(),
		]
		retry_button.text = "Fight again"
		recreate_button.text = "Back to village"
		recreate_button.visible = true
		_show_feedback("Monster down! +%d XP" % HeroData.XP_MONSTER, 1.2)
	_refresh_xp_hud()


func _on_player_died() -> void:
	if _ended:
		return
	_ended = true
	_quest_won = false
	end_panel.visible = true
	if _quest_fight:
		QuestLog.mark_fight_lost()
		end_title.text = "Not the ending"
		end_body.text = "%s falls — but the story is not over.\nRetry keeps your hero and the quest." % HeroData.hero_name
		retry_button.text = "Retry the story fight"
		recreate_button.text = "Return to village"
		recreate_button.visible = true
	else:
		end_title.text = "Defeated"
		end_body.text = "%s falls — but the hero you made still lives.\nRetry keeps name, look, and class." % HeroData.hero_name
		retry_button.text = "Retry fight"
		recreate_button.text = "Create a new hero"
		recreate_button.visible = true
	_show_feedback("Down…", 1.0)


func _on_retry() -> void:
	if _quest_fight and not _quest.is_empty():
		var qid := String(_quest["id"])
		if _quest_won or QuestLog.get_status(qid) == QuestLog.Status.READY:
			get_tree().change_scene_to_file("res://scenes/village.tscn")
			return
		# Lost: re-arm fight and reload.
		QuestLog.begin_fight(qid)
		get_tree().change_scene_to_file("res://scenes/arena.tscn")
		return
	get_tree().change_scene_to_file("res://scenes/arena.tscn")


func _on_recreate() -> void:
	if _quest_fight:
		if not _quest_won and not _quest.is_empty():
			if QuestLog.get_status(String(_quest["id"])) != QuestLog.Status.READY:
				QuestLog.mark_fight_lost()
		get_tree().change_scene_to_file("res://scenes/village.tscn")
	else:
		# Free fight secondary: home or recreate depending on label path.
		if recreate_button.text.findn("village") >= 0:
			get_tree().change_scene_to_file("res://scenes/village.tscn")
		else:
			get_tree().change_scene_to_file("res://scenes/character_create.tscn")
