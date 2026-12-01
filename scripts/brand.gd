class_name Brand
extends RefCounted
## Fighter identity: which mascot each fighter is, its in-game size and its brand palette
## (see assets/logos/SOURCES.md). All drawing goes through the animated rigs in Mascot.
##
##   claude -> Claw'd (Claude's pixel crab)      dot    -> OpenAI Dot (yellow plush, glasses, bow tie)
##   grok   -> Grok Bot (gray ball, pill eyes)   hermes -> Nous Girl          muse -> Jollybot

const FIGHTERS := {
	"claude": {
		"mascot": "Claw'd", "owner": "Anthropic", "height": 60.0,
		"primary": Color("d97757"), "secondary": Color("dc6038"), "light": Color("f2e7df"), "dark": Color("141413"),
		"card": [Color("2a1810"), Color("140c09")],
	},
	"dot": {
		"mascot": "OpenAI Dot", "owner": "OpenAI", "height": 78.0,
		"primary": Color("efba14"), "secondary": Color("111111"), "light": Color("fff4cc"), "dark": Color("0b0b0b"),
		"card": [Color("2b2206"), Color("100d04")],
	},
	"grok": {
		"mascot": "Grok Bot", "owner": "SpaceXSI / xAI", "height": 70.0,
		"primary": Color("cfd2d8"), "secondary": Color("777777"), "light": Color("ffffff"), "dark": Color("0e0e0e"),
		"card": [Color("22252b"), Color("0e0f12")],
	},
	"hermes": {
		"mascot": "Nous Girl", "owner": "Nous Research", "height": 88.0,
		"primary": Color("ffffff"), "secondary": Color("000000"), "light": Color("ffffff"), "dark": Color("000000"),
		"card": [Color("1c1d26"), Color("08080c")],
	},
	"muse": {
		"mascot": "Jollybot", "owner": "Meta", "height": 84.0,
		"primary": Color("0082fb"), "secondary": Color("0040dc"), "light": Color("7fbfff"), "dark": Color("061537"),
		"card": [Color("0a2a66"), Color("06122e")],
	},
}


static func spec(id: String) -> Dictionary:
	return FIGHTERS[id]


## Bright brand color for effects and UI accents.
static func accent(id: String) -> Color:
	return FIGHTERS[id].light if id == "muse" else FIGHTERS[id].primary


static func ground(id: String) -> Color:
	return FIGHTERS[id].dark


static func card_colors(id: String) -> Array:
	return FIGHTERS[id].card


static func icon_bg(id: String) -> Color:
	return FIGHTERS[id].card[0]


## On-screen size of a fighter's mascot in battle.
static func mascot_size(id: String) -> Vector2:
	var h: float = FIGHTERS[id].height
	return Vector2(h * Mascot.ASPECT[id], h)


static func _idle_pose(extra := {}) -> Dictionary:
	var t := Time.get_ticks_msec() / 1000.0
	var p := {"t": t, "face": "blink" if fmod(t, 3.7) < 0.12 else "idle"}
	p.merge(extra, true)
	return p


## In-world mascot, `center` = middle of the body.
static func draw_sprite(ci: CanvasItem, id: String, center: Vector2, scale := 1.0, rot := 0.0, alpha := 1.0) -> void:
	var size := mascot_size(id) * scale
	Mascot.draw(ci, id, center + Vector2(0, size.y * 0.5), size.y, _idle_pose({"rot": rot, "alpha": alpha}))


static func draw_portrait(ci: CanvasItem, id: String, center: Vector2, box: Vector2, alpha := 1.0, extra := {}) -> void:
	var p := _idle_pose({"alpha": alpha})
	p.merge(extra, true)
	Mascot.draw_fit(ci, id, center, box, p)


static func draw_icon(ci: CanvasItem, id: String, center: Vector2, size: float, alpha := 1.0) -> void:
	Mascot.draw_fit(ci, id, center, Vector2(size, size), {"alpha": alpha})


static func draw_splash(ci: CanvasItem, id: String, center: Vector2, box: Vector2, alpha := 1.0, extra := {}) -> void:
	draw_portrait(ci, id, center, box, alpha, extra)
