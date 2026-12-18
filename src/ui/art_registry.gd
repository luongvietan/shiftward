class_name ArtRegistry
extends RefCounted
## Cached Texture2D Registry for SHIFTWARD v0.2 Nano Banana 3 Hand-Painted Assets.
## All textures follow create-game-assets standards (multiple-of-4, verified alpha matte, recorded provenance).

const PATHS: Dictionary = {
	"bg_arena": "res://assets/art/bg/bg_citadel_arena.png",
	"key_art_title": "res://assets/art/bg/key_art_title.png",
	"tower_T01": "res://assets/art/sprites/tower_pyro_ballista.png",
	"tower_T04": "res://assets/art/sprites/tower_volt_pylon.png",
	"tower_T07": "res://assets/art/sprites/tower_cryo_spire.png",
	"tower_T10": "res://assets/art/sprites/tower_kinetic_trebuchet.png",
	"enemy_crawler": "res://assets/art/sprites/enemy_crawler.png",
	"enemy_sprinter": "res://assets/art/sprites/enemy_sprinter.png",
	"enemy_golem": "res://assets/art/sprites/enemy_golem.png",
	"enemy_anchor_brute": "res://assets/art/sprites/enemy_boss_anchor_brute.png",
	"landmark_core": "res://assets/art/sprites/landmark_core_citadel.png",
	"landmark_anchor": "res://assets/art/sprites/landmark_anchor_pillar.png",
	"card_magma": "res://assets/art/cards/card_magma_sweep.png",
	"card_surge": "res://assets/art/cards/card_tectonic_surge.png",
	"card_overclock": "res://assets/art/cards/card_overclock_rune.png",
	"card_cryo": "res://assets/art/cards/card_cryo_flux.png",
}

static var _cache: Dictionary = {}


static func get_tex(key: String) -> Texture2D:
	if _cache.has(key):
		return _cache[key] as Texture2D
	if not PATHS.has(key):
		return null
	var p: String = PATHS[key]
	if ResourceLoader.exists(p):
		var tex := load(p) as Texture2D
		_cache[key] = tex
		return tex
	return null


static func get_card_art(card_def: Dictionary) -> Texture2D:
	var cid := String(card_def.get("id", ""))
	match cid:
		"C01": return get_tex("tower_T01")
		"C02": return get_tex("tower_T04")
		"C03": return get_tex("tower_T07")
		"C04": return get_tex("tower_T10")
		"C05", "C09": return get_tex("card_magma")
		"C06", "C08": return get_tex("card_surge")
		"C07", "C10": return get_tex("card_overclock")
		"C11", "C12": return get_tex("card_cryo")
	return get_tex("card_surge")


static func is_card_art_sprite(card_def: Dictionary) -> bool:
	return String(card_def.get("category", "")) == "TOWER"
