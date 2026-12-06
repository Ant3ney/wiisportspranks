shader_type sky;

float hash_cell(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise_value(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash_cell(i), hash_cell(i + vec2(1, 0)), u.x),
		mix(hash_cell(i + vec2(0, 1)), hash_cell(i + vec2(1, 1)), u.x), u.y);
}

void sky() {
	float elevation = max(0.0, EYEDIR.y);
	vec3 horizon = vec3(0.62, 0.82, 0.94);
	vec3 zenith = vec3(0.095, 0.52, 0.91);
	vec3 blue = mix(horizon, zenith, smoothstep(0.0, 0.65, elevation));
	vec2 uv = EYEDIR.xz / (elevation + 0.16) * 2.65;
	float cloud_base = noise_value(uv * 0.74) * 0.66 + noise_value(uv * 1.60 + 8.0) * 0.24;
	cloud_base += noise_value(uv * 3.8 - 7.0) * 0.10;
	float clouds = smoothstep(0.59, 0.72, cloud_base) * smoothstep(0.038, 0.18, elevation);
	vec3 cloud_color = mix(vec3(0.70, 0.85, 0.95), vec3(1.0, 0.98, 0.93),
		smoothstep(0.64, 0.88, cloud_base));
	COLOR = mix(blue, cloud_color, clouds);
}
