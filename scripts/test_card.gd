extends Control
## What's on the picture tube: an original 50s-style test card showing the
## current channel (game). Later milestones swap this for cover art + guide.

const INK := Color("e9ddc0")
const DIM := Color("8f826a")
const BG := Color("221d18")
const DISC := Color("15110d")

var channel := 2:
	set(v):
		channel = v
		queue_redraw()

var title := "":
	set(v):
		title = v
		queue_redraw()

var subtitle := "":
	set(v):
		subtitle = v
		queue_redraw()

var footer := "PLEASE STAND BY":
	set(v):
		footer = v
		queue_redraw()

var blink := true:
	set(v):
		blink = v
		queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var s := size
	var c := s * 0.5

	draw_rect(Rect2(Vector2.ZERO, s), BG)
	for x in range(0, int(s.x) + 1, 40):
		draw_line(Vector2(x, 0), Vector2(x, s.y), Color(INK, 0.06), 1.0)
	for y in range(0, int(s.y) + 1, 40):
		draw_line(Vector2(0, y), Vector2(s.x, y), Color(INK, 0.06), 1.0)

	draw_arc(c, 210, 0, TAU, 96, Color(INK, 0.35), 2.0, true)
	draw_arc(c, 160, 0, TAU, 96, Color(INK, 0.55), 2.0, true)
	draw_line(Vector2(c.x, 24), Vector2(c.x, s.y - 24), Color(INK, 0.25), 1.0)
	draw_line(Vector2(24, c.y), Vector2(s.x - 24, c.y), Color(INK, 0.25), 1.0)

	draw_circle(c, 120, DISC)
	draw_arc(c, 120, 0, TAU, 96, INK, 3.0, true)

	draw_string(font, Vector2(0, 46), "ATOMIC AGE BROADCASTING", HORIZONTAL_ALIGNMENT_CENTER, s.x, 20, INK)
	draw_string(font, Vector2(c.x - 120, c.y - 52), "CHANNEL", HORIZONTAL_ALIGNMENT_CENTER, 240, 16, DIM)
	draw_string(font, Vector2(c.x - 120, c.y + 14), "%02d" % channel, HORIZONTAL_ALIGNMENT_CENTER, 240, 64, INK)
	draw_string(font, Vector2(c.x - 120, c.y + 50), title.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 240, 18, INK)
	draw_string(font, Vector2(c.x - 120, c.y + 74), subtitle, HORIZONTAL_ALIGNMENT_CENTER, 240, 13, DIM)

	# Grey-step bars.
	var bw := 44.0
	var x0 := c.x - bw * 4.0
	for i in 8:
		var g := i / 7.0
		draw_rect(Rect2(x0 + i * bw, s.y - 92, bw, 22), Color(g, g * 0.96, g * 0.88))

	if blink:
		draw_string(font, Vector2(0, s.y - 28), footer, HORIZONTAL_ALIGNMENT_CENTER, s.x, 18, INK)
