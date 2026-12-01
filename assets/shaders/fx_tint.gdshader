shader_type canvas_item;
// Colours the baked VFX masks (tools/bake_fx.gd): R = white core, G = ink rim, A = coverage.
// Everything else takes the effect's tint (a fighter's accent or port colour).
uniform vec4 tint : source_color = vec4(0.5, 0.8, 1.0, 1.0);
uniform vec4 ink : source_color = vec4(0.082, 0.071, 0.11, 1.0);
uniform vec4 core : source_color = vec4(1.0, 0.99, 0.96, 1.0);

void fragment() {
	vec4 t = texture(TEXTURE, UV);
	vec3 c = mix(tint.rgb, core.rgb, t.r);
	c = mix(c, ink.rgb, t.g);
	COLOR = vec4(c, COLOR.a);
}
