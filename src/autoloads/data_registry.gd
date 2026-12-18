extends Node
## Autoload DataRegistry: loads & caches all JSON gameplay data (Legends v0.4 + Classic Spells/Runes).

var legends: Dictionary = {}
var towers: Dictionary = {} # Compatibility alias populated from legends (+ legacy towers if any)
var seals: Dictionary = {}
var elements: Dictionary = {}
var cards: Dictionary = {}
var enemies: Dictionary = {}
var relics: Dictionary = {}
var waves: Array = []
var starter_deck: Array = []


func _ready() -> void:
	reload_all()


func get_bundle() -> Dictionary:
	if legends.is_empty():
		return reload_all()
	return {
		"legends": legends,
		"towers": towers,
		"seals": seals,
		"elements": elements,
		"cards": cards,
		"enemies": enemies,
		"relics": relics,
		"waves": waves,
		"starter_deck": starter_deck,
	}


func reload_all() -> Dictionary:
	var bundle := load_bundle_static()
	legends = bundle["legends"]
	towers = bundle["towers"]
	seals = bundle["seals"]
	elements = bundle["elements"]
	cards = bundle["cards"]
	enemies = bundle["enemies"]
	relics = bundle["relics"]
	waves = bundle["waves"]
	starter_deck = bundle["starter_deck"]
	return bundle


static func load_bundle_static() -> Dictionary:
	var l_json := _read_json("res://data/legends.json")
	var c_json := _read_json("res://data/cards.json")
	var e_json := _read_json("res://data/enemies.json")
	var w_json := _read_json("res://data/waves.json")
	var r_json := _read_json("res://data/relics.json")

	var l_map := {}
	var t_map := {}
	for lg in l_json.get("legends", []):
		var lid := String(lg["id"])
		l_map[lid] = lg
		t_map[lid] = lg

	# Keep legacy T01/T04/T07/T10 aliases mapped cleanly to L01..L04 for backward safety
	if l_map.has("L01"): t_map["T01"] = l_map["L01"]
	if l_map.has("L02"): t_map["T04"] = l_map["L02"]
	if l_map.has("L03"): t_map["T07"] = l_map["L03"]
	if l_map.has("L04"): t_map["T10"] = l_map["L04"]

	var c_map := {}
	for c in c_json.get("cards", []):
		c_map[String(c["id"])] = c

	var e_map := {}
	for e in e_json.get("enemies", []):
		e_map[String(e["id"])] = e

	var r_map := {}
	for r in r_json.get("relics", []):
		r_map[String(r["id"])] = r

	return {
		"legends": l_map,
		"towers": t_map,
		"seals": l_json.get("seals", {}),
		"elements": l_json.get("elements", {}),
		"cards": c_map,
		"enemies": e_map,
		"relics": r_map,
		"waves": w_json.get("waves", []),
		"starter_deck": c_json.get("starter_deck", []),
	}


static func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("DataRegistry: Missing JSON file: " + path)
		return {}
	var txt := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(txt)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("DataRegistry: Invalid JSON in " + path)
		return {}
	return parsed
