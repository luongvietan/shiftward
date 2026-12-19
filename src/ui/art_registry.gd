class_name ArtRegistry
extends RefCounted
## Cached Texture2D Registry for SHIFTWARD v0.4 — Legends of the Faultline.
## Serves:
##  - 4-map calibrated Holo G-Buffers (`assets/art/legends/gbuffer/<ID>_{albedo,depth,normal,mask}.png`)
##  - Classic Spell / Rune Bayer Pixel Art icons (`assets/voxels/icons/*.png`)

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

const UI_PATHS: Dictionary = {
	"panel_obsidian": "res://assets/art/ui/ui_panel_obsidian_gold.png",
	"panel_modal": "res://assets/art/ui/ui_panel_modal_ornate.png",
	"btn_gold_primary": "res://assets/art/ui/ui_btn_gold_primary.png",
	"btn_gold_ornate": "res://assets/art/ui/ui_btn_gold_ornate.png",
	"btn_obsidian": "res://assets/art/ui/ui_btn_obsidian_slate.png",
	"card_back": "res://assets/art/ui/card_back_obsidian_gold.png",
	"title_crest": "res://assets/art/ui/ui_title_crest.png",
	"booster_foil": "res://assets/art/ui/booster_pack_foil.png",
}

const HD2D_UNIT_PATHS: Dictionary = {
	"legend_L01": "res://assets/art/hd2d/units/legend_L01",
	"legend_L02": "res://assets/art/hd2d/units/legend_L02",
	"legend_L03": "res://assets/art/hd2d/units/legend_L03",
	"legend_L04": "res://assets/art/hd2d/units/legend_L04",
	"legend_L05": "res://assets/art/hd2d/units/legend_L05",
	"legend_L06": "res://assets/art/hd2d/units/legend_L06",
	"enemy_crawler": "res://assets/art/hd2d/units/enemy_crawler",
	"enemy_sprinter": "res://assets/art/hd2d/units/enemy_sprinter",
	"enemy_golem": "res://assets/art/hd2d/units/enemy_golem",
	"enemy_aegis_weaver": "res://assets/art/hd2d/units/enemy_aegis_weaver",
	"enemy_rift_stalker": "res://assets/art/hd2d/units/enemy_rift_stalker",
	"enemy_anchor_brute": "res://assets/art/hd2d/units/enemy_anchor_brute",
	"landmark_core": "res://assets/art/hd2d/props/landmark_core",
	"landmark_anchor": "res://assets/art/hd2d/props/landmark_anchor",
	"prop_sakura_tree": "res://assets/art/hd2d/props/prop_sakura_tree",
	"prop_pine_tree": "res://assets/art/hd2d/props/prop_pine_tree",
	"prop_windsock": "res://assets/art/hd2d/props/prop_windsock",
}

const HD2D_SLAB_PATHS: Dictionary = {
	"slab_path_cobble": "res://assets/art/hd2d/slabs/slab_path_cobble.png",
	"slab_high_pedestal": "res://assets/art/hd2d/slabs/slab_high_pedestal.png",
	"slab_anchor_pillar": "res://assets/art/hd2d/slabs/slab_anchor_pillar.png",
	"slab_spawn_breach": "res://assets/art/hd2d/slabs/slab_spawn_breach.png",
	"slab_core_sanctum": "res://assets/art/hd2d/slabs/slab_core_sanctum.png",
}

const HD2D_PROP_PATHS: Dictionary = {
	"prop_brazier": "res://assets/art/hd2d/props/prop_brazier.png",
	"prop_sentinel_obelisk": "res://assets/art/hd2d/props/prop_sentinel_obelisk.png",
}

const HD2D_ENV_PATHS: Dictionary = {
	"albedo": "res://assets/art/hd2d/env/sanctuary_bg_albedo.png",
	"depth": "res://assets/art/hd2d/env/sanctuary_bg_depth.png",
	"normal": "res://assets/art/hd2d/env/sanctuary_bg_normal.png",
}

const HD2D_VFX_PATHS: Dictionary = {
	"PYRO": "res://assets/art/hd2d/vfx/vfx_pyro_burst.png",
	"VOLT": "res://assets/art/hd2d/vfx/vfx_volt_arc.png",
	"CRYO": "res://assets/art/hd2d/vfx/vfx_cryo_shard.png",
	"CORRODE": "res://assets/art/hd2d/vfx/vfx_corrode_splash.png",
	"KINETIC": "res://assets/art/hd2d/vfx/vfx_kinetic_slash.png",
	"AETHER": "res://assets/art/hd2d/vfx/vfx_aether_rift.png",
	"OVERCLOCK": "res://assets/art/hd2d/vfx/vfx_overclock_sigil.png",
	"SCORCH": "res://assets/art/hd2d/vfx/vfx_scorch_decal.png",
}

static var _cache: Dictionary = {}
static var _gbuffer_cache: Dictionary = {} # legend_id -> { "albedo", "depth", "normal", "mask" }
static var _hd2d_unit_cache: Dictionary = {} # model_name -> { "albedo", "normal" }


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


static func get_ui_tex(key: String) -> Texture2D:
	if not UI_PATHS.has(key):
		return null
	return _load_tex_path(String(UI_PATHS[key]))


static func get_relic_icon(relic_id: String) -> Texture2D:
	if relic_id == "":
		return null
	return _load_tex_path("res://assets/art/ui/relics/relic_%s.png" % relic_id)


static func get_hd2d_unit(model_name: String) -> Dictionary:
	if model_name == "" or not HD2D_UNIT_PATHS.has(model_name):
		return {}
	if _hd2d_unit_cache.has(model_name):
		return _hd2d_unit_cache[model_name] as Dictionary
	var base := String(HD2D_UNIT_PATHS[model_name])
	var alb := _load_tex_path(base + ".png")
	var nrm := _load_tex_path(base + "_normal.png")
	if alb != null:
		var bundle := { "albedo": alb, "normal": nrm }
		_hd2d_unit_cache[model_name] = bundle
		return bundle
	return {}


static func get_hd2d_slab(slab_key: String) -> Texture2D:
	if not HD2D_SLAB_PATHS.has(slab_key):
		return null
	return _load_tex_path(String(HD2D_SLAB_PATHS[slab_key]))


static func get_hd2d_prop(prop_key: String) -> Texture2D:
	if not HD2D_PROP_PATHS.has(prop_key):
		return null
	return _load_tex_path(String(HD2D_PROP_PATHS[prop_key]))


static func get_hd2d_env(map_key: String) -> Texture2D:
	if not HD2D_ENV_PATHS.has(map_key):
		return null
	return _load_tex_path(String(HD2D_ENV_PATHS[map_key]))


static func get_hd2d_vfx(vfx_key: String) -> Texture2D:
	var k := vfx_key.to_upper()
	if not HD2D_VFX_PATHS.has(k):
		return null
	return _load_tex_path(String(HD2D_VFX_PATHS[k]))


static func _load_tex_path(res_path: String) -> Texture2D:
	if _cache.has(res_path):
		return _cache[res_path] as Texture2D
	if ResourceLoader.exists(res_path):
		var tex := load(res_path) as Texture2D
		if tex != null:
			_cache[res_path] = tex
			return tex
	# Fallback runtime image load for freshly generated PNGs before editor reimport
	if FileAccess.file_exists(res_path):
		var img := Image.load_from_file(ProjectSettings.globalize_path(res_path))
		if img != null and not img.is_empty():
			img.generate_mipmaps()
			var itex := ImageTexture.create_from_image(img)
			_cache[res_path] = itex
			return itex
	return null


static func _gbuffer_base_dir(card_id: String) -> String:
	return "res://assets/art/legends/gbuffer/%s" % card_id if card_id.begins_with("L") else "res://assets/art/cards/gbuffer/%s" % card_id


static func _frame_path(card_id: String) -> String:
	return "res://assets/art/legends/frames/%s_frame.png" % card_id if card_id.begins_with("L") else "res://assets/art/cards/frames/%s_frame.png" % card_id


static func get_card_gbuffer(card_id: String) -> Dictionary:
	## Returns { "albedo", "depth", "normal", "mask" } Texture2Ds for any Legend (L01..L06) or luxury Spell/Rune (C05..C10).
	if card_id == "":
		return {}
	if _gbuffer_cache.has(card_id):
		return _gbuffer_cache[card_id] as Dictionary
	var base := _gbuffer_base_dir(card_id)
	var alb := _load_tex_path(base + "_albedo.png")
	var dep := _load_tex_path(base + "_depth.png")
	var nrm := _load_tex_path(base + "_normal.png")
	var msk := _load_tex_path(base + "_mask.png")
	if alb != null and dep != null and nrm != null and msk != null:
		var bundle := { "albedo": alb, "depth": dep, "normal": nrm, "mask": msk }
		_gbuffer_cache[card_id] = bundle
		return bundle
	return {}


static func has_card_gbuffer(card_id: String) -> bool:
	return not get_card_gbuffer(card_id).is_empty()


static func get_card_frame(card_id: String) -> Texture2D:
	## Returns the sculpted obsidian-and-gold card frame overlay PNG for Legends (L*) or luxury Spells/Runes (C05..C10).
	if card_id == "":
		return null
	return _load_tex_path(_frame_path(card_id))


static func get_legend_gbuffer(legend_id: String) -> Dictionary:
	## Back-compat wrapper returning { "albedo", "depth", "normal", "mask" } for Legend/Spell IDs.
	return get_card_gbuffer(legend_id)


static func has_legend_gbuffer(legend_id: String) -> bool:
	return has_card_gbuffer(legend_id)


static func get_legend_frame(legend_id: String) -> Texture2D:
	## Back-compat wrapper returning sculpted frame PNG for Legend/Spell IDs.
	return get_card_frame(legend_id)


static func get_frame_break_zone() -> Texture2D:
	## Returns the shared 3D Frame-Break Safe Zone texture (R=safe popout rails/corners, G=solid frame alpha).
	return _load_tex_path("res://assets/art/legends/frames/frame_break_zone.png")


static func clear_gbuffer_cache() -> void:
	_gbuffer_cache.clear()


static func get_card_art(card_def: Dictionary) -> Texture2D:
	var cid := String(card_def.get("id", ""))
	var gb := get_card_gbuffer(cid)
	if gb.has("albedo"):
		return gb["albedo"] as Texture2D
	match cid:
		"C01": return get_tex("tower_T01")
		"C02": return get_tex("tower_T04")
		"C03": return get_tex("tower_T07")
		"C04": return get_tex("tower_T10")
		"C05", "C09": return get_tex("card_magma")
		"C06", "C08": return get_tex("card_surge")
		"C07", "C10": return get_tex("card_overclock")
		"C11", "C12": return get_tex("card_cryo")
	return get_tex("card_overclock")


static func is_card_art_sprite(card_def: Dictionary) -> bool:
	var cid := String(card_def.get("id", ""))
	if cid.begins_with("L") and has_legend_gbuffer(cid):
		return false
	return String(card_def.get("category", "")) == "TOWER"
