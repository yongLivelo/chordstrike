shader_type canvas_item;
// The floor is a sheet of music: staves of five lines cut by bar lines, bent by every impact.

const int MAX_RIPPLES = 16;
const float RIPPLE_SPEED = 950.0;
const float STAFF_PERIOD = 400.0;
const float LINE_GAP = 44.0;
const float BAR_PERIOD = 480.0;

uniform vec2 half_size = vec2(1600.0, 1000.0);
uniform vec4 ground_color : source_color = vec4(0.13, 0.1, 0.27, 1.0);
uniform vec4 line_color : source_color = vec4(0.42, 0.36, 1.0, 1.0);
uniform vec4 wall_color : source_color = vec4(0.75, 0.6, 1.0, 1.0);
// xy: centre, z: seconds since it started, w: strength
uniform vec4 ripples[MAX_RIPPLES];
uniform vec4 ripple_colors[MAX_RIPPLES] : source_color;
uniform float beat = 0.0;
// 0 on the lowest graphics level
uniform int ripple_count = 16;

varying vec2 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy;
}

float stroke(float distance_to_line, float width) {
	return 1.0 - smoothstep(width - 0.75, width + 0.75, distance_to_line);
}

void fragment() {
	vec2 shift = vec2(0.0);
	vec3 glow = vec3(0.0);
	for (int i = 0; i < ripple_count; i++) {
		float strength = ripples[i].w;
		if (strength <= 0.0) {
			continue;
		}
		vec2 offset = world - ripples[i].xy;
		float reach = length(offset);
		float age = ripples[i].z;
		float from_front = (reach - age * RIPPLE_SPEED) / 85.0;
		float ring = exp(-from_front * from_front) * strength * exp(-age * 3.2);
		shift += offset / max(reach, 1.0) * ring;
		glow += ripple_colors[i].rgb * ring;
	}

	// Impacts on the same spot add up, but only so far, or the lines would tie themselves in knots.
	vec2 bent = world - shift / max(length(shift), 1.0) * 55.0;
	glow = min(glow, vec3(1.0));

	float y = mod(bent.y + STAFF_PERIOD * 0.5, STAFF_PERIOD) - STAFF_PERIOD * 0.5;
	float line_y = clamp(round(y / LINE_GAP), -2.0, 2.0) * LINE_GAP;
	float staff = stroke(abs(y - line_y), 1.6);
	float x = mod(bent.x + BAR_PERIOD * 0.5, BAR_PERIOD) - BAR_PERIOD * 0.5;
	float bar = stroke(abs(x), 1.6) * step(abs(y), LINE_GAP * 2.0 + 1.6);
	float lines = max(staff, bar);

	vec2 to_wall = half_size - abs(world);
	float inside = step(0.0, min(to_wall.x, to_wall.y));
	// Distance to the wall itself, not to the endless lines through its sides.
	float wall_distance = length(max(-to_wall, 0.0)) + min(max(-to_wall.x, -to_wall.y), 0.0);
	float wall = stroke(abs(wall_distance), 4.0);
	float haze = exp(-max(-wall_distance, 0.0) / 60.0) * inside * 0.25;

	vec3 color = ground_color.rgb + glow * 0.12;
	color += lines * (line_color.rgb * (0.55 + 0.3 * beat) + glow * 1.6);
	color += haze * line_color.rgb;
	color *= inside;
	color += wall * wall_color.rgb;
	COLOR = vec4(color, 1.0);
}
