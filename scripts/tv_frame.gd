extends Control
## Static parts of the 50s TV cabinet: gold bezel, brand plaque, pilot lamp,
## CHANNEL / VOLUME knobs and the speaker grille. The wood itself is a shader
## behind this node; the picture tube content sits on top of it.

const GOLD := Color("c9a227")
const GOLD_LIGHT := Color("f0d77a")
const GOLD_DARK := Color("7a5c12")
const ROSE_DARK := Color("1c0a06")
const BAKELITE := Color("3a1a10")
const CREAM := Color("efe3c4")
const KNOB_RANGE := 2.35  # ±135°

var screen_rect := Rect2(60, 60, 640, 480)

var channel_angle := -KNOB_RANGE:
	set(v):
		channel_angle = v
		queue_redraw()

var volume_angle := 0.6:
	set(v):
		volume_angle = v
		queue_redraw()

var lamp_glow := 1.0:
	set(v):
		lamp_glow = v
		queue_redraw()

## UPS state: percent < 0 means unknown.
var battery_percent := -1.0:
	set(v):
		battery_percent = v
		queue_redraw()

var battery_ac := true:
	set(v):
		battery_ac = v
		queue_redraw()

var battery_dim := false:  # blink phase for the low-battery warning
	set(v):
		battery_dim = v
		queue_redraw()

var battery_warn_level := 15.0

## Temporary text under the VOLUME knob ("VOLUME 65%"); empty shows "VOLUME".
var volume_text := "":
	set(v):
		volume_text = v
		queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font

	# Gold pinstripe around the cabinet edge.
	_round_box(Rect2(Vector2(10, 10), size - Vector2(20, 20)), Color.TRANSPARENT, GOLD, 2, 22)

	# Picture tube bezel: gold ring, highlight, dark recess.
	_round_box(screen_rect.grow(18), GOLD, GOLD_DARK, 3, 58)
	_round_box(screen_rect.grow(13), Color.TRANSPARENT, GOLD_LIGHT, 2, 54)
	_round_box(screen_rect.grow(6), ROSE_DARK, GOLD_DARK, 2, 48)

	var px := 744.0
	var pw := 236.0
	var cx := px + pw * 0.5

	# Brand plaque: name, pilot lamp, battery gauge. (Tap it for the power menu.)
	_round_box(Rect2(px, 48, pw, 104), ROSE_DARK, GOLD, 2, 10)
	draw_string(font, Vector2(px, 84), "ATOMIC AGE", HORIZONTAL_ALIGNMENT_CENTER, pw, 28, GOLD_LIGHT)
	draw_string(font, Vector2(px, 108), "A R C A D E", HORIZONTAL_ALIGNMENT_CENTER, pw, 16, CREAM)
	var lamp := Vector2(cx - 62, 133)
	draw_circle(lamp, 8, GOLD_DARK)
	draw_circle(lamp, 5, Color("4a1a08").lerp(Color("ffa133"), lamp_glow))
	_draw_battery(Vector2(cx - 34, 125), font)

	# Knobs.
	_draw_knob(Vector2(cx, 232), 46, channel_angle, "CHANNEL")
	_draw_knob(Vector2(cx, 382), 36, volume_angle, volume_text if volume_text != "" else "VOLUME")

	# Speaker grille.
	var g := Rect2(px, 466, pw, 90)
	_round_box(g, ROSE_DARK, GOLD, 2, 12)
	for i in 6:
		var y := g.position.y + 16.0 + i * 12.0
		draw_line(Vector2(g.position.x + 18, y), Vector2(g.end.x - 18, y), GOLD_DARK, 5.0, true)
		draw_line(Vector2(g.position.x + 18, y - 1), Vector2(g.end.x - 18, y - 1), GOLD, 1.0, true)
	# Name plate on the grille (tap it for the Program Guide).
	var plate := Rect2(cx - 46, g.position.y + 33, 92, 24)
	_round_box(plate, ROSE_DARK, GOLD, 2, 6)
	draw_string(font, Vector2(plate.position.x, plate.position.y + 17), "GUIDE",
		HORIZONTAL_ALIGNMENT_CENTER, plate.size.x, 13, GOLD_LIGHT)


func _draw_battery(pos: Vector2, font: Font) -> void:
	var known := battery_percent >= 0.0
	var low := known and not battery_ac and battery_percent <= battery_warn_level
	var col := Color("ff6a3d") if low else GOLD
	_round_box(Rect2(pos, Vector2(40, 16)), Color.TRANSPARENT, col, 2, 3)
	draw_rect(Rect2(pos + Vector2(40, 5), Vector2(3, 6)), col)
	if known and not (low and battery_dim):
		var w := 34.0 * clampf(battery_percent / 100.0, 0.0, 1.0)
		draw_rect(Rect2(pos + Vector2(3, 3), Vector2(w, 10)), col)
	if battery_ac and known:
		var bolt := PackedVector2Array([
			Vector2(23, 0), Vector2(15, 9), Vector2(20, 9), Vector2(17, 16),
			Vector2(26, 6), Vector2(21, 6), Vector2(24, 0)])
		for i in bolt.size():
			bolt[i] += pos
		draw_colored_polygon(bolt, CREAM)
	var txt := "%d%%" % roundi(battery_percent) if known else "--%"
	draw_string(font, pos + Vector2(50, 14), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col if low else CREAM)


func _draw_knob(c: Vector2, r: float, angle: float, label: String) -> void:
	# Dial ticks.
	for i in 11:
		var t := lerpf(-KNOB_RANGE, KNOB_RANGE, i / 10.0)
		var d := Vector2(sin(t), -cos(t))
		draw_line(c + d * (r + 6), c + d * (r + 12), GOLD, 2.0, true)
	# Body: gold skirt, Bakelite face with knurling.
	draw_circle(c, r + 2, GOLD_DARK)
	draw_circle(c, r, GOLD)
	draw_circle(c, r * 0.8, BAKELITE)
	for i in 24:
		var a := TAU * i / 24.0 + angle
		var d := Vector2(sin(a), -cos(a))
		draw_line(c + d * r * 0.8, c + d * r * 0.95, GOLD_DARK, 2.0, true)
	# Pointer + cap.
	var p := Vector2(sin(angle), -cos(angle))
	draw_line(c + p * r * 0.3, c + p * r * 0.9, CREAM, 4.0, true)
	draw_circle(c, r * 0.28, GOLD)
	draw_circle(c, r * 0.2, GOLD_LIGHT)
	draw_string(ThemeDB.fallback_font, Vector2(c.x - 90, c.y + r + 32), label,
		HORIZONTAL_ALIGNMENT_CENTER, 180, 14, GOLD_LIGHT)


func _round_box(rect: Rect2, bg: Color, border: Color, bw: int, radius: int) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.draw_center = bg.a > 0.0
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 12
	sb.anti_aliasing = true
	draw_style_box(sb, rect)
