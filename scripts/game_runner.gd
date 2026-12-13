extends Node
## Starts a game through deploy/run_game.sh with its AntiMicroX profile and emits
## `finished` once the game has fully exited (for Wine: once its wineserver is idle,
## so GOG launchers that spawn the real exe and exit don't fool us).

signal finished

const POLL_SECONDS := 0.5

var running := false
var _pid := -1
var _poll: Timer
var _run_script := ""


func _ready() -> void:
	_run_script = ProjectSettings.globalize_path("res://deploy/run_game.sh")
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
		OS.create_process("antimicrox", ["--hidden", "--profile", profile])
	elif profile != "":
		push_warning("AntiMicroX profile not found: %s" % profile)

	var args := PackedStringArray([_run_script, game["type"], game["cwd"], game["prefix"], game["exe"]])
	args.append_array(PackedStringArray(game["args"]))
	_pid = OS.create_process("/bin/bash", args)
	if _pid <= 0:
		_stop_antimicrox()
		return "could not start run_game.sh"

	running = true
	_poll.start()
	return ""


func _check() -> void:
	if OS.is_process_running(_pid):
		return
	_poll.stop()
	running = false
	_pid = -1
	_stop_antimicrox()
	finished.emit()


func _stop_antimicrox() -> void:
	OS.execute("pkill", ["-x", "antimicrox"])
	OS.delay_msec(250)  # let the old instance exit before a new one starts
