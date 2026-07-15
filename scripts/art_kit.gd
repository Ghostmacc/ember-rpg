extends Node
## Mission 004: resolve pixel sprites for heroes, villagers, monsters.

const LOOK_NAMES: Array[String] = ["blue", "green", "ember"]

const HERO_PATH := "res://assets/sprites/hero_%s_%s.png"
const VILLAGER_PATH := "res://assets/sprites/villager_%s.png"
const MONSTER_PATH := "res://assets/sprites/monster_emberbeast.png"


func hero_texture(look_index: int, hero_class: String) -> Texture2D:
	var look := LOOK_NAMES[clampi(look_index, 0, LOOK_NAMES.size() - 1)]
	var cls := "sword" if hero_class != "bow" else "bow"
	var path := HERO_PATH % [look, cls]
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func villager_texture(villager_id: String) -> Texture2D:
	var path := VILLAGER_PATH % villager_id
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func monster_texture() -> Texture2D:
	if ResourceLoader.exists(MONSTER_PATH):
		return load(MONSTER_PATH) as Texture2D
	return null


func prop_texture(name: String) -> Texture2D:
	var path := "res://assets/sprites/%s.png" % name
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func tile_texture(name: String) -> Texture2D:
	var path := "res://assets/tiles/%s.png" % name
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null


func ui_texture(name: String) -> Texture2D:
	var path := "res://assets/ui/%s.png" % name
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	return null
