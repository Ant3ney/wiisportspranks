shader_type canvas_item;
render_mode unshaded;

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float blur_lod = 0.0;
uniform vec2 pan_blur = vec2(0.0);
uniform float travel_blur = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 image = textureLod(screen_texture, uv, blur_lod).rgb;
	if (dot(pan_blur, pan_blur) > 0.00000009 || abs(travel_blur) > 0.0003) {
		vec2 motion = pan_blur + (uv - vec2(0.5)) * travel_blur;
		vec3 near_samples = textureLod(screen_texture, uv - motion * 0.36, blur_lod).rgb
			+ textureLod(screen_texture, uv + motion * 0.36, blur_lod).rgb;
		vec3 far_samples = textureLod(screen_texture, uv - motion * 0.76, blur_lod).rgb
			+ textureLod(screen_texture, uv + motion * 0.76, blur_lod).rgb;
		image = image * 0.36 + near_samples * 0.22 + far_samples * 0.10;
	}
	COLOR = vec4(image, 1.0);
}
