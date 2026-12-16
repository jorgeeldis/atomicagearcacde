extends Node
## Starts a game through deploy/run_game.sh with its AntiMicroX profile and emits
## `finished` once the game has fully exited (for Wine: once its wineserver is idle,
## so GOG launchers that spawn the real exe and exit don't fool us).

signal finished

const POLL_SECONDS := 0.5

var running := false
var _pid := -1
var _combo_pid := -1
var _amx_pid := -1
var _poll: Timer
var _run_script := ""
var _combo_script := ""


func _ready() -> void:
	_run_script = ProjectSettings.globalize_path("res://deploy/run_game.sh")
	_combo_script = ProjectSettings.globalize_path("res://deploy/combo_watch.py")
	_poll = Timer.new()
	_poll.wait_time = POLL_SECONDS
	_poll.timeout.connect(_check)
	add_child(_poll)


## Returns "" on success, otherwise an error message.
func launch(game: Dictionary) -> String:
	if running:
		return "a game is already running"

	_stop_antimicrox()
	var profile: String = game.get("profile", "")
	if profile != "" and FileAccess.file_exists(profile):
		_amx_pid = OS.create_process("antimicrox", ["--hidden", "--profile", profile])
	elif profile != "":
		push_warning("AntiMicroX profile not found: %s" % profile)

	# env VAR=... bash run_game.sh <type> <cwd> <prefix> <exe> [args...]
	var args := PackedStringArray(["BOX64_LOG=0", "BOX64_NOBANNER=1"])
	var is_wine: bool = game["type"] == "wine"
	var overrides := str(game.get("dll_overrides", ""))
	if is_wine and overrides != "":
		args.append("WINEDLLOVERRIDES=" + overrides)
	args.append_array(PackedStringArray(["/bin/bash", _run_script, game["type"], game["cwd"], game["prefix"]]))

	# Old DirectDraw games that can't switch the real screen mode run inside a
	# Wine virtual desktop of the given size, e.g. "virtual_desktop": "640x480".
	var desktop := str(game.get("virtual_desktop", ""))
	if is_wine and desktop != "":
		args.append_array(PackedStringArray(["explorer", "/desktop=atomic,%s" % desktop]))
	args.append(game["exe"])
	args.append_array(PackedStringArray(game["args"]))
	_pid = OS.create_process("/usr/bin/env", args)
	if _pid <= 0:
		_stop_antimicrox()
		return "could not start run_game.sh"

	# Start + Coin (held) closes any game, independent of AntiMicroX profiles.
	_combo_pid = OS.create_process("/usr/bin/python3", [_combo_script])

	running = true
	_poll.start()
	return ""


## Closes the running game (same as the Start + Coin combo).
func quit_game() -> void:
	OS.execute("/bin/bash", [ProjectSettings.globalize_path("res://deploy/quit_game.sh")])


func _check() -> void:
	if OS.is_process_running(_pid):
		return
	_poll.stop()
	running = false
	_pid = -1
	if _combo_pid > 0:
		OS.kill(_combo_pid)
		_combo_pid = -1
	_stop_antimicrox()
	finished.emit()


func _stop_antimicrox() -> void:
	# AntiMicroX is single-instance: if the old one is still shutting down, a new
	# "--profile" start just hands off to it and exits, keeping the old mapping.
	# So wait until it's really gone (up to 3 s), then force it.
	OS.execute("pkill", ["-x", "antimicrox"])
	for i in 30:
		# is_process_running() also reaps our own child, so no <defunct> zombie.
		var ours_alive := _amx_pid > 0 and OS.is_process_running(_amx_pid)
		var others_alive := OS.execute("pgrep", ["-x", "antimicrox"]) == 0
		if not ours_alive and not others_alive:
			_amx_pid = -1
			return
		OS.delay_msec(100)
	OS.execute("pkill", ["-9", "-x", "antimicrox"])
	if _amx_pid > 0:
		OS.delay_msec(200)
		OS.is_process_running(_amx_pid)  # reap
	_amx_pid = -1
