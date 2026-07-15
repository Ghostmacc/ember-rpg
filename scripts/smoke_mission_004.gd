extends SceneTree
## Headless smoke for Mission 004: art pack + SFX + title + dressed scenes.

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var ok := true
	print("SMOKE004: start")

	var art = root.get_node_or_null("ArtKit")
	var sfx = root.get_node_or_null("Sfx")
	var hero = root.get_node_or_null("HeroData")
	if art == null:
		print("SMOKE004 FAIL: ArtKit autoload missing")
		ok = false
	else:
		print("SMOKE004 PASS: ArtKit autoload present")
	if sfx == null:
		print("SMOKE004 FAIL: Sfx autoload missing")
		ok = false
	else:
		print("SMOKE004 PASS: Sfx autoload present")

	## Required pixel assets exist on disk / as resources.
	var required := [
		"res://assets/sprites/hero_blue_sword.png",
		"res://assets/sprites/hero_blue_bow.png",
		"res://assets/sprites/hero_green_sword.png",
		"res://assets/sprites/hero_ember_bow.png",
		"res://assets/sprites/villager_mira.png",
		"res://assets/sprites/villager_torin.png",
		"res://assets/sprites/villager_lina.png",
		"res://assets/sprites/monster_emberbeast.png",
		"res://assets/sprites/prop_well.png",
		"res://assets/sprites/hut_mira.png",
		"res://assets/tiles/village_floor.png",
		"res://assets/tiles/arena_floor.png",
		"res://assets/ui/title_banner.png",
		"res://assets/audio/sfx_hit.wav",
		"res://assets/audio/sfx_kill.wav",
		"res://assets/audio/sfx_level_up.wav",
		"res://assets/audio/sfx_quest_done.wav",
		"res://assets/audio/sfx_swing.wav",
		"res://assets/audio/sfx_bow.wav",
		"res://scenes/title_screen.tscn",
	]
	for path in required:
		if not ResourceLoader.exists(path):
			print("SMOKE004 FAIL: missing asset %s" % path)
			ok = false
		else:
			print("SMOKE004 PASS: asset %s" % path.get_file())

	## ArtKit resolves hero looks × classes.
	if art != null:
		for look in range(3):
			for cls in ["sword", "bow"]:
				var tex: Texture2D = art.hero_texture(look, cls) as Texture2D
				if tex == null:
					print("SMOKE004 FAIL: hero_texture look=%s class=%s null" % [look, cls])
					ok = false
				else:
					print("SMOKE004 PASS: hero look=%s class=%s (%dx%d)" % [look, cls, tex.get_width(), tex.get_height()])
		for who in ["mira", "torin", "lina"]:
			var vt: Texture2D = art.villager_texture(who) as Texture2D
			if vt == null:
				print("SMOKE004 FAIL: villager %s texture null" % who)
				ok = false
			else:
				print("SMOKE004 PASS: villager %s" % who)
		if art.monster_texture() == null:
			print("SMOKE004 FAIL: monster texture null")
			ok = false
		else:
			print("SMOKE004 PASS: monster texture")
		if art.ui_texture("title_banner") == null:
			print("SMOKE004 FAIL: title banner null")
			ok = false
		else:
			print("SMOKE004 PASS: title banner")

	## SFX streams load.
	if sfx != null:
		for kind in ["hit", "kill", "level_up", "quest_done", "swing", "bow"]:
			if not sfx.has_stream(kind):
				print("SMOKE004 FAIL: sfx stream missing: %s" % kind)
				ok = false
			else:
				print("SMOKE004 PASS: sfx %s" % kind)
		## Play should not crash headless.
		sfx.play("hit")
		sfx.play("quest_done")
		print("SMOKE004 PASS: sfx.play without crash")

	## Main scene is title.
	var main_scene: String = str(ProjectSettings.get_setting("application/run/main_scene"))
	if main_scene != "res://scenes/title_screen.tscn":
		print("SMOKE004 FAIL: main_scene is %s (want title_screen)" % main_scene)
		ok = false
	else:
		print("SMOKE004 PASS: main_scene is title_screen")

	## Instantiate key scenes and confirm sprites / floor art land.
	if hero != null:
		hero.start_new_hero("ArtSmoke", 2, "bow")

	var title_ps: PackedScene = load("res://scenes/title_screen.tscn") as PackedScene
	if title_ps == null:
		print("SMOKE004 FAIL: could not load title_screen")
		ok = false
	else:
		var title: Node = title_ps.instantiate()
		root.add_child(title)
		await process_frame
		var banner: TextureRect = title.get_node_or_null("%Banner") as TextureRect
		if banner == null or banner.texture == null:
			print("SMOKE004 FAIL: title banner texture not applied")
			ok = false
		else:
			print("SMOKE004 PASS: title banner applied on instance")
		title.queue_free()
		await process_frame

	var create_ps: PackedScene = load("res://scenes/character_create.tscn") as PackedScene
	if create_ps == null:
		print("SMOKE004 FAIL: character_create missing")
		ok = false
	else:
		var create: Node = create_ps.instantiate()
		root.add_child(create)
		await process_frame
		var ls: TextureRect = create.get_node_or_null("%LookSprite") as TextureRect
		if ls == null:
			print("SMOKE004 FAIL: LookSprite missing on create screen")
			ok = false
		elif ls.texture == null:
			print("SMOKE004 FAIL: create LookSprite has no texture")
			ok = false
		else:
			print("SMOKE004 PASS: create screen hero preview textured")
		create.queue_free()
		await process_frame

	var village_ps: PackedScene = load("res://scenes/village.tscn") as PackedScene
	if village_ps == null:
		print("SMOKE004 FAIL: village scene missing")
		ok = false
	else:
		var village: Node = village_ps.instantiate()
		root.add_child(village)
		await process_frame
		await process_frame
		if village.get_node_or_null("FloorArt") == null:
			print("SMOKE004 FAIL: village FloorArt not dressed")
			ok = false
		else:
			print("SMOKE004 PASS: village FloorArt present")
		var player: Node = village.get_node_or_null("Player")
		if player == null or player.get_node_or_null("Sprite") == null:
			print("SMOKE004 FAIL: village player sprite node missing")
			ok = false
		elif (player.get_node("Sprite") as Sprite2D).texture == null:
			print("SMOKE004 FAIL: village player sprite has no texture")
			ok = false
		else:
			print("SMOKE004 PASS: village player has hero texture")
		var mira: Node = village.get_node_or_null("Mira")
		if mira == null or mira.get_node_or_null("Sprite") == null or (mira.get_node("Sprite") as Sprite2D).texture == null:
			print("SMOKE004 FAIL: Mira sprite not textured (faces matter)")
			ok = false
		else:
			print("SMOKE004 PASS: Mira has face sprite")
		village.queue_free()
		await process_frame

	var arena_ps: PackedScene = load("res://scenes/arena.tscn") as PackedScene
	if arena_ps == null:
		print("SMOKE004 FAIL: arena scene missing")
		ok = false
	else:
		var arena: Node = arena_ps.instantiate()
		root.add_child(arena)
		await process_frame
		await process_frame
		if arena.get_node_or_null("FloorArt") == null:
			print("SMOKE004 FAIL: arena FloorArt not dressed")
			ok = false
		else:
			print("SMOKE004 PASS: arena FloorArt present")
		var enemy: Node = arena.get_node_or_null("Enemy")
		if enemy == null or enemy.get_node_or_null("Sprite") == null or (enemy.get_node("Sprite") as Sprite2D).texture == null:
			print("SMOKE004 FAIL: monster sprite not textured")
			ok = false
		else:
			print("SMOKE004 PASS: monster sprite textured")
		## Hurt should be callable (SFX path).
		if enemy != null and enemy.has_method("take_damage"):
			enemy.call("take_damage", 1, Vector2.ZERO)
			print("SMOKE004 PASS: enemy take_damage (hit sfx path)")
		arena.queue_free()
		await process_frame

	if ok:
		print("SMOKE004 RESULT: PASS")
		quit(0)
	else:
		print("SMOKE004 RESULT: FAIL")
		quit(1)
