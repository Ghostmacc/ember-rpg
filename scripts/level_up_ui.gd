extends CanvasLayer
## Mission 003: level-up that FEELS earned — white flash, chime, Heart or Sword choice.

signal choice_made(kind: String)

const LAYER_ORDER := 120

var _flash: ColorRect
var _panel: PanelContainer
var _title: Label
var _body: Label
var _btn_heart: Button
var _btn_sword: Button
var _player: AudioStreamPlayer
var _busy: bool = false
var _chime: AudioStreamWAV


func _ready() -> void:
	layer = LAYER_ORDER
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	## Prefer authored level-up WAV from art pack; keep procedural as fallback.
	if Sfx != null and Sfx.has_stream("level_up"):
		_chime = null
	else:
		_chime = _build_chime()
		_player.stream = _chime
	visible = false
	if HeroData != null:
		if not HeroData.level_up_ready.is_connected(_on_level_up_ready):
			HeroData.level_up_ready.connect(_on_level_up_ready)
		## Re-open if a save left an unspent pick.
		if HeroData.has_pending_level_up():
			call_deferred("_on_level_up_ready", HeroData.level)


func _build_ui() -> void:
	_flash = ColorRect.new()
	_flash.name = "LevelFlash"
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Color(1, 1, 0.92, 0.0)
	add_child(_flash)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(center)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(460, 280)
	center.add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_bottom", 20)
	_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 28)
	_title.text = "Level up!"
	vbox.add_child(_title)

	_body = Label.new()
	_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.custom_minimum_size = Vector2(400, 0)
	_body.text = "You earned this. Choose how your hero grows."
	vbox.add_child(_body)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	vbox.add_child(row)

	_btn_heart = Button.new()
	_btn_heart.custom_minimum_size = Vector2(180, 56)
	_btn_heart.text = "♥ Heart  (+2 max HP)"
	_btn_heart.pressed.connect(_on_heart)
	row.add_child(_btn_heart)

	_btn_sword = Button.new()
	_btn_sword.custom_minimum_size = Vector2(180, 56)
	_btn_sword.text = "⚔ Sword  (+1 damage)"
	_btn_sword.pressed.connect(_on_sword)
	row.add_child(_btn_sword)

	_player = AudioStreamPlayer.new()
	_player.bus = "Master"
	add_child(_player)


func _build_chime() -> AudioStreamWAV:
	## Tiny procedural fanfare — no asset pipeline required for prototype feel.
	var sample_rate := 22050
	var duration := 0.42
	var n := int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(n * 2)
	for i in n:
		var t := float(i) / float(sample_rate)
		var freq := 523.25
		if t >= 0.11 and t < 0.22:
			freq = 659.25
		elif t >= 0.22:
			freq = 783.99
		var env := clampf(1.0 - (t / duration), 0.0, 1.0)
		env *= clampf(t / 0.02, 0.0, 1.0) # attack
		var sample := int(sin(t * freq * TAU) * 0.38 * env * 32767.0)
		data[i * 2] = sample & 0xFF
		data[i * 2 + 1] = (sample >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = data
	return stream


func _on_level_up_ready(_new_level: int) -> void:
	if _busy:
		return
	if HeroData == null or not HeroData.has_pending_level_up():
		return
	_show_level_up()


func _show_level_up() -> void:
	_busy = true
	visible = true
	_panel.visible = true
	_title.text = "Level %d!" % HeroData.level
	_body.text = (
		"%s grows stronger.\nYou earned this — pick Heart or Sword.\n\n%s"
		% [HeroData.display_title(), HeroData.stats_summary()]
	)
	_btn_heart.disabled = false
	_btn_sword.disabled = false
	get_tree().paused = true
	_play_feel()


func _play_feel() -> void:
	if Sfx != null and Sfx.has_stream("level_up"):
		Sfx.play("level_up")
	elif _player.stream != null:
		_player.play()
	_flash.color = Color(1, 1, 0.95, 0.85)
	var tw := create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_flash, "color:a", 0.0, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _on_heart() -> void:
	_resolve("heart")


func _on_sword() -> void:
	_resolve("sword")


func _resolve(kind: String) -> void:
	if not _busy:
		return
	_btn_heart.disabled = true
	_btn_sword.disabled = true
	var ok := false
	if kind == "heart":
		ok = HeroData.choose_heart()
	else:
		ok = HeroData.choose_sword()
	if not ok:
		_busy = false
		visible = false
		get_tree().paused = false
		return
	choice_made.emit(kind)
	if HeroData.has_pending_level_up():
		## Chain multi-level awards without unpausing.
		_title.text = "Level %d!" % HeroData.level
		_body.text = (
			"Still rising! Another choice.\n\n%s" % HeroData.stats_summary()
		)
		_btn_heart.disabled = false
		_btn_sword.disabled = false
		_play_feel()
	else:
		_busy = false
		visible = false
		_panel.visible = false
		get_tree().paused = false


func is_open() -> bool:
	return _busy


func _process(_delta: float) -> void:
	## If something (smoke test / direct API) spent the pick outside the buttons, unstick.
	if _busy and HeroData != null and not HeroData.has_pending_level_up():
		_busy = false
		visible = false
		_panel.visible = false
		if get_tree() != null:
			get_tree().paused = false


func force_pick_for_tests(kind: String) -> bool:
	## Headless path: same result as clicking Heart/Sword without relying on input.
	if not HeroData.has_pending_level_up():
		return false
	if not _busy:
		_show_level_up()
	_resolve(kind)
	return true
