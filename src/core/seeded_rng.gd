class_name SeededRng
extends RefCounted
## Multi-stream deterministic PRNG (SplitMix-seeded Godot RandomNumberGenerator per stream).
## Keeps Deck, Reward, Combat, Map, and Event streams isolated from each other.

const STREAM_SALTS := {
	"deck": 0x1E3779B97F4A7C15,
	"reward": 0x3F58476D1CE4E5B9,
	"combat": 0x14D049BB133111EB,
	"map": 0x56E8FEB86659FD93,
	"event": 0x20761D6478BD642F,
}

var master_seed: int = 20261218
var _streams: Dictionary = {}


func _init(seed_val: int = 20261218) -> void:
	reseed(seed_val)


func reseed(seed_val: int) -> void:
	master_seed = seed_val
	_streams.clear()
	for key in STREAM_SALTS.keys():
		var rng := RandomNumberGenerator.new()
		rng.seed = int(seed_val ^ int(STREAM_SALTS[key]))
		_streams[key] = rng


func get_stream(stream_name: String) -> RandomNumberGenerator:
	if not _streams.has(stream_name):
		var rng := RandomNumberGenerator.new()
		rng.seed = int(master_seed ^ hash(stream_name))
		_streams[stream_name] = rng
	return _streams[stream_name]


func randi_range(stream_name: String, from_val: int, to_val: int) -> int:
	return get_stream(stream_name).randi_range(from_val, to_val)


func randf(stream_name: String) -> float:
	return get_stream(stream_name).randf()


func shuffle(stream_name: String, arr: Array) -> void:
	var rng := get_stream(stream_name)
	for i in range(arr.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func serialize_streams() -> Dictionary:
	var out: Dictionary = {}
	for sk in _streams.keys():
		var gen: RandomNumberGenerator = _streams[sk]
		out[String(sk)] = {
			"seed": str(gen.seed),
			"state": str(gen.state),
		}
	return out


func restore_streams(streams_dict: Dictionary) -> void:
	_streams.clear()
	for sk in streams_dict.keys():
		var sname := String(sk)
		var s_meta: Variant = streams_dict[sk]
		if typeof(s_meta) != TYPE_DICTIONARY:
			continue
		var md: Dictionary = s_meta
		var gen := RandomNumberGenerator.new()
		gen.seed = String(md.get("seed", str(master_seed))).to_int()
		gen.state = String(md.get("state", str(gen.state))).to_int()
		_streams[sname] = gen
