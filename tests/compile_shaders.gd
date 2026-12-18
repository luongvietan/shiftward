extends SceneTree
## Headless Shader Compile Gate (awesome-gamedev-agent-skills / godot-shaders Pattern 4).
## Loads every .gdshader in res:// and calls get_shader_uniform_list() to force full compilation.

func _initialize() -> void:
	print("=== SHIFTWARD HEADLESS SHADER COMPILATION AUDIT ===")
	var paths := _find("res://", "gdshader")
	var compiled := 0
	for path in paths:
		print("  [SHADER] Compiling %s" % path)
		var shader := load(path) as Shader
		if shader == null:
			push_error("Failed to load shader: " + path)
			quit(1)
			return
		var uniforms := shader.get_shader_uniform_list()
		print("    -> OK (%d uniforms)" % uniforms.size())
		compiled += 1
	print("=== SHADERS COMPILED: %d / %d ===" % [compiled, paths.size()])
	quit(0 if compiled == paths.size() and compiled >= 6 else 1)


func _find(dir: String, ext: String) -> PackedStringArray:
	var found := PackedStringArray()
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() == ext:
			found.append(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		if not sub.begins_with("."):
			found.append_array(_find(dir.path_join(sub), ext))
	return found
