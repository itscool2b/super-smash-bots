class_name PuppetPortraits
extends RefCounted
## Puppet portraits for the HUD and icons: each (mascot, expression) is rendered ONCE into a small
## transparent SubViewport (UPDATE_ONCE) and reused as a texture, so in-battle avatars, stock pips
## and off-screen bubbles cost one textured quad each instead of a live puppet.
## The viewports live under the Game autoload, so they persist across scenes.

const SIZE := 128

static var _cache: Dictionary = {}
static var _host: Node

## Framing per mascot: [puppet height in px inside the 128 px square, feet y]
const FRAME := {
	"claude": [84.0, 112.0], "dot": [104.0, 120.0], "grok": [100.0, 118.0],
	"hermes": [168.0, 192.0], "muse": [112.0, 124.0],
}


static func get_tex(id: String, face := "idle") -> Texture2D:
	var key := id + "|" + face
	if _cache.has(key):
		return _cache[key]
	if _host == null or not is_instance_valid(_host):
		_host = Engine.get_main_loop().root.get_node_or_null("Game")
		if _host == null:
			return null
	var vp := SubViewport.new()
	vp.size = Vector2i(SIZE, SIZE)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	_host.add_child(vp)
	var fr: Array = FRAME.get(id, [100.0, 118.0])
	var p := Puppet.make(id, {"ink_scale": 0.9, "feather": 0.9, "face": face, "seed": 1, "static": true})
	p.auto_face = false
	p.scale = Vector2.ONE * float(fr[0]) / p.height
	p.position = Vector2(SIZE * 0.5, float(fr[1]))
	p.set_rim(Color(0.8, 0.9, 1.0), Vector2(1, -0.5), 0.75)
	vp.add_child(p)
	p.set_face(face)
	var tex := vp.get_texture()
	_cache[key] = tex
	return tex


## Draws a portrait centred at `c`, `size` px wide (no-op until the texture exists).
static func draw(ci: CanvasItem, id: String, face: String, c: Vector2, size: float, alpha := 1.0) -> void:
	var tex := get_tex(id, face)
	if tex == null:
		return
	ci.draw_texture_rect(tex, Rect2(c - Vector2(size, size) * 0.5, Vector2(size, size)), false, Color(1, 1, 1, alpha))


## Renders the faces a match is likely to need up front (during the countdown) so no portrait
## has to be built mid-fight.
static func warm(ids: Array) -> void:
	for id: String in ids:
		for f: String in ["idle", "attack", "hurt", "dizzy", "guard", "happy", "ko"]:
			get_tex(id, f)
