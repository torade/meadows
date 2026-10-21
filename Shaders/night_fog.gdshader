shader_type canvas_item;
render_mode unshaded;

uniform float elapsed = 0.0;
uniform vec4 fog_color : source_color = vec4(0.48, 0.60, 0.74, 0.13);
uniform vec2 lantern_position = vec2(0.0);
varying vec2 world_position;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0)), u.x), u.y);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec2 p = floor(world_position / 2.0) * 2.0;
	vec2 drift = vec2(elapsed * 0.075, elapsed * -0.025);
	float density = noise(p * 0.011 + drift) * 0.7 + noise(p * 0.025 - drift * 0.6) * 0.3;
	float lantern_clearance = mix(0.25, 1.0, smoothstep(30.0, 140.0, distance(p, lantern_position)));
	COLOR = vec4(fog_color.rgb, smoothstep(0.20, 0.85, density) * fog_color.a * lantern_clearance);
}
