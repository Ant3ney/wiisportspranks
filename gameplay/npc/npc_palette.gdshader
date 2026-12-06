shader_type spatial;
render_mode specular_schlick_ggx;

uniform vec4 skin : source_color;
uniform vec4 hair : source_color;
uniform vec4 top : source_color;
uniform vec4 bottom : source_color;
uniform vec4 trim : source_color;
uniform vec4 shoe : source_color;
uniform vec4 ivory : source_color = vec4(0.98, 0.955, 0.92, 1.0);
uniform vec4 ink : source_color = vec4(0.086, 0.064, 0.093, 1.0);
uniform vec4 mouth : source_color = vec4(0.27, 0.115, 0.15, 1.0);
uniform vec4 tongue : source_color = vec4(0.80, 0.40, 0.43, 1.0);

void fragment() {
	vec3 palette;
	if (COLOR.r > 0.06 && COLOR.r < 0.8) {
		if (COLOR.g > 0.8) {
			palette = tongue.rgb;
		} else if (COLOR.b > 0.8) {
			palette = skin.rgb * vec3(0.84, 0.69, 0.66);
		} else {
			palette = mouth.rgb;
		}
	} else if (COLOR.r > 0.8) {
		if (COLOR.g > 0.8) {
			palette = COLOR.b > 0.8 ? ivory.rgb : bottom.rgb;
		} else {
			palette = COLOR.b > 0.8 ? trim.rgb : skin.rgb;
		}
	} else if (COLOR.g > 0.8) {
		palette = COLOR.b > 0.8 ? shoe.rgb : hair.rgb;
	} else {
		palette = COLOR.b > 0.8 ? top.rgb : ink.rgb;
	}
	ALBEDO = palette;
	ROUGHNESS = 0.81;
	SPECULAR = 0.22;
}
