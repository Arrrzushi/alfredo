#version 460 core
#include <flutter/runtime_effect.glsl>
precision highp float;

// A small steel bowl from above: rolled lip, steep wall, pressed floor.
// uLevel is how far up the wall the food stands, 0 is empty.

uniform float uRadius;
uniform vec2 uLight;
uniform float uLevel;
uniform vec3 uFood;    // colour the food throws back onto the wall
uniform float uTurn;   // so no two bowls share the same scratches

out vec4 fragColor;

float hash(float n) { return fract(sin(n * 91.345) * 47453.5453); }
float noise1(float x) {
  float i = floor(x);
  float f = fract(x);
  return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f));
}

float slope(float r) {
  float s = 0.10 * r;
  s += 0.5 * (smoothstep(0.36, 0.375, r) - smoothstep(0.375, 0.39, r));
  s -= 0.5 * (smoothstep(0.39, 0.405, r) - smoothstep(0.405, 0.42, r));
  s += 2.3 * smoothstep(0.54, 0.74, r) * (1.0 - smoothstep(0.885, 0.91, r));
  float x = (r - 0.952) / 0.047;
  float roll = -x / sqrt(max(1.0 - x * x, 0.05));
  return mix(s, roll, smoothstep(0.895, 0.912, r));
}

float streak(vec3 l, vec3 n, vec3 t, vec3 b, float along, float across) {
  vec3 h = normalize(l + vec3(0.0, 0.0, 1.0));
  float ht = dot(h, t) / along;
  float hb = dot(h, b) / across;
  return exp(-2.0 * (ht * ht + hb * hb) / (1.0 + max(dot(h, n), 0.0)));
}

void main() {
  vec2 p = FlutterFragCoord().xy / uRadius;
  float r = length(p);
  float px = 1.0 / uRadius;
  if (r > 1.0 + px) { fragColor = vec4(0.0); return; }

  vec2 dir = r > 0.0001 ? p / r : vec2(1.0, 0.0);
  vec3 n = normalize(vec3(-dir * slope(r), 1.0));
  float ring = r * uRadius + uTurn * 57.0;
  float groove = noise1(ring * 0.7) - 0.5;
  float wob = groove * 0.10 + (noise1(r * 14.0 + uTurn * 9.0) - 0.5) * 0.10;
  vec3 t = vec3(vec2(-dir.y, dir.x) + dir * wob, 0.0);
  t = normalize(t - n * dot(n, t));
  vec3 b = cross(n, t);

  vec2 lean = uLight * 0.75;
  vec3 window = normalize(vec3(vec2(-0.62, -0.95) + lean, 0.75));
  vec3 door = normalize(vec3(vec2(1.05, -0.28) + lean * 0.8, 0.8));

  vec3 ref = reflect(vec3(0.0, 0.0, -1.0), n);
  float sky = 0.5 + 0.5 * dot(ref, window);
  float body = mix(0.24, 0.80, smoothstep(0.20, 1.0, sky)) + groove * 0.05;

  float key = streak(window, n, t, b, 0.11, 0.75);
  float side = streak(door, n, t, b, 0.08, 0.7);
  float lum = body + 0.50 * key + 0.22 * side;

  // Inside of a bowl: the lip near the window throws its shade down the wall.
  float inside = 1.0 - smoothstep(0.885, 0.905, r);
  float towards = dot(dir, normalize(window.xy));
  lum *= 1.0 - inside * 0.45 * smoothstep(-0.1, 1.0, towards) * smoothstep(0.35, 0.9, r);
  lum *= 1.0 - inside * 0.30 * smoothstep(0.80, 0.90, r);
  lum *= 1.0 - 0.25 * (1.0 - smoothstep(0.0, 0.05, abs(r - 0.60))) * inside;

  vec3 dark = vec3(0.190, 0.228, 0.256);
  vec3 mid = vec3(0.650, 0.700, 0.728);
  vec3 lit = vec3(0.995, 1.0, 1.0);
  vec3 col = lum < 0.6 ? mix(dark, mid, lum / 0.6) : mix(mid, lit, (lum - 0.6) / 0.4);
  col = mix(col, lit, smoothstep(0.9, 1.3, lum));

  // The wall just above the food picks up its colour.
  float edge = mix(0.56, 0.885, uLevel);
  float glow = inside * smoothstep(0.0, 0.05, uLevel) * (1.0 - smoothstep(edge, edge + 0.20, r));
  col = mix(col, col * 0.35 + uFood * (0.35 + 0.65 * lum), 0.62 * glow);

  float cover = 1.0 - smoothstep(1.0 - 1.5 * px, 1.0 + 0.5 * px, r);
  col = clamp(col, 0.0, 1.0);
  fragColor = vec4(col * cover, cover);
}
