#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

uniform vec2 uSize;
uniform float uTime;

out vec4 fragColor;

const vec3 LOW = vec3(0.024, 0.204, 0.541);
const vec3 MID = vec3(0.094, 0.439, 0.886);
const vec3 HIGH = vec3(0.463, 0.784, 1.0);

float net(vec2 at, float t, float scale, float seed) {
  vec2 p = at * vec2(scale, scale * 1.35) - 250.0 + vec2(seed, seed * 0.7);
  vec2 q = p;
  float c = 1.0;
  for (int n = 0; n < 5; n++) {
    float k = t * (1.0 - 3.5 / float(n + 1));
    q = p + vec2(cos(k - q.x) + sin(k + q.y), sin(k - q.y) + cos(k + q.x));
    c += 1.0 / length(vec2(p.x * 0.005 / sin(q.x + k), p.y * 0.005 / cos(q.y + k)));
  }
  return clamp(pow(abs(1.17 - pow(c / 5.0, 1.4)), 8.0), 0.0, 1.0);
}

void main() {
  vec2 px = FlutterFragCoord().xy;
  vec2 at = (px - vec2(uSize.x * 0.5, 120.0)) / 520.0;
  float v = px.y / uSize.y - 0.5;
  float depth = clamp(0.5 - v * 0.62 + 0.16 * sin(at.x * 1.7 + uTime * 0.22) +
      0.1 * cos(at.x * 2.6 - at.y * 2.0 - uTime * 0.17), 0.0, 1.0);
  vec3 water = LOW + (MID - LOW) * clamp(depth * 1.7, 0.0, 1.0) +
      (HIGH - MID) * pow(clamp(depth * 1.9 - 0.95, 0.0, 1.0), 1.5);
  float bright = 0.62 * net(at, uTime * 0.55, 5.2, 11.3) +
      0.38 * net(at, uTime * 0.42 + 9.0, 3.1, 27.1);
  water += bright * vec3(0.588, 0.784, 0.922) * (0.42 + 0.5 * depth);
  float calm = max(0.7, smoothstep(0.0, 170.0, px.y));
  water = min(water * mix(vec3(0.72, 0.84, 0.97), vec3(0.36, 0.48, 0.70), calm), 1.0);
  fragColor = vec4(water, 1.0);
}
