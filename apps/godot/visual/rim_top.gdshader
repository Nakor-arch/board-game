// Bord de la table : chaque barre porte la bande de bordure du peuple de ce côté (planche `strips`, une rangée par peuple puis le neutre) :
// sur le dessus, sur la face extérieure et sur la face intérieure. Aux deux bouts des barres du haut et du bas, le dessus reçoit la pièce d'angle
// (planche `corners`, orientée coin extérieur en haut à gauche). Les bouts des barres restent en bois sombre.
shader_type spatial;

uniform sampler2D strips : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D corners : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D pairs : source_color, filter_linear_mipmap, repeat_disable;   // 15 équerres à coupure d'onglet entre deux peuples (5 × 3), bras gauche = premier peuple, bras du haut = second
uniform float use_pairs = 0.0;
uniform float corner_a_neg = 6.0;   // rangée du peuple de la barre voisine (bras vertical) au bout de coordonnée négative
uniform float corner_a_pos = 6.0;   // idem au bout positif
uniform float rows = 7.0;
uniform float row = 6.0;         // rangée pour la première moitié de la barre (coordonnée négative le long de la barre)
uniform float row2 = 6.0;        // rangée pour la seconde moitié
uniform float along_x = 1.0;     // 1 : barre le long de x (haut / bas), 0 : le long de z (côtés)
uniform float outward = 1.0;     // sens du bord extérieur sur l'axe de l'épaisseur (+1 / −1)
uniform float band = 78.0;       // épaisseur de la barre
uniform float height = 56.0;     // hauteur de la barre
uniform float module = 416.0;    // longueur d'une répétition de la bande sur le dessus
uniform float inner_len = 0.0;   // demi-longueur hors angles (> 0 : la barre a des pièces d'angle à ses bouts)
uniform float use_strips = 0.0;
uniform vec4 side_color : source_color = vec4(0.415, 0.27, 0.157, 1.0);

varying vec3 lp;
varying vec3 ln;

void vertex() {
	lp = VERTEX;
	ln = NORMAL;
}

void fragment() {
	vec3 c = side_color.rgb;
	float s = along_x > 0.5 ? lp.x : lp.z;       // le long de la barre
	float d = along_x > 0.5 ? lp.z : lp.x;       // dans l'épaisseur
	float r = s < 0.0 ? row : row2;
	if (use_strips > 0.5) {
		if (ln.y > 0.9) {
			if (inner_len > 0.0 && abs(s) > inner_len) {
				float cu = clamp((inner_len + band - abs(s)) / band, 0.0, 1.0);
				float cv = clamp(0.5 - outward * d / band, 0.0, 1.0);
				float a = s < 0.0 ? corner_a_neg : corner_a_pos;
				if (use_pairs > 0.5 && a < 5.5 && r < 5.5 && abs(a - r) > 0.5) {
					// deux peuples différents : équerre à coupure d'onglet (transposée si le peuple de la barre voisine passe après)
					float i = min(a, r);
					float j = max(a, r);
					float idx = floor(i * (11.0 - i) / 2.0 + (j - i - 1.0) + 0.5);
					vec2 q = a < r ? vec2(cu, cv) : vec2(cv, cu);
					vec2 auv = vec2((mod(idx, 5.0) + 0.01 + 0.98 * q.x) / 5.0, (floor(idx / 5.0) + 0.01 + 0.98 * q.y) / 3.0);
					c = texture(pairs, auv).rgb;
				} else {
					c = texture(corners, vec2(0.02 + 0.96 * cu, (r + 0.02 + 0.96 * cv) / rows)).rgb;
				}
			} else {
				float v = clamp(0.5 - outward * d / band, 0.0, 1.0);
				c = texture(strips, vec2(fract(s / module), (r + 0.03 + 0.94 * v) / rows)).rgb;
			}
		} else if (abs(ln.y) < 0.1) {
			// faces latérales : seulement celles qui longent la barre (normale perpendiculaire à son axe)
			float across = along_x > 0.5 ? abs(ln.z) : abs(ln.x);
			if (across > 0.9) {
				float v = clamp(0.5 - lp.y / height, 0.0, 1.0);
				float mod_f = height * 1024.0 / 192.0;
				c = texture(strips, vec2(fract(s / mod_f), (r + 0.03 + 0.94 * v) / rows)).rgb * 0.82;
			}
		}
	}
	ALBEDO = c;
	ROUGHNESS = 0.55;
}
