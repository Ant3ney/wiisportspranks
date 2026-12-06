shader_type spatial;

uniform bool store_floor = false;
varying vec2 meters;

void vertex() {
	meters = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 tile = meters / 0.82;
	vec2 cell = floor(tile);
	vec2 edge = 0.5 - abs(fract(tile) - 0.5);
	float seams = smoothstep(0.005, 0.018, min(edge.x, edge.y));
	float grain = fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
	vec3 warm = vec3(0.62, 0.50, 0.44);
	vec3 sand = vec3(0.74, 0.65, 0.58);
	vec3 gray = vec3(0.54, 0.53, 0.52);
	vec3 tile_color = mix(warm, sand, step(0.48, grain));
	tile_color = mix(tile_color, gray, step(grain, 0.19));
	vec3 grout = vec3(0.58, 0.51, 0.47);
	if (store_floor) {
		float north = -meters.y;
		tile_color = vec3(0.83, 0.80, 0.72);
		if ((north >= 134.0 && north < 138.0) || (north >= 148.0 && north < 152.2)) {
			tile_color = vec3(0.73, 0.63, 0.52);
		} else if (meters.x > 162.5 && meters.x < 168.9 && north < 138.0) {
			tile_color = vec3(0.66, 0.75, 0.63);
		}
		tile_color *= 0.95 + 0.07 * grain;
		grout = tile_color * 0.85;
	}
	ALBEDO = mix(grout, tile_color, seams);
	ROUGHNESS = 0.95;
}
