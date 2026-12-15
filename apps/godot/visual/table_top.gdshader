// Dessus de la table hexagonale en 3D : bois marqueté, grille hexagonale, secteurs de peuple teintés.
// Angles en degrés, 0° = haut de l'écran (−z), sens horaire. Au plus 4 secteurs : (début, largeur, éclat, 0 = inactif sinon 1 + rangée de tuiles du peuple) et (r, g, b, _).
// Les cases d'un secteur reçoivent la tuile de leur peuple (planche `tiles` : 4 colonnes = base, variante 1, variante 2, rare ; une rangée par peuple).
shader_type spatial;

uniform sampler2D wood : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D tiles : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float tile_rows = 6.0;
uniform float use_tiles = 0.0;
uniform float hole = 0.072;      // rayon du centre sans tuile, en fraction de la toile
uniform vec4 sec[4];
uniform vec4 col[4];
uniform float radius = 0.449;    // rayon (centre → sommet) du dessus hexagonal, en fraction de la toile
uniform float strength = 0.5;
uniform float hex_w = 200.0;     // largeur d'une case (unités de la toile de 2048)
uniform vec2 hover = vec2(0.0);  // point survolé, en unités de la toile (centre de la table en 0,0)
uniform float hover_on = 0.0;
// Mode territoire : une texture de données par case (largeur GRID_W, hauteur GRID_H ; texel = demi-colonne, rangée de la grille).
//   cell_col : rgb = couleur du peuple qui tient la case, a = (1 + rangée de tuiles) / 8, 0 = case neutre.
//   cell_fx  : r = état (0 neutre, 0.33 terraformation en cours, 0.66 terraformée, 1 capitale), g = surbrillance (0 aucune, 0.33 pose, 0.66 déplacement, 1 attaque).
uniform sampler2D cell_col : filter_nearest;
uniform sampler2D cell_fx : filter_nearest;
uniform float use_cells = 0.0;
uniform vec2 grid_size = vec2(40.0, 16.0);
uniform float pulse = 0.0;

varying vec2 uv_t;
varying vec2 pos_t;

void vertex() {
	uv_t = VERTEX.xz / 2048.0 + vec2(0.5);
	pos_t = VERTEX.xz;
}

// Distance hexagonale au centre (hexagone régulier à sommets à gauche et à droite) : vaut l'apothème sur le bord.
float hexd(vec2 p) {
	return max(abs(p.y), abs(p.x) * 0.8660254 + abs(p.y) * 0.5);
}

// Centre de la case hexagonale (pointes en haut) la plus proche de `q`, en largeurs de case.
vec2 hex_centre(vec2 q) {
	float r = 0.8660254;
	vec2 a = vec2(round(q.x), 2.0 * round(q.y / (2.0 * r)) * r);
	vec2 b = vec2(round(q.x - 0.5) + 0.5, (2.0 * round((q.y / r - 1.0) / 2.0) + 1.0) * r);
	return dot(q - a, q - a) < dot(q - b, q - b) ? a : b;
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
			float inside = edge * centre * step(hexd(p), radius * 0.8660254);
			float k = use_cells > 0.5 ? 0.0 : 1.0;
			tint *= mix(vec3(1.0), col[i].rgb, strength * inside * k);
			glow += col[i].rgb * sec[i].z * inside * k;
		}
	}
	// tuile du peuple : chaque case dont le centre est dans un secteur reçoit sa tuile (variante tirée de la case)
	vec2 cq = pos_t / hex_w;
	vec2 cc = hex_centre(cq);
	vec2 cp = cc * hex_w / 2048.0;
	float ca = mod(degrees(atan(cp.x, -cp.y)) + 360.0, 360.0);
	float on_table = step(hexd(cp), radius * 0.8660254) * step(hole, length(cp));
	vec3 tile = vec3(0.0);
	float tile_w = 0.0;
	vec3 tile_tint = vec3(1.0);
	vec4 fx = vec4(0.0);
	vec3 owner_col = vec3(1.0);
	if (use_cells > 0.5) {
		vec2 gi = vec2(round(cc.x * 2.0) + grid_size.x * 0.5, round(cc.y / 0.8660254) + grid_size.y * 0.5);
		if (gi.x >= 0.0 && gi.y >= 0.0 && gi.x < grid_size.x && gi.y < grid_size.y) {
			vec2 tuv = (gi + vec2(0.5)) / grid_size;
			vec4 cd = texture(cell_col, tuv);
			fx = texture(cell_fx, tuv);
			float row = round(cd.a * 8.0) - 1.0;
			if (row >= -0.5 && on_table > 0.5 && use_tiles > 0.5) {
				float h = fract(sin(dot(cc, vec2(12.9898, 78.233))) * 43758.5453);
				float col_i = h < 0.58 ? 0.0 : (h < 0.78 ? 1.0 : (h < 0.94 ? 2.0 : 3.0));
				vec2 u = clamp(vec2(0.5) + (cq - cc) / 1.16, 0.0, 1.0);
				u = 0.02 + 0.96 * u;
				vec2 auv = vec2((col_i + u.x) / 4.0, (row + u.y) / tile_rows);
				tile = texture(tiles, auv).rgb;
				tile_w = fx.r > 0.5 ? 1.0 : 0.0;   // terraformation en cours : la case reste neutre (bois nu), seul son liseré annonce le peuple
				owner_col = cd.rgb;
				tile_tint = mix(vec3(1.0), cd.rgb, 0.22);
			}
		}
	} else {
		for (int i = 0; i < 4; i++) {
			if (sec[i].w > 0.5) {
				float t = mod(ca - sec[i].x + 360.0, 360.0);
				if (t < sec[i].y && on_table > 0.5 && use_tiles > 0.5) {
					float h = fract(sin(dot(cc, vec2(12.9898, 78.233))) * 43758.5453);
					float col_i = h < 0.58 ? 0.0 : (h < 0.78 ? 1.0 : (h < 0.94 ? 2.0 : 3.0));
					vec2 u = clamp(vec2(0.5) + (cq - cc) / 1.16, 0.0, 1.0);
					u = 0.02 + 0.96 * u;
					vec2 auv = vec2((col_i + u.x) / 4.0, (sec[i].w - 1.0 + u.y) / tile_rows);
					tile = texture(tiles, auv).rgb;
					tile_w = 1.0;
					tile_tint = mix(vec3(1.0), col[i].rgb, 0.18);
				}
			}
		}
	}
	// bois : le centre de l'illustration (le soleil de marqueterie), recadré sur le dessus
	vec2 uv_w = vec2(0.5) + (pos_t / 900.0) * 0.30;
	vec3 base = mix(texture(wood, uv_w).rgb * tint, tile * tile_tint, tile_w);
	// grille : un trait sombre sur le bord de chaque case, la case survolée s'éclaircit
	vec2 q = pos_t / hex_w;
	vec2 c = hex_centre(q);
	vec2 d = abs(q - c);
	float m = max(d.x, d.x * 0.5 + d.y * 0.8660254);
	float line = smoothstep(0.5 - 0.035, 0.5 - 0.01, m);
	base = mix(base, base * 0.45, line * 0.8);
	vec2 hq = hover / hex_w;
	float is_hover = hover_on * step(length(c - hex_centre(hq)), 0.01);
	base += vec3(1.0, 0.9, 0.6) * 0.16 * is_hover * (1.0 - line * 0.6);
	// territoire : liseré de la couleur du peuple sur les cases tenues, capitale cerclée d'or, surbrillance des cases jouables
	if (use_cells > 0.5) {
		float edge_k = smoothstep(0.5 - 0.11, 0.5 - 0.04, m) * (1.0 - smoothstep(0.5 - 0.035, 0.5 - 0.02, m));
		base = mix(base, owner_col, edge_k * (fx.r > 0.2 ? (fx.r > 0.5 ? 0.75 : 0.5) : 0.0));
		float cap = step(0.9, fx.r);
		float ring = smoothstep(0.5 - 0.2, 0.5 - 0.15, m) * (1.0 - smoothstep(0.5 - 0.13, 0.5 - 0.09, m));
		base = mix(base, vec3(1.0, 0.82, 0.3), cap * ring);
		float hl = fx.g;
		vec3 hc = hl > 0.9 ? vec3(0.95, 0.3, 0.25) : (hl > 0.5 ? vec3(0.98, 0.75, 0.2) : vec3(0.3, 0.9, 0.45));
		float on = step(0.2, hl) * (0.35 + 0.25 * sin(pulse * 4.0));
		base = mix(base, hc, on * (1.0 - line * 0.5));
	}
	ALBEDO = base;
	ROUGHNESS = 0.55;
	SPECULAR = 0.4;
	EMISSION = glow * 0.5;
}
