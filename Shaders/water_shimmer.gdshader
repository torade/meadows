shader_type canvas_item;

// Color-only world-space ripples preserve pixel-art edges and atlas UVs.
uniform float elapsed = 0.0;
uniform float strength : hint_range(0.0, 0.3) = 0.10;
varying vec2 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

void fragment() {
	vec4 base = COLOR;
	vec2 p = floor(world_position);
	float wave = sin(p.y * 0.32 + sin(p.x * 0.045 + elapsed * 0.6) + elapsed * 1.6);
	float glint = smoothstep(0.85, 1.0, wave) * (0.5 + 0.5 * sin(p.x * 0.09 - elapsed));
	base.rgb = base.rgb * (1.0 + strength * wave) + vec3(0.12, 0.22, 0.25) * glint * strength;
	COLOR = base;
}
