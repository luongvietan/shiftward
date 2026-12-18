class_name ArtRegistry
extends RefCounted
## Cached Texture2D Registry for SHIFTWARD v0.3 (100% Pure-2D Voxel Slice & Bayer Pixel Art).
## Zero generative AI assets: all card icons & vignettes are compiled deterministically
## from the same 3D voxel blueprints and 4x4 Bayer dithering pipeline as the live diorama.

const PATHS: Dictionary = {
	"tower_T01": "res://assets/voxels/icons/icon_T01.png",
	"tower_T04": "res://assets/voxels/icons/icon_T04.png",
	"tower_T07": "res://assets/voxels/icons/icon_T07.png",
	"tower_T10": "res://assets/voxels/icons/icon_T10.png",
	"card_magma": "res://assets/voxels/icons/card_magma.png",
	"card_surge": "res://assets/voxels/icons/card_surge.png",
	"card_overclock": "res://assets/voxels/icons/card_overclock.png",
	"card_cryo": "res://assets/voxels/icons/card_cryo.png",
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
