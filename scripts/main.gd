extends Control
## Atomic Age Arcade launcher.
## TV cabinet + CRT, channel flipping through ~/arcade/games.json with a preview
## video or cover art per channel, and launching games via deploy/run_game.sh.
## When a game exits, the TV switches back on at the same channel.
##
## Controls (raw joypad, so the letter keys AntiMicroX sends never double-trigger):
##   stick / d-pad left-right  change channel
##   stick / d-pad up-down     Program Guide pages
##   A / Start / Enter         tune in (launch the game)
##   Coin / Esc                power menu (sign off = safe shutdown)
##   F3                        toggle input debug line
##   Ctrl+Q                    quit (kiosk escape hatch)
## Touch: CHANNEL knob halves = prev/next, VOLUME knob halves = -/+,
##        grille = guide pages, nameplate = power menu, picture = play.
## Dev: `godot --path . -- --autotest` runs a scripted tour;
##      ATOMIC_DRY_RUN=1 makes "sign off" quit instead of powering off;
##      ATOMIC_FAKE_UPS="57,0" fakes 57 % on battery.

enum State { BOOT, MENU, LAUNCHING, IN_GAME, SHUTDOWN }

const SCREEN_RECT := Rect2(60, 60, 640, 480)
const BUILTIN_LIBRARY := "res://data/games.json"
const FIRST_CHANNEL := 2  # VHF dials started at 2

const WoodShader := preload("res://shaders/wood.gdshader")
const CrtShader := preload("res://shaders/crt.gdshader")
const TvFrame := preload("res://scripts/tv_frame.gd")
const TestCard := preload("res://scripts/test_card.gd")
const ChannelView := preload("res://scripts/channel_view.gd")
const GuideView := preload("res://scripts/guide_view.gd")
const Library := preload("res://scripts/library.gd")
const GameRunner := preload("res://scripts/game_runner.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Ups := preload("res://scripts/ups.gd")
const PowerDialog := preload("res://scripts/power_dialog.gd")

# Override any of these in ~/arcade/settings.json.
const DEFAULT_SETTINGS := {
	"mixer_card": "wm8960soundcard",
	"mixer_control": "Speaker",
	"volume_step": 5,
	"low_battery_warn": 15,
	"low_battery_shutdown": 5,  # % (only used if the voltage can't be read)
	"low_battery_voltage": 3.35,  # V on battery -> sign off
}

var games: Array = []
var channel_index := 0
var state := State.BOOT
var busy := false

var frame: Control
var card: Control
var view: Control
var crt_mat: ShaderMaterial
var debug_label: Label
var hiss: AudioStreamPlayer
var hiss_playback: AudioStreamGeneratorPlayback
var hiss_level := 0.0
var runner: Node
var guide: Control
var page := 0  # 0 = channel picture, 1 = How to Play, 2 = Controls

# Godot joypad button index -> panel slot, for lighting up the Controls page.
# Override in ~/arcade/panel.json (press F3 to see which index each button sends).
const DEFAULT_PANEL := {
	"K1": 0, "K2": 1, "K3": 2, "K4": 3,
	"L1": 4, "R1": 5, "L2": 6, "R2": 7,
	"SE": 8, "ST": 9,
}
var _panel: Dictionary = {}  # index -> slot
var _pressed: Dictionary = {}
var _stick := Vector2.ZERO

var settings: Dictionary = {}
var sfx: Node
var ups: Node
var power_dialog: Control
var volume := -1
var _volume_label_timer: Timer
var _low_count := 0

var _autotest := false
var _autotest_step := 0


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_autotest = OS.get_cmdline_user_args().has("--autotest")
	settings = _load_settings()
	_load_panel()
	_setup_input()
	_build_scene()
	games = Library.load_games(BUILTIN_LIBRARY)
	for g in games:
		if not g["ok"]:
			push_warning("%s: %s" % [g.get("title", "?"), g["problem"]])
	_apply_channel()
	_read_volume()
	sfx.play("power_on")
	_power_on(1.8, true)


func _process(_delta: float) -> void:
	if hiss_playback == null or hiss.stream_paused:
		return
	for i in hiss_playback.get_frames_available():
		var v := (randf() * 2.0 - 1.0) * hiss_level * 0.2
		hiss_playback.push_frame(Vector2(v, v))


func _unhandled_input(event: InputEvent) -> void:
	_track_panel(event)
	if debug_label.visible and _is_meaningful(event):
		debug_label.text = "%s  (device %d)" % [event.as_text(), event.device]
	if event is InputEventKey and event.pressed and event.ctrl_pressed and event.keycode == KEY_Q:
		get_tree().quit()
		return
	if event.is_action_pressed("toggle_debug"):
		debug_label.visible = not debug_label.visible
		return
	if state == State.SHUTDOWN:
		return
	if power_dialog.visible:
		if event.is_action_pressed("channel_next"):
			power_dialog.move(1)
			sfx.play("click")
		elif event.is_action_pressed("channel_prev"):
			power_dialog.move(-1)
			sfx.play("click")
		elif event.is_action_pressed("tune_in"):
			power_dialog.activate()
		elif event.is_action_pressed("power_menu"):
			_close_power_dialog()
		return
	if state != State.MENU or busy:
		return
	if event.is_action_pressed("power_menu"):
		_open_power_dialog()
	elif event.is_action_pressed("channel_next"):
		_change_channel(1)
	elif event.is_action_pressed("channel_prev"):
		_change_channel(-1)
	elif event.is_action_pressed("guide_down"):
		_set_page((page + 1) % 3)
	elif event.is_action_pressed("guide_up"):
		_set_page((page + 2) % 3)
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

	view = ChannelView.new()
	view.size = SCREEN_RECT.size
	tube.add_child(view)

	guide = GuideView.new()
	guide.size = SCREEN_RECT.size
	guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	guide.visible = false
	tube.add_child(guide)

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
	blink.timeout.connect(_on_blink)
	add_child(blink)

	hiss = AudioStreamPlayer.new()
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = 22050.0
	gen.buffer_length = 0.1
	hiss.stream = gen
	add_child(hiss)
	hiss.play()
	hiss_playback = hiss.get_stream_playback()

	runner = GameRunner.new()
	runner.finished.connect(_on_game_finished)
	add_child(runner)

	sfx = Sfx.new()
	add_child(sfx)

	frame.battery_warn_level = float(settings["low_battery_warn"])
	ups = Ups.new()
	ups.updated.connect(_on_ups)
	add_child(ups)

	_volume_label_timer = Timer.new()
	_volume_label_timer.one_shot = true
	_volume_label_timer.wait_time = 1.5
	_volume_label_timer.timeout.connect(func() -> void: frame.volume_text = "")
	add_child(_volume_label_timer)

	# Touch areas (invisible buttons over the drawn cabinet parts).
	_add_touch(Rect2(812, 182, 50, 100), _touch_channel.bind(-1))
	_add_touch(Rect2(862, 182, 50, 100), _touch_channel.bind(1))
	_add_touch(Rect2(822, 342, 40, 80), _change_volume.bind(-1))
	_add_touch(Rect2(862, 342, 40, 80), _change_volume.bind(1))
	_add_touch(Rect2(744, 466, 236, 90), _touch_guide)
	_add_touch(Rect2(744, 48, 236, 104), _open_power_dialog)
	_add_touch(SCREEN_RECT, _touch_screen)

	power_dialog = PowerDialog.new()
	power_dialog.position = SCREEN_RECT.position
	power_dialog.size = SCREEN_RECT.size
	power_dialog.visible = false
	power_dialog.confirmed.connect(_sign_off.bind(false))
	power_dialog.cancelled.connect(_close_power_dialog)
	add_child(power_dialog)


func _on_blink() -> void:
	card.blink = not card.blink
	view.blink = card.blink
	frame.battery_dim = not frame.battery_dim


# --- channels ----------------------------------------------------------------

func _apply_channel() -> void:
	page = 0
	guide.visible = false
	if games.is_empty():
		view.visible = false
		card.visible = true
		card.channel = FIRST_CHANNEL
		card.title = "NO SIGNAL"
		card.subtitle = "add games to ~/arcade/games.json"
		card.footer = "PLEASE STAND BY"
		return

	var g: Dictionary = games[channel_index]
	var ch := FIRST_CHANNEL + channel_index
	var meta := _meta(g)
	var has_media: bool = view.show_game(g, ch, meta)
	view.visible = has_media
	card.visible = not has_media
	card.channel = ch
	card.title = str(g.get("title", "UNTITLED"))
	card.subtitle = meta
	card.footer = "PRESS START" if g["ok"] else "OFF THE AIR: %s" % str(g["problem"]).to_upper()

	var t := float(channel_index) / maxf(1.0, games.size() - 1.0)
	frame.channel_angle = lerpf(-TvFrame.KNOB_RANGE, TvFrame.KNOB_RANGE, t)


func _change_channel(dir: int) -> void:
	if games.size() < 2:
		return
	busy = true
	sfx.play("click")
	channel_index = wrapi(channel_index + dir, 0, games.size())
	var tw := create_tween()
	tw.tween_method(_set_static, 0.0, 1.0, 0.08)
	tw.tween_callback(_apply_channel)
	tw.tween_interval(0.12)
	tw.tween_method(_set_static, 1.0, 0.0, 0.3)
	tw.tween_callback(_on_anim_done)


func _set_page(p: int) -> void:
	if games.is_empty():
		return
	page = p
	busy = true
	sfx.play("page")
	var tw := create_tween()
	tw.tween_method(_set_static, 0.0, 0.6, 0.06)
	tw.tween_callback(_show_page)
	tw.tween_method(_set_static, 0.6, 0.0, 0.2)
	tw.tween_callback(_on_anim_done)


func _show_page() -> void:
	guide.visible = page != 0
	if page != 0:
		guide.show_page(page, games[channel_index], FIRST_CHANNEL + channel_index)
		guide.set_input(_pressed, _stick)


func _meta(g: Dictionary) -> String:
	return "%s  ·  %s" % [_fmt(g.get("year", "----")), _fmt(g.get("players", "1P"))]


func _fmt(v: Variant) -> String:
	# JSON numbers arrive as floats; show 1993, not 1993.0.
	if v is float and is_equal_approx(v, floorf(v)):
		return str(int(v))
	return str(v)


# --- launching ---------------------------------------------------------------

func _tune_in() -> void:
	if games.is_empty():
		return
	var g: Dictionary = games[channel_index]
	if not g["ok"]:
		_flash_static()
		return
	state = State.LAUNCHING
	busy = true
	sfx.play("tune")
	view.set_footer("TUNING IN…")
	card.footer = "TUNING IN…"
	# Chime, then the picture collapses to a line, like switching the set off.
	var tw := create_tween()
	tw.tween_interval(0.6)
	tw.tween_method(_set_static, 0.0, 0.8, 0.25)
	tw.tween_method(_set_warmup, 1.0, 0.0, 0.35).set_ease(Tween.EASE_IN)
	tw.tween_callback(_start_game.bind(g))


func _start_game(g: Dictionary) -> void:
	view.stop_preview()
	hiss.stream_paused = true
	var err: String = runner.launch(g)
	if err != "":
		push_warning(err)
		hiss.stream_paused = false
		_apply_channel()
		_power_on(0.8)
		return
	state = State.IN_GAME
	busy = false
	Engine.max_fps = 10  # stay cheap while the game owns the screen


func _on_game_finished() -> void:
	if state == State.SHUTDOWN:
		return  # we closed the game ourselves to sign off
	Engine.max_fps = 0
	DisplayServer.window_move_to_foreground()
	hiss.stream_paused = false
	_apply_channel()
	sfx.play("power_on")
	_power_on(1.0)


# --- CRT effects -------------------------------------------------------------

func _power_on(duration: float, first_boot := false) -> void:
	state = State.BOOT
	busy = true
	_set_warmup(0.0)
	_set_static(0.5)
	var tw := create_tween()
	if first_boot:
		frame.lamp_glow = 0.0
		tw.tween_property(frame, "lamp_glow", 1.0, 0.6)
	tw.tween_method(_set_warmup, 0.0, 1.0, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(_set_static, 0.5, 0.0, duration)
	tw.tween_callback(_on_powered)


func _on_powered() -> void:
	state = State.MENU
	busy = false
	if _autotest:
		_run_autotest()


func _flash_static() -> void:
	busy = true
	sfx.play("deny")
	var tw := create_tween()
	tw.tween_method(_set_static, 0.0, 0.7, 0.06)
	tw.tween_method(_set_static, 0.7, 0.0, 0.25)
	tw.tween_callback(_on_anim_done)


func _on_anim_done() -> void:
	busy = false


func _set_static(v: float) -> void:
	crt_mat.set_shader_parameter("static_amount", v)
	hiss_level = v


func _set_warmup(v: float) -> void:
	crt_mat.set_shader_parameter("warmup", v)


# --- touch -------------------------------------------------------------------

func _add_touch(rect: Rect2, callback: Callable) -> void:
	var b := Button.new()
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.position = rect.position
	b.size = rect.size
	b.pressed.connect(callback)
	add_child(b)


func _menu_ready() -> bool:
	return state == State.MENU and not busy and not power_dialog.visible


func _touch_channel(dir: int) -> void:
	if _menu_ready():
		_change_channel(dir)


func _touch_guide() -> void:
	if _menu_ready():
		_set_page((page + 1) % 3)


func _touch_screen() -> void:
	if _menu_ready():
		_tune_in()


# --- volume (system mixer via amixer) ----------------------------------------

func _read_volume() -> void:
	var out := []
	var code := OS.execute("amixer", ["-c", str(settings["mixer_card"]), "sget", str(settings["mixer_control"])], out)
	if code != 0 or out.is_empty():
		return
	var m := RegEx.create_from_string("\\[(\\d+)%\\]").search(str(out[0]))
	if m:
		volume = int(m.get_string(1))
		frame.volume_angle = lerpf(-TvFrame.KNOB_RANGE, TvFrame.KNOB_RANGE, volume / 100.0)


func _change_volume(dir: int) -> void:
	if state == State.SHUTDOWN:
		return
	var step := "%d%%%s" % [int(settings["volume_step"]), "+" if dir > 0 else "-"]
	OS.execute("amixer", ["-q", "-c", str(settings["mixer_card"]), "sset", str(settings["mixer_control"]), step])
	_read_volume()
	frame.volume_text = "VOLUME %d%%" % volume if volume >= 0 else "NO MIXER"
	_volume_label_timer.start()
	sfx.play("click")


# --- battery -----------------------------------------------------------------

func _on_ups(percent: float, ac: bool, ok: bool, voltage: float) -> void:
	frame.battery_percent = percent if ok else -1.0
	frame.battery_ac = ac
	if ac or state == State.SHUTDOWN:
		_low_count = 0
		return
	# On battery: decide by voltage (immune to an uncalibrated gauge); use the
	# percentage only if the voltage can't be read.
	var empty := false
	if voltage > 0.0:
		empty = voltage <= float(settings["low_battery_voltage"])
	elif ok:
		empty = percent <= float(settings["low_battery_shutdown"])
	if empty:
		_low_count += 1
		if _low_count >= 2:  # two readings in a row, so one glitch can't shut us down
			_sign_off(true)
	else:
		_low_count = 0


# --- power menu / sign off ---------------------------------------------------

func _open_power_dialog() -> void:
	if not _menu_ready():
		return
	sfx.play("click")
	power_dialog.open()


func _close_power_dialog() -> void:
	power_dialog.visible = false
	sfx.play("click")


func _sign_off(low_battery: bool) -> void:
	if state == State.SHUTDOWN:
		return
	state = State.SHUTDOWN
	busy = true
	power_dialog.visible = false
	Engine.max_fps = 0
	if runner.running:
		runner.quit_game()
		DisplayServer.window_move_to_foreground()
	view.stop_preview()
	hiss.stream_paused = false
	page = 0
	guide.visible = false
	view.visible = false
	card.visible = true
	card.title = "LOW BATTERY" if low_battery else "GOOD NIGHT"
	card.subtitle = "THIS STATION IS NOW SIGNING OFF"
	card.footer = "PLEASE STAND BY"
	_set_warmup(1.0)
	sfx.play("power_off")
	var tw := create_tween()
	tw.tween_interval(1.4)
	tw.tween_method(_set_static, 0.0, 0.4, 0.15)
	tw.tween_method(_set_warmup, 1.0, 0.0, 0.6).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(frame, "lamp_glow", 0.0, 0.8)
	tw.tween_interval(0.4)
	tw.tween_callback(_power_off)


func _power_off() -> void:
	if OS.has_environment("ATOMIC_DRY_RUN"):
		get_tree().quit()
		return
	OS.create_process("systemctl", ["poweroff"])


func _load_settings() -> Dictionary:
	var s: Dictionary = DEFAULT_SETTINGS.duplicate()
	var path := Library.library_dir() + "/settings.json"
	if FileAccess.file_exists(path):
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		if data is Dictionary:
			s.merge(data, true)
	return s


# --- input -------------------------------------------------------------------

func _setup_input() -> void:
	_add_action("channel_next", [_key(KEY_RIGHT), _axis(JOY_AXIS_LEFT_X, 1.0), _button(JOY_BUTTON_DPAD_RIGHT)])
	_add_action("channel_prev", [_key(KEY_LEFT), _axis(JOY_AXIS_LEFT_X, -1.0), _button(JOY_BUTTON_DPAD_LEFT)])
	_add_action("guide_down", [_key(KEY_DOWN), _axis(JOY_AXIS_LEFT_Y, 1.0), _button(JOY_BUTTON_DPAD_DOWN)])
	_add_action("guide_up", [_key(KEY_UP), _axis(JOY_AXIS_LEFT_Y, -1.0), _button(JOY_BUTTON_DPAD_UP)])
	_add_action("tune_in", [_key(KEY_ENTER), _button(JOY_BUTTON_A), _button(JOY_BUTTON_START)])
	_add_action("toggle_debug", [_key(KEY_F3)])
	# Coin opens the power menu: whichever joypad index panel.json says is "SE".
	var power_events: Array = [_key(KEY_ESCAPE)]
	for index in _panel:
		if _panel[index] == "SE":
			power_events.append(_button(index))
	_add_action("power_menu", power_events)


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


func _load_panel() -> void:
	var map: Dictionary = DEFAULT_PANEL
	var path := Library.library_dir() + "/panel.json"
	if FileAccess.file_exists(path):
		var data = JSON.parse_string(FileAccess.get_file_as_string(path))
		if data is Dictionary:
			map = data
	for slot in map:
		_panel[int(map[slot])] = str(slot)


func _track_panel(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		var slot: String = _panel.get(event.button_index, "")
		if slot == "":
			return
		if event.pressed:
			_pressed[slot] = true
		else:
			_pressed.erase(slot)
	elif event is InputEventJoypadMotion:
		var v: float = event.axis_value
		var snapped := 0.0 if absf(v) < 0.5 else signf(v)
		if event.axis == JOY_AXIS_LEFT_X:
			_stick.x = snapped
		elif event.axis == JOY_AXIS_LEFT_Y:
			_stick.y = snapped
		else:
			return
	else:
		return
	guide.set_input(_pressed, _stick)


func _is_meaningful(event: InputEvent) -> bool:
	if event is InputEventJoypadMotion:
		return absf((event as InputEventJoypadMotion).axis_value) > 0.5
	return event is InputEventJoypadButton or event is InputEventKey


# --- dev ---------------------------------------------------------------------

func _run_autotest() -> void:
	_autotest_step += 1
	var at := func(t: float, f: Callable) -> void: get_tree().create_timer(t).timeout.connect(f)
	if _autotest_step == 1:
		at.call(0.5, _change_volume.bind(1))
		at.call(1.0, _set_page.bind(1))
		at.call(2.0, _set_page.bind(2))
		at.call(3.0, _set_page.bind(0))
		at.call(3.5, _open_power_dialog)
		at.call(4.0, power_dialog.move.bind(1))
		at.call(4.5, _close_power_dialog)
		at.call(5.0, _tune_in)
	elif _autotest_step == 2:
		at.call(0.5, _change_channel.bind(1))
		at.call(1.5, _open_power_dialog)
		at.call(2.0, power_dialog.move.bind(1))
		at.call(2.5, power_dialog.activate)
