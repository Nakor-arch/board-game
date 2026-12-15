// Bord de la table : un anneau qui suit le contour des cases. Chaque arête porte la bande de bordure du peuple de ce côté
// (planche `strips`, une rangée par peuple puis le neutre) : sur le dessus, sur la face extérieure et sur la face intérieure.
// UV.x = abscisse le long du bord, UV.y = position en travers (0 extérieur → 1 intérieur) ou en hauteur (0 haut → 1 bas) ; COLOR.r = rangée / 16.
shader_type spatial;

uniform sampler2D strips : source_color, filter_linear_mipmap, repeat_enable;
uniform float rows = 7.0;
uniform float module = 416.0;    // longueur d'une répétition de la bande sur le dessus
uniform float height = 56.0;     // hauteur du bord
uniform float use_strips = 0.0;
uniform vec4 side_color : source_color = vec4(0.415, 0.27, 0.157, 1.0);

varying float row;
varying float up;

void vertex() {
	row = floor(COLOR.r * 16.0 + 0.5);
	up = NORMAL.y;
}

void fragment() {
	vec3 c = side_color.rgb;
	if (use_strips > 0.5) {
		if (up > 0.9) {
			c = texture(strips, vec2(fract(UV.x / module), (row + 0.03 + 0.94 * UV.y) / rows)).rgb;
		} else if (abs(up) < 0.1) {
			float mod_f = height * 1024.0 / 192.0;
			c = texture(strips, vec2(fract(UV.x / mod_f), (row + 0.03 + 0.94 * UV.y) / rows)).rgb * 0.82;
		}
	}
	ALBEDO = c;
	ROUGHNESS = 0.55;
}
