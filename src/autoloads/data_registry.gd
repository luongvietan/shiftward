extends Node
## Autoload DataRegistry: loads & caches all JSON gameplay data (works in Engine + Headless).

var towers: Dictionary = {}
var cards: Dictionary = {}
var enemies: Dictionary = {}
var relics: Dictionary = {}
var waves: Array = []
var starter_deck: Array = []


func _ready() -> void:
	reload_all()


func get_bundle() -> Dictionary:
	if towers.is_empty():
		return reload_all()
	return {
		"towers": towers,
		"cards": cards,
		"enemies": enemies,
		"relics": relics,
		"waves": waves,
		"starter_deck": starter_deck,
	}


func reload_all() -> Dictionary:
	var bundle := load_bundle_static()
	towers = bundle["towers"]
	cards = bundle["cards"]
	enemies = bundle["enemies"]
	relics = bundle["relics"]
	waves = bundle["waves"]
	starter_deck = bundle["starter_deck"]
	return bundle


static func load_bundle_static() -> Dictionary:
	var t_json := _read_json("res://data/towers.json")
	var c_json := _read_json("res://data/cards.json")
	var e_json := _read_json("res://data/enemies.json")
	var w_json := _read_json("res://data/waves.json")
	var r_json := _read_json("res://data/relics.json")

	var t_map := {}
	for t in t_json.get("towers", []):
		t_map[String(t["id"])] = t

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
		"towers": t_map,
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
