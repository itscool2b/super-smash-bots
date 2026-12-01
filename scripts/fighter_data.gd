class_name FighterData
extends RefCounted
## All fighter stats and movesets. Frame numbers are at 60 fps.
##
## Move fields:
##   name, len (total frames), kind (normal|projectile|charge|dash|recover|teleport|counter|slam)
##   win: [{s, e, hits:[hit...]}]   active windows; each window can hit a given fighter once
##   hit: {p: offset from feet (facing right), r: radius, d: damage, a: angle deg (0=forward, 90=up, -90=down),
##         b: base knockback, g: knockback growth}
##   ll: landing lag (aerials), helpless: true -> can't act until landing
##   proj + proj_f (or proj_s/proj_e/proj_every): projectile spawns
##   dash: {s, e, v}  recover: {s, e, vx, vy}  teleport: {f, dist}  counter: {s, e}  slam: {f, vy}

const ORDER := ["claude", "dot", "grok", "hermes", "muse"]

static var _roster: Dictionary = {}


static func get_data(id: String) -> Dictionary:
	if _roster.is_empty():
		_build()
	return _roster[id]


static func H(px: float, py: float, r: float, d: float, a: float, b: float, g: float) -> Dictionary:
	return {"p": Vector2(px, py), "r": r, "d": d, "a": a, "b": b, "g": g}


static func W(s: int, e: int, hits: Array) -> Dictionary:
	return {"s": s, "e": e, "hits": hits}


static func _build() -> void:
	# ------------------------------------------------------------ CLAUDE
	_roster["claude"] = {
		"name": "Claw'd", "title": "Claude's Thoughtful Crab",
		"color": Color("d97757"), "accent": Color("f6e7d8"), "dark": Color("5c2a1a"),
		"blurb": "Claude's pixel-crab mascot. Careful, helpful, surprisingly hard to KO. Thinks before it pinches.",
		"weight": 100, "walk": 430.0, "air": 370.0, "jump": 950.0, "air_jump": 880.0, "air_jumps": 1,
		"gravity": 2400.0, "fall": 950.0, "ff": 1500.0, "w": 76.0, "h": 60.0,
		"stats": {"Weight": 3, "Speed": 3, "Jump": 3, "Range": 4},
		"ai": {"aggro": 0.6, "zoning": 0.4, "shield": 0.25, "counter": 0.3},
		"moves": {
			"jab": {"name": "Gentle Correction", "len": 16, "win": [W(3, 5, [H(40, -36, 24, 3, 45, 16, 35)])]},
			"side": {"name": "Artifact Swipe", "len": 30, "win": [W(7, 10, [H(54, -36, 30, 9, 38, 30, 95)])], "fx": "panel"},
			"up": {"name": "Context Window", "len": 32, "win": [W(6, 12, [H(8, -84, 36, 8, 88, 34, 100)])], "fx": "window"},
			"down": {"name": "Constitutional Sweep", "len": 28, "win": [W(6, 9, [H(46, -8, 26, 8, 26, 28, 88), H(-46, -8, 26, 8, 154, 28, 88)])]},
			"nair": {"name": "Crab Spin", "len": 26, "ll": 6, "win": [W(5, 14, [H(0, -35, 44, 7, 45, 24, 82)])]},
			"down_air": {"name": "Footnote", "len": 34, "ll": 12, "win": [W(9, 13, [H(0, 6, 28, 11, -80, 24, 78)])]},
			"special_n": {"name": "Extended Thinking", "kind": "charge", "len": 34, "charge_f": 8, "charge_max": 90, "proj_f": 9,
				"proj": {"v": Vector2(640, 0), "r": 16.0, "r_max": 36.0, "d": 5.0, "d_max": 21.0, "a": 40.0, "b": 30.0, "g": 70.0, "g_max": 105.0,
					"life": 1.6, "style": "thought", "off": Vector2(40, -40)}},
			"special_s": {"name": "Artifact", "kind": "projectile", "len": 36, "proj_f": 12,
				"proj": {"v": Vector2(780, 0), "r": 22.0, "d": 8.0, "a": 35.0, "b": 34.0, "g": 70.0, "life": 1.0, "style": "artifact", "off": Vector2(40, -38)}},
			"special_u": {"name": "Sparkle Ascent", "kind": "recover", "len": 46, "helpless": true,
				"recover": {"s": 6, "e": 27, "vx": 430.0, "vy": -1020.0},
				"win": [W(6, 9, [H(0, -40, 40, 2, 90, 30, 10)]), W(12, 15, [H(0, -40, 40, 2, 90, 30, 10)]),
					W(18, 21, [H(0, -40, 40, 2, 90, 30, 10)]), W(28, 32, [H(0, -50, 46, 6, 75, 45, 100)])]},
			"special_d": {"name": "Polite Refusal", "kind": "counter", "len": 44, "counter": {"s": 5, "e": 26}},
		},
	}
	# ------------------------------------------------------------ DOT
	_roster["dot"] = {
		"name": "OpenAI Dot", "title": "The Professor",
		"color": Color("17181c"), "accent": Color("ffffff"), "dark": Color("000000"), "ui": Color("8fa3ff"),
		"blurb": "OpenAI's fuzzy, bow-tied mascot. A floaty zoner: voice, images and deep research from range.",
		"weight": 95, "walk": 400.0, "air": 400.0, "jump": 900.0, "air_jump": 860.0, "air_jumps": 1,
		"gravity": 2000.0, "fall": 820.0, "ff": 1300.0, "w": 68.0, "h": 72.0,
		"stats": {"Weight": 3, "Speed": 2, "Jump": 4, "Range": 5},
		"ai": {"aggro": 0.45, "zoning": 0.75, "shield": 0.2, "counter": 0.0},
		"moves": {
			"jab": {"name": "Ping", "len": 16, "win": [W(3, 5, [H(38, -33, 22, 3, 50, 18, 30)])]},
			"side": {"name": "Autocomplete", "len": 32, "win": [W(8, 12, [H(60, -33, 28, 10, 35, 32, 92)])], "fx": "stretch"},
			"up": {"name": "Scale Up", "len": 34, "win": [W(7, 13, [H(0, -76, 42, 9, 90, 32, 95)])], "fx": "inflate"},
			"down": {"name": "Token Drop", "len": 30, "win": [W(8, 11, [H(32, -6, 30, 9, 80, 40, 70)])]},
			"nair": {"name": "Halo", "len": 26, "ll": 6, "win": [W(5, 14, [H(0, -33, 46, 7, 45, 24, 80)])]},
			"down_air": {"name": "Weight Decay", "len": 34, "ll": 12, "win": [W(9, 13, [H(0, 6, 30, 11, -80, 24, 78)])]},
			"special_n": {"name": "Voice Mode", "kind": "projectile", "len": 34, "proj_f": 12,
				"proj": {"v": Vector2(520, 0), "r": 22.0, "grow": 26.0, "d": 7.0, "a": 45.0, "b": 40.0, "g": 60.0, "life": 1.0, "style": "wave", "off": Vector2(40, -34)}},
			"special_s": {"name": "Image Gen", "kind": "projectile", "len": 40, "proj_f": 14,
				"proj": {"v": Vector2(470, -640), "grav": 1900.0, "r": 28.0, "d": 12.0, "a": 60.0, "b": 40.0, "g": 82.0, "life": 1.8, "style": "canvas", "off": Vector2(30, -50)}},
			"special_u": {"name": "Ascend", "kind": "teleport", "len": 30, "helpless": true, "teleport": {"f": 14, "dist": 300.0},
				"win": [W(14, 17, [H(0, -33, 42, 6, 70, 40, 70)])]},
			"special_d": {"name": "Deep Research", "kind": "projectile", "len": 34, "proj_f": 10, "max_one": true,
				"proj": {"v": Vector2(0, 0), "r": 20.0, "d": 14.0, "a": 70.0, "b": 50.0, "g": 90.0, "life": 1.25, "fuse": 1.1, "boom_r": 76.0,
					"style": "research", "off": Vector2(56, -34)}},
		},
	}
	# ------------------------------------------------------------ GROK BOT
	_roster["grok"] = {
		"name": "Grok Bot", "title": "The Wildcard",
		"color": Color("2a2c33"), "accent": Color("7df9ff"), "dark": Color("0c0d10"), "ui": Color("7df9ff"),
		"blurb": "Heavy, fast-falling and allergic to holding back. Hot takes hit hard.",
		"weight": 112, "walk": 450.0, "air": 340.0, "jump": 1000.0, "air_jump": 900.0, "air_jumps": 1,
		"gravity": 2700.0, "fall": 1050.0, "ff": 1650.0, "w": 64.0, "h": 68.0,
		"stats": {"Weight": 5, "Speed": 4, "Jump": 2, "Range": 3},
		"ai": {"aggro": 0.95, "zoning": 0.2, "shield": 0.08, "counter": 0.0},
		"moves": {
			"jab": {"name": "Snark", "len": 18, "win": [W(3, 5, [H(40, -36, 24, 4, 40, 16, 35)])]},
			"side": {"name": "Hot Take", "len": 40, "win": [W(12, 15, [H(58, -36, 32, 14, 36, 34, 98)])], "fx": "fist"},
			"up": {"name": "Ratio", "len": 36, "win": [W(7, 12, [H(16, -82, 34, 11, 86, 38, 98)])]},
			"down": {"name": "Doomscroll", "len": 30, "win": [W(7, 10, [H(50, -8, 28, 10, 25, 32, 88), H(-50, -8, 28, 10, 155, 32, 88)])]},
			"nair": {"name": "Spin Cycle", "len": 28, "ll": 8, "win": [W(6, 15, [H(0, -37, 46, 9, 45, 26, 84)])]},
			"down_air": {"name": "Spike Take", "len": 40, "ll": 14, "win": [W(10, 14, [H(0, 8, 30, 13, -80, 26, 82)])]},
			"special_n": {"name": "Spicy Mode", "kind": "projectile", "len": 40, "proj_s": 8, "proj_e": 28, "proj_every": 3,
				"proj": {"v": Vector2(620, 0), "grav": -300.0, "r": 18.0, "d": 2.0, "a": 30.0, "b": 14.0, "g": 18.0, "life": 0.3, "style": "fire", "off": Vector2(40, -40), "solo": true}},
			"special_s": {"name": "Trending Rush", "kind": "dash", "len": 44, "dash": {"s": 8, "e": 24, "v": Vector2(1050, 0)},
				"win": [W(8, 24, [H(36, -36, 34, 11, 38, 40, 80)])]},
			"special_u": {"name": "Rocket Mode", "kind": "recover", "len": 46, "helpless": true,
				"recover": {"s": 8, "e": 27, "vx": 420.0, "vy": -1100.0},
				"win": [W(8, 11, [H(0, 0, 48, 9, 70, 45, 70)]), W(12, 27, [H(0, -50, 30, 4, 85, 30, 40)])]},
			"special_d": {"name": "Unhinged Slam", "kind": "slam", "len": 40, "slam": {"f": 10, "vy": 1700.0, "land": 14},
				"win": [W(10, 10, [H(0, -10, 34, 10, -75, 30, 70)]), W(14, 19, [H(64, -12, 40, 12, 40, 50, 90), H(-64, -12, 40, 12, 140, 50, 90)])]},
		},
	}
	# ------------------------------------------------------------ HERMES
	_roster["hermes"] = {
		"name": "Nous Girl", "title": "Hermes, The Messenger",
		"color": Color("7b5cff"), "accent": Color("ffd166"), "dark": Color("2b1f66"),
		"blurb": "The fastest and lightest fighter. Three jumps, function calls and 1T-parameter weights.",
		"weight": 80, "walk": 530.0, "air": 430.0, "jump": 980.0, "air_jump": 880.0, "air_jumps": 2,
		"gravity": 2500.0, "fall": 1000.0, "ff": 1550.0, "w": 62.0, "h": 80.0,
		"stats": {"Weight": 1, "Speed": 5, "Jump": 5, "Range": 3},
		"ai": {"aggro": 0.75, "zoning": 0.35, "shield": 0.15, "counter": 0.0},
		"moves": {
			"jab": {"name": "Quick Message", "len": 14, "win": [W(2, 4, [H(38, -34, 22, 3, 50, 14, 30)])]},
			"side": {"name": "Caduceus Swing", "len": 28, "win": [W(6, 10, [H(62, -36, 30, 9, 36, 30, 96)])], "fx": "staff"},
			"up": {"name": "Wing Flick", "len": 28, "win": [W(5, 10, [H(6, -78, 34, 8, 92, 30, 98)])]},
			"down": {"name": "Heel Strike", "len": 24, "win": [W(5, 8, [H(44, -6, 24, 7, 30, 26, 85), H(-44, -6, 24, 7, 150, 26, 85)])]},
			"nair": {"name": "Featherspin", "len": 24, "ll": 5, "win": [W(4, 12, [H(0, -33, 42, 6, 45, 22, 80)])]},
			"down_air": {"name": "Talaria Stomp", "len": 32, "ll": 10, "win": [W(8, 12, [H(0, 6, 28, 10, -85, 22, 75)])]},
			"special_n": {"name": "Function Call", "kind": "projectile", "len": 30, "proj_f": 10, "max_one": true,
				"proj": {"v": Vector2(840, 0), "r": 20.0, "d": 6.0, "a": 40.0, "b": 30.0, "g": 60.0, "life": 1.5, "style": "brackets", "boomerang": true, "off": Vector2(36, -36)}},
			"special_s": {"name": "Express Delivery", "kind": "dash", "len": 38, "dash": {"s": 6, "e": 18, "v": Vector2(1300, -30)},
				"win": [W(6, 18, [H(30, -34, 30, 9, 40, 35, 75)])]},
			"special_u": {"name": "Talaria Flight", "kind": "recover", "len": 42, "helpless": true,
				"recover": {"s": 5, "e": 30, "vx": 520.0, "vy": -1060.0},
				"win": [W(5, 30, [H(0, -34, 34, 5, 80, 35, 50)])]},
			"special_d": {"name": "Open Weights", "kind": "projectile", "len": 36, "proj_f": 10, "max_one": true,
				"proj": {"v": Vector2(90, 250), "grav": 3000.0, "r": 30.0, "d": 15.0, "a": -75.0, "b": 35.0, "g": 90.0, "life": 1.6, "style": "weight", "land": true, "off": Vector2(40, -10)}},
		},
	}
	# ------------------------------------------------------------ MUSE
	_roster["muse"] = {
		"name": "Jollybot", "title": "Muse's Creative Plush",
		"color": Color("21c7b4"), "accent": Color("ff5fa2"), "dark": Color("0d4a45"),
		"blurb": "A floaty artist who controls space with music notes, paint and writer's block.",
		"weight": 90, "walk": 440.0, "air": 390.0, "jump": 940.0, "air_jump": 900.0, "air_jumps": 1,
		"gravity": 2250.0, "fall": 880.0, "ff": 1400.0, "w": 72.0, "h": 76.0,
		"stats": {"Weight": 2, "Speed": 3, "Jump": 4, "Range": 5},
		"ai": {"aggro": 0.5, "zoning": 0.65, "shield": 0.2, "counter": 0.0},
		"moves": {
			"jab": {"name": "Staccato", "len": 16, "win": [W(3, 5, [H(40, -34, 22, 3, 45, 15, 30)])]},
			"side": {"name": "Brushstroke", "len": 34, "win": [W(8, 13, [H(72, -34, 30, 9, 33, 30, 92)])], "fx": "paint"},
			"up": {"name": "Crescendo", "len": 32, "win": [W(6, 12, [H(0, -82, 38, 9, 90, 32, 95)])], "fx": "notes"},
			"down": {"name": "Bass Drop", "len": 30, "win": [W(8, 11, [H(50, -6, 28, 9, 75, 38, 80), H(-50, -6, 28, 9, 105, 38, 80)])]},
			"nair": {"name": "Pirouette", "len": 26, "ll": 6, "win": [W(5, 14, [H(0, -36, 44, 7, 45, 24, 80)])]},
			"down_air": {"name": "Downbeat", "len": 34, "ll": 12, "win": [W(9, 13, [H(0, 8, 30, 11, -80, 24, 78)])]},
			"special_n": {"name": "Inspiration", "kind": "projectile", "len": 34, "proj_s": 10, "proj_e": 22, "proj_every": 6,
				"proj": {"v": Vector2(560, 0), "wave": 40.0, "r": 16.0, "d": 4.0, "a": 45.0, "b": 26.0, "g": 45.0, "life": 1.3, "style": "note", "off": Vector2(36, -40)}},
			"special_s": {"name": "Glissando", "kind": "dash", "len": 40, "dash": {"s": 6, "e": 22, "v": Vector2(980, 0)},
				"win": [W(6, 22, [H(30, -34, 30, 8, 45, 32, 70)])]},
			"special_u": {"name": "Encore", "kind": "recover", "len": 46, "helpless": true,
				"recover": {"s": 6, "e": 40, "vx": 440.0, "vy": -800.0},
				"win": [W(6, 20, [H(0, -36, 32, 3, 85, 25, 30)]), W(21, 40, [H(0, -36, 32, 4, 85, 35, 60)])]},
			"special_d": {"name": "Writer's Block", "kind": "projectile", "len": 30, "proj_f": 10, "max_one": true,
				"proj": {"v": Vector2(0, 0), "r": 40.0, "d": 7.0, "a": 50.0, "b": 40.0, "g": 70.0, "life": 3.0, "style": "block", "wall": true, "pierce": true, "off": Vector2(74, -42)}},
		},
	}
