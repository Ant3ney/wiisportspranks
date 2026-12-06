shader_type canvas_item;
render_mode unshaded;

uniform float hurt = 0.0;
uniform float hit_side = 0.0;

void fragment() {
	vec2 from_center = UV - vec2(0.5);
	float vignette = smoothstep(0.21, 0.66, length(from_center * vec2(1.1, 1.0)));
	float side = 0.5 + from_center.x * hit_side;
	float alpha = hurt * (0.10 + vignette * (0.54 + 0.25 * side));
	vec3 red = mix(vec3(0.83, 0.03, 0.04), vec3(0.42, 0.008, 0.018), vignette);
	COLOR = vec4(red, alpha);
}
