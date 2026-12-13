extends RefCounted
## Loads the game library (~/arcade/games.json, else the bundled example),
## resolves relative paths against the library folder, and checks each game.
## Every game dict comes back with "ok" (bool) and "problem" (String).

const USER_LIBRARY_DIR := "/arcade"  # under $HOME
const TYPES := ["dosbox", "wine", "native"]


static func library_dir() -> String:
	return OS.get_environment("HOME") + USER_LIBRARY_DIR


static func load_games(builtin_path: String) -> Array:
	var base := library_dir()
	var path := base + "/games.json"
	if not FileAccess.file_exists(path):
		path = builtin_path
		base = ProjectSettings.globalize_path("res://data")

	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_warning("No game library at %s" % path)
		return []
	var data = JSON.parse_string(f.get_as_text())
	var raw: Array = []
	if data is Dictionary and data.get("games") is Array:
		raw = data["games"]
	elif data is Array:
		raw = data
	else:
		push_warning("Could not parse %s" % path)

	var games: Array = []
	for item in raw:
		if item is Dictionary:
			games.append(_normalize(item, base))
	return games


static func _normalize(src: Dictionary, base: String) -> Dictionary:
	var g := src.duplicate(true)

	# Skeleton-era schema: {"launch": {"cwd", "cmd", "args"}}.
	if g.get("launch") is Dictionary:
		var l: Dictionary = g["launch"]
		if not g.has("cwd"):
			g["cwd"] = l.get("cwd", "")
		if not g.has("exe"):
			g["exe"] = l.get("cmd", "")
		if not g.has("args"):
			g["args"] = l.get("args", [])
		if not g.has("type"):
			g["type"] = "dosbox" if str(g["exe"]) == "dosbox" else "native"

	g["type"] = str(g.get("type", "native"))
	g["exe"] = str(g.get("exe", ""))
	g["cwd"] = _abs(str(g.get("cwd", "")), base)
	g["prefix"] = _abs(str(g.get("prefix", "-")), base)
	for key in ["profile", "art", "preview"]:
		g[key] = _abs(str(g.get(key, "")), base)

	var args: Array = []
	for a in g.get("args", []):
		args.append(str(a))
	g["args"] = args

	g["problem"] = _check(g)
	g["ok"] = g["problem"] == ""
	return g


static func _abs(p: String, base: String) -> String:
	if p == "" or p == "-" or p.begins_with("/"):
		return p
	if p.begins_with("~/"):
		return OS.get_environment("HOME") + p.substr(1)
	return base.path_join(p)


static func _check(g: Dictionary) -> String:
	if not TYPES.has(g["type"]):
		return "unknown type '%s'" % g["type"]
	if g["exe"] == "":
		return "no exe set"
	if not DirAccess.dir_exists_absolute(g["cwd"]):
		return "game folder not found"
	match g["type"]:
		"wine":
			if not DirAccess.dir_exists_absolute(g["prefix"]):
				return "wine prefix not found"
			var exe: String = g["exe"]
			if not exe.begins_with("/"):
				exe = str(g["cwd"]).path_join(exe)
			if not FileAccess.file_exists(exe):
				return "exe not found"
		"dosbox":
			for a in g["args"]:
				var arg := str(a)
				if arg.ends_with(".conf") and not FileAccess.file_exists(str(g["cwd"]).path_join(arg)):
					return "conf not found: %s" % arg.get_file()
	return ""
