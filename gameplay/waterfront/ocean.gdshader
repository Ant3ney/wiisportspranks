shader_type spatial;

varying vec2 sea_position;

void vertex() {
	sea_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = sea_position;
	float shallow = 1.0 - smoothstep(2.0, 170.0, p.y);
	float harbor = (1.0 - smoothstep(650.0, 790.0, p.x)) * (1.0 - smoothstep(195.0, 380.0, p.y));
	vec3 deep_blue = vec3(0.047, 0.265, 0.426);
	vec3 coastal_blue = vec3(0.056, 0.45, 0.58);
	vec3 shallows = vec3(0.16, 0.57, 0.56);
	float crest = dot(p, vec2(0.12, 0.35)) + TIME * 0.76 + 0.75 * sin(p.x * 0.084 + p.y * 0.077);
	float wave = sin(crest);
	float fine = sin(dot(p, vec2(-0.46, 0.17)) + TIME * 0.98 + wave * 0.38);
	float broad = sin(dot(p, vec2(-0.034, 0.074)) - TIME * 0.50);
	float highlights = smoothstep(0.88, 1.0, wave) * (0.55 + 0.24 * fine + 0.21 * broad);
	float wave_loss = min(0.65, fwidth(crest) * 0.50);
	float cliff_foam = (1.0 - smoothstep(1.5, 3.7, p.y + wave * 0.46)) * 0.24;
	vec3 base = mix(deep_blue, coastal_blue, max(harbor * 0.60, shallow * 0.64));
	base = mix(base, shallows, shallow * 0.60);
	ALBEDO = mix(base + 0.019 * broad, vec3(0.67, 0.88, 0.88), highlights * 0.18 * (1.0-wave_loss) + cliff_foam);
	ROUGHNESS = 0.58;
	SPECULAR = 0.37;
	NORMAL_MAP = vec3(0.5 + 0.06 * wave, 0.5 + 0.08 * fine, 1.0);
	NORMAL_MAP_DEPTH = 0.28;
}
