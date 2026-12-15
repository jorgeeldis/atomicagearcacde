extends Control
## One channel on the picture tube: a looping, muted preview (Ogg Theora .ogv),
## cover art underneath as the poster frame, and a lower-third caption on top.

const INK := Color("e9ddc0")
const DIM := Color("b8aa8a")
const GOLD := Color("f0d77a")
const ROSE := Color("1c0a06")
const ALERT := Color("ff8a5c")

var art: TextureRect
var video: VideoStreamPlayer
var caption: Control

var blink := true:
	set(v):
		blink = v
		if caption:
			caption.queue_redraw()

var _channel := 2
var _title := ""
var _meta := ""
var _footer := ""
var _footer_alert := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	art = TextureRect.new()
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)

	video = VideoStreamPlayer.new()
	video.set_anchors_preset(Control.PRESET_FULL_RECT)
	video.expand = true
	video.volume_db = -80.0
	video.mouse_filter = Control.MOUSE_FILTER_IGNORE
	video.finished.connect(video.play)  # loop
	add_child(video)

	caption = Control.new()
	caption.set_anchors_preset(Control.PRESET_FULL_RECT)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.draw.connect(_draw_caption)
	add_child(caption)


## Shows the game; returns false when it has neither art nor preview
## (the caller then falls back to the test card).
func show_game(g: Dictionary, channel: int, meta: String) -> bool:
	_channel = channel
	_title = str(g.get("title", "UNTITLED")).to_upper()
	_meta = meta
	if g.get("ok", false):
		set_footer("PRESS START  ·  STICK DOWN: GUIDE")
	else:
		set_footer("OFF THE AIR: %s" % str(g.get("problem", "")).to_upper(), true)

	video.stop()
	video.stream = null
	art.texture = _load_texture(str(g.get("art", "")))

	var preview := str(g.get("preview", ""))
	if preview != "" and FileAccess.file_exists(preview):
		var vs := VideoStreamTheora.new()
		vs.file = preview
		video.stream = vs
		video.play()
	video.visible = video.stream != null
	return art.texture != null or video.stream != null


func stop_preview() -> void:
	video.stop()


func set_footer(text: String, alert := false) -> void:
	_footer = text
	_footer_alert = alert
	caption.queue_redraw()


func _load_texture(path: String) -> Texture2D:
	if path == "" or not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	if img == null:
		push_warning("Could not load art: %s" % path)
		return null
	return ImageTexture.create_from_image(img)


func _draw_caption() -> void:
	var c := caption
	var s := c.size
	var font := ThemeDB.fallback_font

	var badge := Rect2(26, 24, 100, 40)
	c.draw_rect(badge, Color(ROSE, 0.85))
	c.draw_rect(badge, GOLD, false, 2.0)
	c.draw_string(font, Vector2(badge.position.x, badge.position.y + 29), "CH %02d" % _channel,
		HORIZONTAL_ALIGNMENT_CENTER, badge.size.x, 22, GOLD)

	var top := s.y - 112.0
	c.draw_rect(Rect2(0, top, s.x, 112), Color(ROSE, 0.8))
	c.draw_line(Vector2(0, top), Vector2(s.x, top), GOLD, 2.0)
	c.draw_string(font, Vector2(40, top + 44), _title, HORIZONTAL_ALIGNMENT_LEFT, s.x - 80, 30, INK)
	c.draw_string(font, Vector2(40, top + 70), _meta, HORIZONTAL_ALIGNMENT_LEFT, s.x - 80, 15, DIM)
	if blink or _footer_alert:
		c.draw_string(font, Vector2(40, top + 96), _footer, HORIZONTAL_ALIGNMENT_LEFT, s.x - 80, 16,
			ALERT if _footer_alert else GOLD)
