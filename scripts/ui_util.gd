class_name UiUtil
extends RefCounted
## Super Smash Bots design system.
##   Type:   Barlow Condensed ExtraBold Italic (display, MSDF), Barlow Bold / SemiBold / Medium (UI and body)
##   Color:  ink backgrounds, layered surfaces, one hot accent (P1 red), gold for highlights
##   Shape:  rounded panels (r 14-20) with soft drop shadows, a top highlight edge and a hairline stroke
##   Motion: ease-out-cubic for entrances, ease-out-back for pops, exponential smoothing for focus

# ---------------------------------------------------------------- color tokens
const INK := Color("06080f")
const BG := Color("0a0f1d")
const SURFACE := Color("111827")
const SURFACE_HI := Color("1b243b")
const STROKE := Color(1, 1, 1, 0.08)
const STROKE_HI := Color(1, 1, 1, 0.24)
const TEXT := Color("f4f6fb")
const MUTED := Color("9aa4b8")
const DIM := Color("5d677d")
const RED := Color("ff4757")
const GOLD := Color("ffc83d")
const CYAN := Color("3dd6ff")
const VIOLET := Color("7c5cff")
const NAVY := Color("111827")
const P1_COLOR := Color("ff4757")
const CPU_COLOR := Color("7f8aa3")
## Port colours (ART_DIRECTION.md 2.1): nameplates, tags, KO blasts and launch trails.
const PORT := [Color("ff4757"), Color("3d8bff"), Color("ffc83d"), Color("34d17a"), Color("b46bff")]

# ---------------------------------------------------------------- type tokens
const F_DISPLAY := preload("res://assets/fonts/BarlowCondensed-ExtraBoldItalic.ttf")
const F_DISPLAY2 := preload("res://assets/fonts/BarlowCondensed-BoldItalic.ttf")
const F_BOLD := preload("res://assets/fonts/Barlow-Bold.ttf")
const F_UI := preload("res://assets/fonts/Barlow-SemiBold.ttf")
const F_BODY := preload("res://assets/fonts/Barlow-Medium.ttf")

static var _caps: FontVariation


static func port_color(slot: int) -> Color:
	return PORT[clampi(slot, 0, PORT.size() - 1)]


static func heavy() -> Font:
	return F_DISPLAY


static func display() -> Font:
	return F_DISPLAY


static func display2() -> Font:
	return F_DISPLAY2


static func bold() -> Font:
	return F_BOLD


static func ui() -> Font:
	return F_UI


static func body() -> Font:
	return F_BODY


## Letter-spaced bold for small uppercase labels.
static func caps() -> Font:
	if _caps == null:
		_caps = FontVariation.new()
		_caps.base_font = F_BOLD
		_caps.spacing_glyph = 2
	return _caps


static func add_backdrop(parent: Node, theme := "rack42") -> Backdrop:
	var layer := CanvasLayer.new()
	layer.layer = -5
	parent.add_child(layer)
	var b := Backdrop.new()
	b.theme_id = theme
	b.show_monitor = false
	b.calm = true
	layer.add_child(b)
	return b


# ---------------------------------------------------------------- text
static func text_width(s: String, size: int, font: Font = null) -> float:
	if font == null:
		font = F_DISPLAY
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## Text centered on `c` with optional outline and drop shadow.
static func text_c(ci: CanvasItem, c: Vector2, s: String, size: int, col: Color, outline := 0, font: Font = null, outline_col := Color(0, 0, 0, 1), shadow := 0.0) -> void:
	if size <= 0 or col.a <= 0.0:
		return
	if font == null:
		font = F_UI
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := c + Vector2(-w * 0.5, size * 0.36)
	_text(ci, p, s, size, col, outline, font, outline_col, shadow)


static func text_l(ci: CanvasItem, p: Vector2, s: String, size: int, col: Color, width := -1.0, font: Font = null, outline := 0, outline_col := Color(0, 0, 0, 1)) -> void:
	if size <= 0 or col.a <= 0.0:
		return
	if font == null:
		font = F_UI
	if outline > 0:
		ci.draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, width, size, outline, Color(outline_col, outline_col.a * col.a))
	ci.draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, width, size, col)


static func text_r(ci: CanvasItem, p: Vector2, s: String, size: int, col: Color, font: Font = null, outline := 0) -> void:
	if size <= 0 or col.a <= 0.0:
		return
	if font == null:
		font = F_UI
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_text(ci, p - Vector2(w, 0), s, size, col, outline, font, Color.BLACK, 0.0)


static func _text(ci: CanvasItem, p: Vector2, s: String, size: int, col: Color, outline: int, font: Font, outline_col: Color, shadow: float) -> void:
	if shadow > 0.0:
		var sc := Color(0, 0, 0, 0.45 * col.a)
		if outline > 0:
			ci.draw_string_outline(font, p + Vector2(0, shadow), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, sc)
		ci.draw_string(font, p + Vector2(0, shadow), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, sc)
	if outline > 0:
		ci.draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline, Color(outline_col, outline_col.a * col.a))
	ci.draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


static func text_wrap(ci: CanvasItem, p: Vector2, s: String, size: int, col: Color, width: float) -> void:
	ci.draw_multiline_string(F_BODY, p, s, HORIZONTAL_ALIGNMENT_LEFT, width, size, -1, col)


## Small letter-spaced uppercase label.
static func label(ci: CanvasItem, p: Vector2, s: String, col := MUTED, size := 12) -> void:
	ci.draw_string(caps(), p, s.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


static func label_c(ci: CanvasItem, c: Vector2, s: String, col := MUTED, size := 12) -> void:
	var w := caps().get_string_size(s.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	ci.draw_string(caps(), c + Vector2(-w * 0.5, size * 0.36), s.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


# ---------------------------------------------------------------- shapes
static func rrect_points(r: Rect2, rad: float) -> PackedVector2Array:
	return FighterArt.rrect_points(r, rad)


static func rrect(ci: CanvasItem, r: Rect2, rad: float, col: Color) -> void:
	ci.draw_colored_polygon(rrect_points(r, rad), col)


## Rounded rect with a vertical gradient.
static func rrect_grad(ci: CanvasItem, r: Rect2, rad: float, top: Color, bottom: Color) -> void:
	var pts := rrect_points(r, rad)
	var cols := PackedColorArray()
	for p in pts:
		cols.append(top.lerp(bottom, clampf((p.y - r.position.y) / maxf(1.0, r.size.y), 0.0, 1.0)))
	ci.draw_polygon(pts, cols)


static func rrect_stroke(ci: CanvasItem, r: Rect2, rad: float, col: Color, width := 1.5) -> void:
	var p := rrect_points(r, rad)
	p.append(p[0])
	ci.draw_polyline(p, col, width, true)


## Soft drop shadow under a rounded rect.
static func shadow(ci: CanvasItem, r: Rect2, rad: float, strength := 1.0, offset := Vector2(0, 10)) -> void:
	for i in 4:
		var g := 4.0 + i * 6.0
		rrect(ci, Rect2(r.position + offset - Vector2(g, g) * 0.5, r.size + Vector2(g, g)), rad + g * 0.5, Color(0, 0, 0, 0.11 * strength))


## Standard surface: shadow, gradient fill, top highlight edge, hairline stroke.
static func panel(ci: CanvasItem, r: Rect2, rad := 18.0, alpha := 1.0, top := SURFACE_HI, bottom := SURFACE) -> void:
	shadow(ci, r, rad, alpha)
	rrect_grad(ci, r, rad, Color(top, top.a * 0.96 * alpha), Color(bottom, bottom.a * 0.96 * alpha))
	ci.draw_line(r.position + Vector2(rad, 1), Vector2(r.end.x - rad, r.position.y + 1), Color(1, 1, 1, 0.1 * alpha), 1.5)
	rrect_stroke(ci, r, rad, Color(1, 1, 1, 0.07 * alpha), 1.0)


## Section header inside a panel: small caps label with an accent tick.
static func section(ci: CanvasItem, p: Vector2, s: String, accent := RED) -> void:
	ci.draw_rect(Rect2(p + Vector2(0, -11), Vector2(3, 13)), accent)
	label(ci, p + Vector2(10, 0), s, MUTED, 12)


static func vgradient(ci: CanvasItem, r: Rect2, top: Color, bottom: Color) -> void:
	ci.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([top, top, bottom, bottom]))


static func hgradient(ci: CanvasItem, r: Rect2, left: Color, right: Color) -> void:
	ci.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([left, right, right, left]))


static func slant_points(r: Rect2, slant: float) -> PackedVector2Array:
	return PackedVector2Array([r.position + Vector2(slant, 0), Vector2(r.end.x, r.position.y), Vector2(r.end.x - slant, r.end.y), Vector2(r.position.x, r.end.y)])


static func slant_rect(ci: CanvasItem, r: Rect2, slant: float, col: Color) -> void:
	ci.draw_colored_polygon(slant_points(r, slant), col)


static func slant_outline(ci: CanvasItem, r: Rect2, slant: float, col: Color, width := 2.0) -> void:
	var p := slant_points(r, slant)
	p.append(p[0])
	ci.draw_polyline(p, col, width, true)


static func slant_gradient(ci: CanvasItem, r: Rect2, slant: float, left: Color, right: Color) -> void:
	ci.draw_polygon(slant_points(r, slant), PackedColorArray([left, right, right, left]))


static func burst(ci: CanvasItem, c: Vector2, radius: float, rays: int, rot: float, col: Color) -> void:
	for i in rays:
		var a0 := rot + TAU * i / rays
		var a1 := a0 + TAU / rays * 0.5
		ci.draw_colored_polygon(PackedVector2Array([c, c + Vector2(cos(a0), sin(a0)) * radius, c + Vector2(cos(a1), sin(a1)) * radius]), col)


## Soft radial glow made of stacked translucent circles.
static func glow(ci: CanvasItem, c: Vector2, radius: float, col: Color, steps := 7) -> void:
	for i in steps:
		var k := 1.0 - float(i) / steps
		ci.draw_circle(c, radius * k, Color(col, col.a / steps))


## Cone of light from `top` widening down to `bottom`.
static func spotlight(ci: CanvasItem, top: Vector2, bottom: Vector2, top_w: float, bottom_w: float, col: Color) -> void:
	var pts := PackedVector2Array([top + Vector2(-top_w * 0.5, 0), top + Vector2(top_w * 0.5, 0), bottom + Vector2(bottom_w * 0.5, 0), bottom + Vector2(-bottom_w * 0.5, 0)])
	ci.draw_polygon(pts, PackedColorArray([col, col, Color(col, 0.0), Color(col, 0.0)]))


## Glossy pedestal disc for character renders.
static func pedestal(ci: CanvasItem, c: Vector2, rx: float, ry: float, accent: Color) -> void:
	FighterArt.ellipse(ci, c + Vector2(0, ry * 0.9), rx * 1.08, ry * 1.1, Color(0, 0, 0, 0.45), 40)
	FighterArt.ellipse(ci, c + Vector2(0, ry * 0.45), rx, ry, Color("0d1222"), 40)
	FighterArt.ellipse(ci, c, rx, ry, Color("1b2440"), 40)
	FighterArt.ellipse(ci, c, rx * 0.86, ry * 0.8, Color(accent, 0.18), 40)
	var pts := PackedVector2Array()
	for i in 41:
		var a := PI + PI * i / 40.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_polyline(pts, Color(accent, 0.75), 2.0, true)


## Wide band with a moving light sweep (READY TO FIGHT, GAME!).
static func banner(ci: CanvasItem, y: float, height: float, width: float, t: float, base: Color, accent: Color, _slant := 0.0) -> void:
	var r := Rect2(-20, y - height * 0.5, width + 40, height)
	ci.draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([base.darkened(0.25), base.lightened(0.05), base.darkened(0.25), base.darkened(0.45)]))
	var sweep := fmod(t * 0.6, 1.6) - 0.3
	var sx := r.position.x + sweep * r.size.x
	ci.draw_polygon(PackedVector2Array([Vector2(sx - 140, r.position.y), Vector2(sx + 40, r.position.y), Vector2(sx - 20, r.end.y), Vector2(sx - 200, r.end.y)]),
		PackedColorArray([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0.0)]))
	ci.draw_rect(Rect2(r.position.x, r.position.y - 3, r.size.x, 3), accent)
	ci.draw_rect(Rect2(r.position.x, r.end.y, r.size.x, 3), accent)


## Pill button. `sel` 0..1 animates focus (fill, glow, scale, chevron).
static func button(ci: CanvasItem, r: Rect2, label_text: String, sel: float, size := 26, accent := RED) -> void:
	var g := 4.0 * sel
	var rr := r.grow_individual(g, g * 0.5, g, g * 0.5)
	var rad := rr.size.y * 0.5
	shadow(ci, rr, rad, 0.8 + 0.6 * sel)
	if sel > 0.02:
		glow(ci, rr.get_center(), rr.size.x * 0.55, Color(accent, 0.2 * sel), 10)
	rrect_grad(ci, rr, rad, SURFACE_HI.lerp(accent.lightened(0.1), sel), SURFACE.lerp(accent.darkened(0.25), sel))
	ci.draw_line(rr.position + Vector2(rad, 1.5), Vector2(rr.end.x - rad, rr.position.y + 1.5), Color(1, 1, 1, 0.12 + 0.18 * sel), 1.5)
	rrect_stroke(ci, rr, rad, Color(1, 1, 1, 0.08 + 0.3 * sel), 1.0)
	text_c(ci, rr.get_center() + Vector2(0, 1), label_text, size, Color(TEXT, 0.75 + 0.25 * sel), 0, F_DISPLAY)
	if sel > 0.05:
		var cx := rr.end.x - rad - 4
		var cy := rr.get_center().y
		ci.draw_polyline(PackedVector2Array([Vector2(cx - 5, cy - 7), Vector2(cx + 2, cy), Vector2(cx - 5, cy + 7)]), Color(1, 1, 1, sel), 2.5, true)


## Small pill tag (P1 / CPU / LV).
static func chip(ci: CanvasItem, c: Vector2, label_text: String, col: Color, size := 14) -> Rect2:
	size = maxi(size, 1)
	var w := F_DISPLAY.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x + size * 0.9
	var r := Rect2(c - Vector2(w * 0.5, size * 0.62), Vector2(w, size * 1.24))
	rrect(ci, r, r.size.y * 0.5, col)
	text_c(ci, c + Vector2(0, 0.5), label_text, size, Color.WHITE, 0, F_DISPLAY)
	return r


## Horizontal stat meter with segments.
static func meter(ci: CanvasItem, p: Vector2, value: int, maxv: int, col: Color, seg_w := 22.0, h := 6.0) -> void:
	for i in maxv:
		var r := Rect2(p + Vector2(i * (seg_w + 4), 0), Vector2(seg_w, h))
		rrect(ci, r, h * 0.5, col if i < value else Color(1, 1, 1, 0.1))


static func ease_out(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - x, 3.0)


static func ease_back(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	var c1 := 1.70158
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(x - 1.0, 3.0) + c1 * pow(x - 1.0, 2.0)
