extends Control
## "Program Guide" pages for a channel, drawn like a 1950s TV-listings magazine:
##   page 1  How to Play
##   page 2  Controls: the real 4x2 panel + stick, labelled per game, lighting up live.

const HOW_TO_PLAY := 1
const CONTROLS := 2

const PAPER := Color("efe3c4")
const PAPER_DARK := Color("d9c9a3")
const INK := Color("2a120a")
const RED := Color("8c2a1a")
const GOLD := Color("b8901f")
const BTN := Color("7a2e1c")
const BTN_LIT := Color("f0b232")

const TOP_ROW := ["K1", "K2", "K3", "K4"]
const BOTTOM_ROW := ["L1", "R1", "L2", "R2"]

var page := HOW_TO_PLAY
var game: Dictionary = {}
var channel := 2
var pressed: Dictionary = {}  # slot name -> true while held
var stick := Vector2.ZERO


func show_page(p: int, g: Dictionary, ch: int) -> void:
	page = p
	game = g
	channel = ch
	queue_redraw()


func set_input(p: Dictionary, s: Vector2) -> void:
	pressed = p
	stick = s
	if visible and page == CONTROLS:
		queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var s := size

	draw_rect(Rect2(Vector2.ZERO, s), PAPER)
	for y in range(0, int(s.y), 6):
		draw_line(Vector2(0, y), Vector2(s.x, y), Color(PAPER_DARK, 0.3), 1.0)

	# Masthead.
	draw_rect(Rect2(0, 0, s.x, 70), RED)
	draw_string(font, Vector2(0, 47), "PROGRAM GUIDE", HORIZONTAL_ALIGNMENT_CENTER, s.x, 30, PAPER)
	draw_line(Vector2(0, 71), Vector2(s.x, 71), GOLD, 3.0)

	var title := "CH %02d  ·  %s" % [channel, str(game.get("title", "")).to_upper()]
	draw_string(font, Vector2(48, 108), title, HORIZONTAL_ALIGNMENT_LEFT, s.x - 96, 22, INK)
	var tab := "HOW TO PLAY" if page == HOW_TO_PLAY else "CONTROLS"
	draw_string(font, Vector2(48, 134), tab, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, RED)
	draw_line(Vector2(48, 144), Vector2(s.x - 48, 144), INK, 1.0)

	if page == HOW_TO_PLAY:
		_draw_how_to(font, s)
	else:
		_draw_controls(font, s)

	draw_string(font, Vector2(0, s.y - 22), "STICK UP / DOWN: PAGES      START: PLAY",
		HORIZONTAL_ALIGNMENT_CENTER, s.x, 13, Color(INK, 0.7))


func _draw_how_to(font: Font, s: Vector2) -> void:
	var text := str(game.get("how_to_play", "No notes for this program yet."))
	draw_multiline_string(font, Vector2(48, 182), text, HORIZONTAL_ALIGNMENT_LEFT, s.x - 96, 20, 10, INK)
	draw_string(font, Vector2(48, s.y - 60), "HOLD START + COIN TO RETURN TO THE TV",
		HORIZONTAL_ALIGNMENT_LEFT, s.x - 96, 14, RED)


func _draw_controls(font: Font, s: Vector2) -> void:
	var controls: Dictionary = game.get("controls", {})

	# Joystick.
	var sc := Vector2(130, 250)
	draw_circle(sc, 50, PAPER_DARK)
	draw_arc(sc, 50, 0, TAU, 48, INK, 2.0, true)
	var lit := stick.length() > 0.5
	var ball := (sc + stick.normalized() * 22.0) if lit else sc
	draw_line(sc, ball, INK, 6.0, true)
	draw_circle(ball, 20, BTN_LIT if lit else BTN)
	draw_multiline_string(font, Vector2(sc.x - 70, sc.y + 74), str(controls.get("stick", "Move")).to_upper(),
		HORIZONTAL_ALIGNMENT_CENTER, 140, 12, 2, INK)

	# 4x2 button panel.
	for row in 2:
		var slots: Array = TOP_ROW if row == 0 else BOTTOM_ROW
		for i in 4:
			var slot: String = slots[i]
			var c := Vector2(272 + i * 94, 196 + row * 110)
			var label := str(controls.get(slot, ""))
			var col := BTN_LIT if pressed.get(slot, false) else (BTN if label != "" else Color(BTN, 0.25))
			draw_circle(c, 28, GOLD)
			draw_circle(c, 24, col)
			draw_multiline_string(font, Vector2(c.x - 50, c.y + 44), label.to_upper(),
				HORIZONTAL_ALIGNMENT_CENTER, 100, 12, 2, INK)

	# Front buttons.
	var y := s.y - 72.0
	_pill(font, Vector2(48, y), "START", str(controls.get("ST", "Start")), pressed.get("ST", false))
	_pill(font, Vector2(330, y), "COIN", str(controls.get("SE", "Hold with Start: quit")), pressed.get("SE", false))


func _pill(font: Font, pos: Vector2, tag: String, text: String, lit: bool) -> void:
	draw_rect(Rect2(pos, Vector2(60, 24)), BTN_LIT if lit else BTN)
	draw_string(font, pos + Vector2(0, 17), tag, HORIZONTAL_ALIGNMENT_CENTER, 60, 12, PAPER)
	draw_string(font, pos + Vector2(68, 17), text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, 200, 12, INK)
