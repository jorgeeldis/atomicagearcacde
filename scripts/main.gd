extends Control
## Atomic Age Arcade launcher — skeleton.
## Builds the TV cabinet, plays the CRT warm-up, and flips "channels" through
## the game library. Launching games is stubbed (_tune_in) for the next milestone.
##
## Controls (raw joypad, so it ignores the letter keys AntiMicroX sends):
##   stick / d-pad left-right  change channel
##   A / Start / Enter         tune in (stub)
##   F3                        toggle input debug line
##   Ctrl+Q                    quit (kiosk escape hatch)

const SCREEN_RECT := Rect2(60, 60, 640, 480)
const BUILTIN_LIBRARY := "res://data/games.json"
const USER_LIBRARY := "/arcade/games.json"  # relative to $HOME
const FIRST_CHANNEL := 2  # VHF dials started at 2

const WoodShader := preload("res://shaders/wood.gdshader")
const CrtShader := preload("res://shaders/crt.gdshader")
const TvFrame := preload("res://scripts/tv_frame.gd")
const TestCard := preload("res://scripts/test_card.gd")

var games: Array = []
var channel_index := 0
var busy := false

var frame: Control
var card: Control
var crt_mat: ShaderMaterial
var debug_label: Label
var hiss_playback: AudioStreamGeneratorPlayback
var hiss_level := 0.0


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_setup_input()
	_build_scene()
	_load_games()
	_apply_channel()
	_boot_sequence()


func _process(_delta: float) -> void:
	# Procedural static hiss while the picture is snowy.
	if hiss_playback == null:
		return
	for i in hiss_playback.get_frames_available():
		var v := (randf() * 2.0 - 1.0) * hiss_level * 0.2
		hiss_playback.push_frame(Vector2(v, v))


func _unhandled_input(event: InputEvent) -> void:
	if debug_label.visible and _is_meaningful(event):
		debug_label.text = "%s  (device %d)" % [event.as_text(), event.device]

	if event is InputEventKey and event.pressed and event.ctrl_pressed and event.keycode == KEY_Q:
		get_tree().quit()
		return
	if event.is_action_pressed("toggle_debug"):
		debug_label.visible = not debug_label.visible
		return
	if busy:
		return
	if event.is_action_pressed("channel_next"):
		_change_channel(1)
	elif event.is_action_pressed("channel_prev"):
		_change_channel(-1)
	elif event.is_action_pressed("tune_in"):
		_tune_in()


# --- scene -------------------------------------------------------------------

func _build_scene() -> void:
	var wood := ColorRect.new()
	wood.set_anchors_preset(Control.PRESET_FULL_RECT)
	wood.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wood_mat := ShaderMaterial.new()
	wood_mat.shader = WoodShader
	wood.material = wood_mat
	add_child(wood)

	frame = TvFrame.new()
	frame.screen_rect = SCREEN_RECT
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)

	# Rounded picture-tube mask: children are clipped to this panel's shape.
	var tube := Panel.new()
	var mask := StyleBoxFlat.new()
	mask.bg_color = Color.WHITE
	mask.set_corner_radius_all(44)
	mask.corner_detail = 12
	mask.anti_aliasing = true
	tube.add_theme_stylebox_override("panel", mask)
	tube.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	tube.position = SCREEN_RECT.position
	tube.size = SCREEN_RECT.size
	tube.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tube)

	card = TestCard.new()
	card.size = SCREEN_RECT.size
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tube.add_child(card)

	var crt := ColorRect.new()
	crt.size = SCREEN_RECT.size
	crt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crt_mat = ShaderMaterial.new()
	crt_mat.shader = CrtShader
	crt_mat.set_shader_parameter("resolution", SCREEN_RECT.size)
	crt.material = crt_mat
	tube.add_child(crt)

	debug_label = Label.new()
	debug_label.position = Vector2(20, 572)
	debug_label.add_theme_font_size_override("font_size", 12)
	debug_label.add_theme_color_override("font_color", Color("f0d77a"))
	debug_label.text = "input debug: press something"
	debug_label.visible = false
	add_child(debug_label)

	var blink := Timer.new()
	blink.wait_time = 0.6
	blink.autostart = true
	blink.timeout.connect(func() -> void: card.blink = not card.blink)
	add_child(blink)

	var hiss := AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.1
	hiss.stream = gen
	add_child(hiss)
	hiss.play()
	hiss_playback = hiss.get_stream_playback()


# --- library -----------------------------------------------------------------

func _load_games() -> void:
	var path := BUILTIN_LIBRARY
	var user_path := OS.get_environment("HOME") + USER_LIBRARY
	if FileAccess.file_exists(user_path):
		path = user_path

	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_warning("No game library at %s" % path)
		return
	var data = JSON.parse_string(f.get_as_text())
	if data is Dictionary and data.get("games") is Array:
		games = data["games"]
	elif data is Array:
		games = data
	else:
		push_warning("Could not parse %s" % path)


# --- channels ----------------------------------------------------------------

func _apply_channel() -> void:
	if games.is_empty():
		card.channel = FIRST_CHANNEL
		card.title = "NO SIGNAL"
		card.subtitle = "add games to ~/arcade/games.json"
		return
	var g: Dictionary = games[channel_index]
	card.channel = FIRST_CHANNEL + channel_index
	card.title = str(g.get("title", "UNTITLED"))
	card.subtitle = "%s  ·  %s" % [_fmt(g.get("year", "----")), _fmt(g.get("players", "1P"))]
	var t := float(channel_index) / maxf(1.0, games.size() - 1.0)
	frame.channel_angle = lerpf(-TvFrame.KNOB_RANGE, TvFrame.KNOB_RANGE, t)


func _fmt(v: Variant) -> String:
	# JSON numbers arrive as floats; show 1993, not 1993.0.
	if v is float and is_equal_approx(v, floorf(v)):
		return str(int(v))
	return str(v)


func _change_channel(dir: int) -> void:
	if games.size() < 2:
		return
	busy = true
	channel_index = wrapi(channel_index + dir, 0, games.size())
	var tw := create_tween()
	tw.tween_method(_set_static, 0.0, 1.0, 0.08)
	tw.tween_callback(_apply_channel)
	tw.tween_interval(0.12)
	tw.tween_method(_set_static, 1.0, 0.0, 0.3)
	tw.tween_callback(func() -> void: busy = false)


func _tune_in() -> void:
	if games.is_empty():
		return
	card.footer = "TUNING IN…"
	# TODO next milestone: load the game's AntiMicroX profile, start it with
	# OS.create_process(), hide the launcher, wait for the PID to exit.
	get_tree().create_timer(1.5).timeout.connect(func() -> void: card.footer = "PLEASE STAND BY")


func _boot_sequence() -> void:
	busy = true
	frame.lamp_glow = 0.0
	crt_mat.set_shader_parameter("warmup", 0.0)
	_set_static(0.5)
	var tw := create_tween()
	tw.tween_property(frame, "lamp_glow", 1.0, 0.6)
	tw.tween_method(_set_warmup, 0.0, 1.0, 1.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(_set_static, 0.5, 0.0, 1.8)
	tw.tween_callback(func() -> void: busy = false)


func _set_static(v: float) -> void:
	crt_mat.set_shader_parameter("static_amount", v)
	hiss_level = v


func _set_warmup(v: float) -> void:
	crt_mat.set_shader_parameter("warmup", v)


# --- input -------------------------------------------------------------------

func _setup_input() -> void:
	_add_action("channel_next", [_key(KEY_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0), _button(JOY_BUTTON_DPAD_RIGHT)])
	_add_action("channel_prev", [_key(KEY_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0), _button(JOY_BUTTON_DPAD_LEFT)])
	_add_action("tune_in", [_key(KEY_ENTER), _button(JOY_BUTTON_A), _button(JOY_BUTTON_START)])
	_add_action("toggle_debug", [_key(KEY_F3)])


func _add_action(action: StringName, events: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.5)
	for e in events:
		InputMap.action_add_event(action, e)


func _key(code: Key) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	return e


func _axis(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var e := InputEventJoypadMotion.new()
	e.device = -1
	e.axis = axis
	e.axis_value = value
	return e


func _button(index: JoyButton) -> InputEventJoypadButton:
	var e := InputEventJoypadButton.new()
	e.device = -1
	e.button_index = index
	return e


func _is_meaningful(event: InputEvent) -> bool:
	if event is InputEventJoypadMotion:
		return absf((event as InputEventJoypadMotion).axis_value) > 0.5
	return event is InputEventJoypadButton or event is InputEventKey
