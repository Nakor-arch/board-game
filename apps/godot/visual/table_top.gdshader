// Dessus de la table en 3D : bois marqueté, teinté par les secteurs de peuple (même rendu que l'ancien shader 2D).
// Angles en degrés, 0° = haut de l'écran (−z), sens horaire. Au plus 4 secteurs : (début, largeur, éclat, actif) et (r, g, b, _).
shader_type spatial;

uniform sampler2D wood : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 sec[4];
uniform vec4 col[4];
uniform float radius = 0.4395;   // rayon du dessus en fraction de la toile
uniform float strength = 0.5;

varying vec2 uv_t;

void vertex() {
	uv_t = VERTEX.xz / 2048.0 + vec2(0.5);
}

void fragment() {
	vec2 p = uv_t - vec2(0.5);
	float a = mod(degrees(atan(p.x, -p.y)) + 360.0, 360.0);
	float centre = smoothstep(0.08, 0.34, length(p) / 0.5);
	vec3 tint = vec3(1.0);
	vec3 glow = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		if (sec[i].w > 0.5) {
			float t = mod(a - sec[i].x + 360.0, 360.0);
			float edge = step(t, sec[i].y) * smoothstep(0.0, 8.0, t) * (1.0 - smoothstep(sec[i].y - 8.0, sec[i].y, t));
			float inside = edge * centre * step(length(p), radius);
			tint *= mix(vec3(1.0), col[i].rgb, strength * inside);
			glow += col[i].rgb * sec[i].z * inside;
		}
	}
	ALBEDO = texture(wood, uv_t).rgb * tint;
	ROUGHNESS = 0.55;
	SPECULAR = 0.4;
	EMISSION = glow * 0.5;
}
