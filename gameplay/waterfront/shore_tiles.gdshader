shader_type spatial;

uniform bool wood = false;
varying vec2 shore_position;

void vertex() {
	shore_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 unit = wood ? vec2(3.45, 0.27) : vec2(0.93, 0.93);
	vec2 tile = shore_position / unit;
	tile.x += 0.5 * mod(floor(tile.y), 2.0);
	vec2 cell = floor(tile);
	vec2 edge = 0.5 - abs(fract(tile) - 0.5);
	float seam = smoothstep(0.007, 0.020 + min(fwidth(tile.y), 0.08), min(edge.x, edge.y));
	float grain = fract(sin(dot(cell, vec2(33.4, 151.9))) * 43758.54);
	vec3 stone = mix(vec3(0.60, 0.49, 0.40), vec3(0.80, 0.70, 0.56), grain);
	vec3 decking = mix(vec3(0.43, 0.29, 0.19), vec3(0.69, 0.50, 0.32), grain);
	vec3 finish = wood ? decking : stone;
	ALBEDO = mix(finish * 0.74, finish, seam);
	ROUGHNESS = 0.94;
}
