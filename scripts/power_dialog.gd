extends Control
## "SIGN OFF?" card over the picture tube: STAY ON AIR / SIGN OFF.
## Stick left/right + Start, Coin to cancel, or tap a button.

signal confirmed
signal cancelled

const PAPER := Color("efe3c4")
const INK := Color("2a120a")
const RED := Color("8c2a1a")
const GOLD := Color("b8901f")
const BOX := Rect2(130, 120, 380, 230)
const LABELS := ["STAY ON AIR", "SIGN OFF"]

var selected := 0
var _rects: Array[Rect2] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP  # swallow taps meant for the tube behind
	for i in 2:
		var r := Rect2(BOX.position + Vector2(20 + i * 180, 150), Vector2(160, 56))
		_rects.append(r)
		var b := Button.new()
		b.flat = true
		b.focus_mode = Control.FOCUS_NONE
		b.position = r.position
		b.size = r.size
		b.pressed.connect(_choose.bind(i))
		add_child(b)


func open() -> void:
	selected = 0
	visible = true
	queue_redraw()


func move(dir: int) -> void:
	selected = clampi(selected + dir, 0, 1)
	queue_redraw()


func activate() -> void:
	_choose(selected)


func _choose(i: int) -> void:
	if i == 1:
		confirmed.emit()
	else:
		cancelled.emit()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.55))
	draw_rect(BOX, PAPER)
	draw_rect(Rect2(BOX.position, Vector2(BOX.size.x, 52)), RED)
	draw_rect(BOX, GOLD, false, 3.0)
	draw_string(font, BOX.position + Vector2(0, 36), "SIGN OFF?", HORIZONTAL_ALIGNMENT_CENTER, BOX.size.x, 26, PAPER)
	draw_string(font, BOX.position + Vector2(0, 92), "Turn the arcade off safely.",
		HORIZONTAL_ALIGNMENT_CENTER, BOX.size.x, 16, INK)
	draw_string(font, BOX.position + Vector2(0, 118), "Wait for the screen to go dark before unplugging.",
		HORIZONTAL_ALIGNMENT_CENTER, BOX.size.x, 12, Color(INK, 0.7))
	for i in 2:
		var r := _rects[i]
		var sel := i == selected
		draw_rect(r, RED if sel else PAPER.darkened(0.12))
		draw_rect(r, GOLD, false, 2.0)
		draw_string(font, r.position + Vector2(0, 35), LABELS[i], HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 16,
			PAPER if sel else INK)
