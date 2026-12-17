extends Node
## Runs deploy/ups_status.py in loop mode and reads its JSON every few seconds.

signal updated(percent: float, ac: bool, ok: bool, voltage: float)

const STATE_FILE := "/tmp/atomic-arcade/ups.json"

var percent := -1.0
var voltage := -1.0  # -1 = unknown
var ac := true
var ok := false
var _pid := -1


func _ready() -> void:
	var script := ProjectSettings.globalize_path("res://deploy/ups_status.py")
	_pid = OS.create_process("/usr/bin/python3", [script, "--loop", STATE_FILE])
	var t := Timer.new()
	t.wait_time = 5.0
	t.autostart = true
	t.timeout.connect(_read)
	add_child(t)
	get_tree().create_timer(1.5).timeout.connect(_read)


func _exit_tree() -> void:
	if _pid > 0:
		OS.kill(_pid)


func _read() -> void:
	if not FileAccess.file_exists(STATE_FILE):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(STATE_FILE))
	if not d is Dictionary:
		return
	ok = d.get("percent") != null
	percent = float(d["percent"]) if ok else -1.0
	voltage = float(d["voltage"]) if d.get("voltage") != null else -1.0
	# Unknown power state counts as "plugged in", so we never auto-shutdown on a guess.
	ac = bool(d["ac"]) if d.get("ac") != null else true
	updated.emit(percent, ac, ok, voltage)
