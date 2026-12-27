shader_type canvas_item;
// A tunnel whose walls are sheet music, seen from inside. Through a round hole around the ship the arena is
// still there, and the smaller the hole gets the more of it is sucked into the ship.

const float STAVES = 6.0;
const float TWIST = 0.07;

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform vec2 resolution = vec2(1920.0, 1080.0);
// Where the ship is, in pixels.
uniform vec2 center = vec2(960.0, 540.0);
// Radius of the hole, in heights of the screen, and how far it is open, from 0 to 1.
uniform float edge = 2.0;
uniform float hole = 1.0;
// Where the tunnel leads, from the middle of the screen, in heights of the screen.
uniform vec2 bend = vec2(0.0);
// How far the flight has come, and how fast it is, in bars.
uniform float travel = 0.0;
uniform float speed = 0.0;
uniform vec4 tint : source_color = vec4(0.42, 0.36, 1.0, 1.0);
// A ring of light that runs along the walls, from far away toward the eye.
uniform vec4 pulse_color : source_color = vec4(1.0);
uniform float pulse_radius = 9.0;

float hash(vec2 cell) {
	return fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
}

vec3 rainbow(float hue) {
	return 0.55 + 0.45 * cos(TAU * (hue + vec3(0.0, 0.67, 0.33)));
}

vec3 get_tunnel(vec2 from_middle) {
	// The far end leans to where it leads, the near walls stay.
	vec2 p = from_middle - bend * exp(-length(from_middle) * 2.2);
	float r = max(length(p), 0.001);
	float depth = travel - 0.4 / r;
	float turn = (atan(p.y, p.x) / TAU + 0.5 + depth * TWIST) * STAVES;
	// Across a staff the five lines are at -2 to 2, and the rest is the gap to the next one.
	float y = (fract(turn) - 0.5) * 9.0;
	// One pixel, measured across the staff and along the tunnel.
	float pixel_y = 9.0 * STAVES / (TAU * r * resolution.y);
	float pixel_x = 0.4 / (r * r * resolution.y);

	float line = 1.0 - smoothstep(0.05, 0.05 + pixel_y * 1.5, abs(y - clamp(round(y), -2.0, 2.0)));
	float bar = 1.0 - smoothstep(0.012, 0.012 + pixel_x * 1.5, abs(fract(depth) - 0.5));
	bar *= step(abs(y), 2.05);

	// Three places for a note in every bar, and two of three are taken. Speed draws them out into streaks.
	float column = depth * 3.0;
	vec2 cell = vec2(mod(floor(turn), STAVES), floor(column));
	float place = floor(hash(cell) * 5.0) - 2.0;
	float fast = clamp(speed / 14.0, 0.0, 1.0);
	vec2 to_note = vec2((fract(column) - 0.5) / mix(0.28, 0.5, fast), (y - place) / mix(0.62, 0.3, fast));
	float note = (1.0 - smoothstep(0.8, 1.0, length(to_note))) * step(hash(cell + 7.0), 0.66);

	// Far away everything melts into one light, which grows with the speed.
	float near = smoothstep(0.05, 0.4, r);
	vec3 color = tint.rgb * 0.1;
	color += max(line, bar) * tint.rgb * near;
	color = mix(color, rainbow(hash(cell + 3.0)), note * near);
	color += mix(tint.rgb, vec3(1.0), 0.35) * exp(-r * mix(9.0, 5.0, fast)) * 0.65;
	float ring = (r - pulse_radius) / (0.05 + pulse_radius * 0.12);
	color += pulse_color.rgb * exp(-ring * ring) * (0.35 + max(line, bar));
	return color;
}

void fragment() {
	vec2 from_ship = (UV * resolution - center) / resolution.y;
	float d = length(from_ship);
	vec3 color;
	if (d < edge) {
		float pull = 1.0 - hole;
		float angle = pull * 5.0 * exp(-d * 2.5);
		vec2 source = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle))) * from_ship * (1.0 + pull * pull * 2.5);
		color = textureLod(screen, center / resolution + source * resolution.y / resolution, 0.0).rgb;
	} else {
		color = get_tunnel((UV - 0.5) * resolution / resolution.y);
	}
	// The rim of the hole glows while it moves.
	color += mix(tint.rgb, vec3(1.0), 0.6) * exp(-abs(d - edge) * 45.0) * 0.8 * step(0.001, hole);
	COLOR = vec4(color, 1.0);
}
