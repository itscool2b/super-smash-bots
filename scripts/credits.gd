extends Node2D
## Credits screen with the Godot Engine MIT license notice and the engine's third-party notices.

var backdrop: Backdrop
var scroll: ScrollContainer
var t := 0.0


func _ready() -> void:
	backdrop = UiUtil.add_backdrop(self)
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 120
	panel.offset_right = -120
	panel.offset_top = 40
	panel.offset_bottom = -90
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.09, 0.15, 0.95)
	sb.border_color = Color(1, 1, 1, 0.08)
	sb.set_border_width_all(1)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 18
	sb.set_corner_radius_all(18)
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	sb.content_margin_top = 20
	sb.content_margin_bottom = 20
	panel.add_theme_stylebox_override("panel", sb)
	root.add_child(panel)

	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var text := RichTextLabel.new()
	text.bbcode_enabled = true
	text.fit_content = true
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.selection_enabled = false
	text.add_theme_font_override("normal_font", UiUtil.body())
	text.add_theme_font_override("bold_font", UiUtil.bold())
	text.add_theme_font_size_override("normal_font_size", 16)
	text.add_theme_font_size_override("bold_font_size", 18)
	text.text = _build_text()
	scroll.add_child(text)

	var back := Button.new()
	back.text = "  Back  "
	back.add_theme_font_size_override("font_size", 22)
	back.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	back.offset_left = -80
	back.offset_right = 80
	back.offset_top = -72
	back.offset_bottom = -24
	back.pressed.connect(_back)
	back.add_theme_font_override("font", UiUtil.display())
	back.add_theme_font_size_override("font_size", 24)
	for st in ["normal", "hover", "pressed", "focus"]:
		var bs := StyleBoxFlat.new()
		bs.set_corner_radius_all(24)
		bs.bg_color = UiUtil.RED if st in ["hover", "focus", "pressed"] else UiUtil.SURFACE_HI
		bs.border_color = Color(1, 1, 1, 0.25 if st != "normal" else 0.1)
		bs.set_border_width_all(1)
		bs.shadow_color = Color(0, 0, 0, 0.4)
		bs.shadow_size = 10
		back.add_theme_stylebox_override(st, bs)
	root.add_child(back)
	back.grab_focus()


func _build_text() -> String:
	var s := ""
	s += "[center][font_size=44][color=#ffc83d][b]SUPER SMASH BOTS[/b][/color][/font_size]\n"
	s += "[color=#9aa4b8]A platform fighter where AI assistant mascots battle for the top of the leaderboard.[/color][/center]\n\n"
	s += "[b][color=#ffc83d]Credits[/color][/b]\n"
	s += "Game design, code, mascot rigs and animation, stages, UI, effects and synthesized sound effects were made for this project in Godot / GDScript.\n\n"
	s += "[b][color=#ffc83d]Mascots[/color][/b]\n"
	s += "Each fighter is its company's mascot, built from the owner-provided reference files listed in assets/logos/SOURCES.md. "
	s += "Per the project owner's direction, the mascots are animated with squash & stretch, mirroring and expression changes.\n"
	s += "  - Claw'd (Claude's mascot): Anthropic. Pixel rig rebuilt block-for-block from assets/logos/claude-clawd.png\n"
	s += "  - OpenAI Dot (OpenAI's mascot): OpenAI. assets/logos/openai-dot.png, background made transparent, expression overlays\n"
	s += "  - Grok Bot: SpaceXSI / xAI. Vector rig drawn from assets/logos/grokbot-mascot-ref.png\n"
	s += "  - Nous Girl (Hermes Agent mascot): Nous Research. Official art, github.com/NousResearch/hermes-agent\n"
	s += "  - Jollybot (Muse mascot): Meta Platforms, Inc. assets/logos/muse-jollybot-avatar.png, background made transparent, expression overlays\n"
	s += "These mascots are trademarks and copyrighted works of their respective owners.\n\n"
	s += "[b][color=#ffc83d]Fonts[/color][/b]\n"
	s += "Barlow and Barlow Condensed, Copyright 2017 The Barlow Project Authors (github.com/jpt/barlow), "
	s += "licensed under the SIL Open Font License, Version 1.1:\n\n"
	s += "[color=#b8c2e0]" + _escape(FileAccess.get_file_as_string("res://assets/fonts/Barlow-OFL.txt")) + "[/color]\n\n"
	s += "[b][color=#ffc83d]Disclaimer[/color][/b]\n"
	s += "This is an unofficial fan game/parody. It is not affiliated with, sponsored or endorsed by Anthropic, OpenAI, SpaceXSI/xAI, "
	s += "Nous Research, Meta or Nintendo. Claude, OpenAI, Grok, Grok Bot, Hermes, Muse and related names, logos and mascots belong to their owners.\n\n"
	s += "[b][color=#ffc83d]Godot Engine[/color][/b]\n"
	s += "This game uses Godot Engine, available under the following license:\n\n"
	s += "[color=#cfd8ff]" + _escape(Engine.get_license_text()) + "[/color]\n\n"
	s += "[b][color=#ffc83d]Third-party components included in Godot Engine[/color][/b]\n"
	s += "Godot Engine includes the following third-party components. Their full license texts are listed after the table.\n\n"
	var lic_used := {}
	for info in Engine.get_copyright_info():
		var parts: Array = info.get("parts", [])
		var lines := PackedStringArray()
		for p in parts:
			var cr: PackedStringArray = p.get("copyright", PackedStringArray())
			var lic: String = p.get("license", "")
			lic_used[lic] = true
			lines.append("    © " + _escape(", ".join(cr)) + "  [color=#8899bb](" + _escape(lic) + ")[/color]")
		s += "[b]" + _escape(String(info.get("name", ""))) + "[/b]\n" + "\n".join(lines) + "\n"
	s += "\n[b][color=#ffc83d]License texts[/color][/b]\n\n"
	var licenses := Engine.get_license_info()
	for key in licenses:
		s += "[b]" + _escape(String(key)) + "[/b]\n[color=#b8c2e0]" + _escape(String(licenses[key])) + "[/color]\n\n"
	return s


func _escape(s: String) -> String:
	return s.replace("[", "[lb]")


func _process(delta: float) -> void:
	t += delta
	backdrop.focus = Vector2(t * 30.0, 0)
	var dy := Input.get_axis("p_up", "p_down")
	if absf(dy) > 0.1:
		scroll.scroll_vertical += int(dy * 900.0 * delta)
	if Input.is_action_just_pressed("p_pause") or Input.is_action_just_pressed("m_back"):
		_back()


func _back() -> void:
	Game.play("back")
	Game.goto("res://scenes/title.tscn")
