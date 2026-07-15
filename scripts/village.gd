extends Node2D
## Emberhollow. Walk, talk, carry little stories, come home to end them.

@onready var player: CharacterBody2D = $Player
@onready var hud_name: Label = %HudName
@onready var hud_hint: Label = %HudHint
@onready var rest_banner: Label = %RestBanner
@onready var dialogue_panel: PanelContainer = %DialoguePanel
@onready var dialogue_title: Label = %DialogueTitle
@onready var dialogue_body: Label = %DialogueBody
@onready var btn_primary: Button = %BtnPrimary
@onready var btn_secondary: Button = %BtnSecondary
@onready var btn_close: Button = %BtnClose
@onready var journal_panel: PanelContainer = %JournalPanel
@onready var journal_list: VBoxContainer = %JournalList
@onready var journal_empty: Label = %JournalEmpty
@onready var ending_panel: PanelContainer = %EndingPanel
@onready var ending_title: Label = %EndingTitle
@onready var ending_body: Label = %EndingBody
@onready var ending_close: Button = %EndingClose

var _near_villager: Area2D = null
var _talk_quest_id: String = ""
var _mode: String = "idle" # idle | hook | accepted | resolve
var _player_input_locked: bool = false


func _ready() -> void:
	dialogue_panel.visible = false
	journal_panel.visible = false
	ending_panel.visible = false
	hud_name.text = "%s · %s" % [HeroData.display_title(), HeroData.xp_progress_label()]
	hud_hint.text = "WASD move · E talk · J journal · Emberhollow"
	_dress_village()
	_refresh_rest_banner()
	QuestLog.quests_changed.connect(_on_quests_changed)
	if HeroData.xp_changed.is_connected(_on_xp_changed) == false:
		HeroData.xp_changed.connect(_on_xp_changed)
	if HeroData.stats_changed.is_connected(_on_stats_changed) == false:
		HeroData.stats_changed.connect(_on_stats_changed)
	for v in get_tree().get_nodes_in_group("villager"):
		if v.has_signal("interaction_available_changed"):
			v.interaction_available_changed.connect(_on_villager_near)
	if player.has_node("SwordVisual"):
		player.get_node("SwordVisual").visible = false
	if player.has_node("BowVisual"):
		player.get_node("BowVisual").visible = false
	player.set_meta("peaceful", true)
	## Persist when you come home — the hero lives between sessions.
	HeroData.save_game()
	## Unspent level pick from a prior save re-opens via LevelUpUI autoload.


func _dress_village() -> void:
	## Swap graybox polys for pixel floor + props when art pack is present.
	if ArtKit == null:
		return
	var floor_tex := ArtKit.tile_texture("village_floor")
	if floor_tex != null and has_node("Floor"):
		var floor_poly: Polygon2D = $Floor
		floor_poly.visible = false
		var floor_sprite := Sprite2D.new()
		floor_sprite.name = "FloorArt"
		floor_sprite.texture = floor_tex
		floor_sprite.centered = true
		floor_sprite.position = Vector2.ZERO
		floor_sprite.z_index = -3
		floor_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(floor_sprite)
		move_child(floor_sprite, 0)
	if has_node("Path"):
		$Path.visible = false
	_replace_prop("Well", "prop_well", Vector2(0, -40), -1)
	_replace_prop("HutMira", "hut_mira", Vector2(-280, -140), -1)
	_replace_prop("HutTorin", "hut_torin", Vector2(280, -100), -1)
	_replace_prop("HutLina", "hut_lina", Vector2(40, 150), -1)
	## Decorative trees + flowers
	for p in [
		Vector2(-400, -200), Vector2(400, -220), Vector2(-380, 200),
		Vector2(380, 180), Vector2(-120, -250), Vector2(150, -260),
	]:
		var tree := Sprite2D.new()
		var ttex := ArtKit.prop_texture("prop_tree")
		if ttex == null:
			break
		tree.texture = ttex
		tree.position = p
		tree.z_index = -1
		tree.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(tree)
	for p in [Vector2(-160, 40), Vector2(120, 60), Vector2(-40, 200), Vector2(260, 40)]:
		var fl := Sprite2D.new()
		var ftex := ArtKit.prop_texture("prop_flowers")
		if ftex == null:
			break
		fl.texture = ftex
		fl.position = p
		fl.z_index = -1
		fl.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(fl)


func _replace_prop(node_name: String, art_name: String, pos: Vector2, z: int) -> void:
	if has_node(node_name):
		get_node(node_name).visible = false
	var tex := ArtKit.prop_texture(art_name)
	if tex == null:
		if has_node(node_name):
			get_node(node_name).visible = true
		return
	var spr := Sprite2D.new()
	spr.name = node_name + "Art"
	spr.texture = tex
	spr.position = pos
	spr.z_index = z
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(spr)


func _on_xp_changed(_cur: int, _need: int, _lv: int) -> void:
	hud_name.text = "%s · %s" % [HeroData.display_title(), HeroData.xp_progress_label()]


func _on_stats_changed() -> void:
	hud_name.text = "%s · %s · %s" % [
		HeroData.display_title(),
		HeroData.xp_progress_label(),
		HeroData.stats_summary(),
	]


func _process(_delta: float) -> void:
	if _player_input_locked:
		return
	if Input.is_action_just_pressed("journal"):
		_toggle_journal()
	if Input.is_action_just_pressed("interact"):
		if dialogue_panel.visible or ending_panel.visible or journal_panel.visible:
			return
		if _near_villager != null:
			_open_talk(_near_villager)


func _on_villager_near(villager: Node, available: bool) -> void:
	if available:
		_near_villager = villager as Area2D
	elif _near_villager == villager:
		_near_villager = null


func _on_quests_changed() -> void:
	_refresh_rest_banner()
	if journal_panel.visible:
		_rebuild_journal()


func _refresh_rest_banner() -> void:
	var line := QuestLog.village_rest_line()
	if line.is_empty():
		rest_banner.text = "Emberhollow · talk to villagers for little stories"
	else:
		rest_banner.text = line


func _set_locked(locked: bool) -> void:
	_player_input_locked = locked
	if player == null:
		return
	if locked:
		player.velocity = Vector2.ZERO
		player.set_physics_process(false)
	else:
		player.set_physics_process(true)


func _open_talk(villager: Area2D) -> void:
	if not villager.has_method("get_quest_id"):
		return
	_talk_quest_id = villager.get_quest_id()
	var q: Dictionary = QuestLog.get_quest(_talk_quest_id)
	if q.is_empty():
		return
	var st: int = QuestLog.get_status(_talk_quest_id)
	dialogue_panel.visible = true
	journal_panel.visible = false
	_set_locked(true)
	dialogue_title.text = "%s · %s" % [q["giver"], q["giver_title"]]
	btn_close.text = "Step back"
	btn_close.visible = true

	match st:
		QuestLog.Status.AVAILABLE:
			_mode = "hook"
			dialogue_body.text = QuestLog.format_story(String(q["hook"]))
			btn_primary.text = "I'll help"
			btn_primary.visible = true
			btn_secondary.visible = false
		QuestLog.Status.ACTIVE:
			_mode = "accepted"
			dialogue_body.text = QuestLog.format_story(String(q["accept_line"])) + "\n\n(The beast waits at %s.)" % q["place"]
			btn_primary.text = "Go to %s" % q["place"]
			btn_primary.visible = true
			btn_secondary.visible = false
		QuestLog.Status.READY:
			_mode = "resolve"
			dialogue_body.text = "You've returned. %s looks at you — waiting for the ending." % q["giver"]
			btn_primary.text = "Tell what happened"
			btn_primary.visible = true
			btn_secondary.visible = false
		QuestLog.Status.DONE:
			_mode = "idle"
			dialogue_body.text = "\"%s.\" %s smiles. The tale is already finished. Go rest, or find another story." % [
				HeroData.hero_name if not HeroData.hero_name.is_empty() else "Hero",
				q["giver"],
			]
			btn_primary.visible = false
			btn_secondary.visible = false
		_:
			dialogue_body.text = "..."
			btn_primary.visible = false
			btn_secondary.visible = false


func _on_primary() -> void:
	var q: Dictionary = QuestLog.get_quest(_talk_quest_id)
	if q.is_empty():
		_close_dialogue()
		return
	match _mode:
		"hook":
			if QuestLog.accept(_talk_quest_id):
				_mode = "accepted"
				dialogue_body.text = QuestLog.format_story(String(q["accept_line"])) + "\n\n(Journal updated — J to open.)"
				btn_primary.text = "Go to %s" % q["place"]
				btn_primary.visible = true
		"accepted":
			if QuestLog.begin_fight(_talk_quest_id):
				get_tree().change_scene_to_file("res://scenes/arena.tscn")
		"resolve":
			_play_ending(q)
		_:
			_close_dialogue()


func _play_ending(q: Dictionary) -> void:
	if not QuestLog.complete(_talk_quest_id):
		_close_dialogue()
		return
	if Sfx != null:
		Sfx.play("quest_done")
	dialogue_panel.visible = false
	ending_panel.visible = true
	ending_title.text = "Tale complete · %s" % q["title"]
	ending_body.text = QuestLog.format_story(String(q["resolve"]))
	ending_body.text += "\n\n(+%d XP for closing the tale) · %s" % [
		HeroData.XP_QUEST,
		HeroData.xp_progress_label(),
	]
	if QuestLog.all_done():
		ending_body.text += "\n\n—\n" + QuestLog.village_rest_line()
	_set_locked(true)
	HeroData.save_game()


func _on_secondary() -> void:
	_close_dialogue()


func _on_close_dialogue() -> void:
	_close_dialogue()


func _close_dialogue() -> void:
	dialogue_panel.visible = false
	_mode = "idle"
	_talk_quest_id = ""
	if not ending_panel.visible and not journal_panel.visible:
		_set_locked(false)


func _on_ending_close() -> void:
	ending_panel.visible = false
	_set_locked(false)
	_refresh_rest_banner()


func _toggle_journal() -> void:
	if dialogue_panel.visible or ending_panel.visible:
		return
	journal_panel.visible = not journal_panel.visible
	if journal_panel.visible:
		_rebuild_journal()
		_set_locked(true)
	else:
		_set_locked(false)


func _on_journal_close() -> void:
	journal_panel.visible = false
	_set_locked(false)


func _rebuild_journal() -> void:
	for c in journal_list.get_children():
		c.queue_free()
	var entries: Array[Dictionary] = QuestLog.journal_entries()
	journal_empty.visible = entries.is_empty()
	if entries.is_empty():
		journal_empty.text = "No tales yet.\nTalk to Mira, Torin, or Lina — their stories live here once you take them."
		return
	for e in entries:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 4)
		var title := Label.new()
		title.text = "%s  ·  %s" % [e["title"], e["status_label"]]
		title.add_theme_font_size_override("font_size", 16)
		var giver := Label.new()
		giver.text = "From %s" % e["giver"]
		giver.modulate = Color(0.75, 0.78, 0.7)
		var body := Label.new()
		body.text = String(e["body"])
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.custom_minimum_size = Vector2(420, 0)
		box.add_child(title)
		box.add_child(giver)
		box.add_child(body)
		var sep := HSeparator.new()
		journal_list.add_child(box)
		journal_list.add_child(sep)
