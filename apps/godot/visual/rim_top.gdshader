// Bord de la table : le dessus de chaque barre reçoit la bande de bordure du peuple de ce côté (planche `strips`, une rangée par
// peuple puis le neutre) ; les flancs restent en bois sombre. La bande se répète le long de la barre, son bord extérieur en haut.
shader_type spatial;

uniform sampler2D strips : source_color, filter_linear_mipmap, repeat_enable;
uniform float rows = 7.0;
uniform float row = 6.0;         // rangée de la planche pour la première moitié de la barre (coordonnée négative le long de la barre)
uniform float row2 = 6.0;        // rangée pour la seconde moitié
uniform float along_x = 1.0;     // 1 : barre le long de x (haut / bas), 0 : le long de z (côtés)
uniform float outward = 1.0;     // sens du bord extérieur sur l'axe de l'épaisseur (+1 / −1)
uniform float band = 78.0;       // épaisseur de la barre
uniform float module = 416.0;    // longueur d'une répétition de la bande
uniform float use_strips = 0.0;
uniform vec4 side_color : source_color = vec4(0.415, 0.27, 0.157, 1.0);

varying vec2 sp;
varying float is_top;

void vertex() {
	sp = along_x > 0.5 ? VERTEX.xz : VERTEX.zx;
	is_top = step(0.9, NORMAL.y);
}

void fragment() {
	vec3 c = side_color.rgb;
	if (is_top > 0.5 && use_strips > 0.5) {
		float u = fract(sp.x / module);
		float v = clamp(0.5 - outward * sp.y / band, 0.0, 1.0);
		float r = sp.x < 0.0 ? row : row2;
		vec2 uv = vec2(u, (r + 0.03 + 0.94 * v) / rows);
		c = texture(strips, uv).rgb;
	}
	ALBEDO = c;
	ROUGHNESS = 0.55;
}
