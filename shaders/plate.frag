#version 460 core
#include <flutter/runtime_effect.glsl>
precision highp float;

// A spun stainless steel thali seen from straight above.
// Lathe brushing runs around the plate, so highlights stretch along the radius.

uniform float uRadius;   // outer radius in pixels
uniform vec2 uLight;     // where the window is, about -1..1
uniform float uWarm;     // 0 daylight, 1 lamp over the table
uniform vec4 uBowl0;     // x, y, radius in plate units, strength
uniform vec4 uBowl1;
uniform vec4 uBowl2;
uniform vec4 uBowl3;
uniform vec4 uBowl4;
uniform vec4 uBowl5;
uniform vec4 uBowl6;

out vec4 fragColor;

float hash(float n) { return fract(sin(n * 91.345) * 47453.5453); }
float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float noise1(float x) {
  float i = floor(x);
  float f = fract(x);
  return mix(hash(i), hash(i + 1.0), f * f * (3.0 - 2.0 * f));
}

float noise2(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x),
             mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Slope of the pressed sheet at distance r from the centre.
float slope(float r) {
  float s = 0.05 * r;
  // Two pressed rings where the base meets the wall.
  s += 0.55 * (smoothstep(0.766, 0.774, r) - smoothstep(0.774, 0.782, r));
  s -= 0.55 * (smoothstep(0.782, 0.790, r) - smoothstep(0.790, 0.798, r));
  // The wall climbs, then the edge is rolled over.
  s += 0.95 * smoothstep(0.835, 0.872, r) * (1.0 - smoothstep(0.925, 0.948, r));
  float x = (r - 0.972) / 0.027;
  float roll = -x / sqrt(max(1.0 - x * x, 0.06));
  return mix(s, roll * 0.9, smoothstep(0.943, 0.950, r));
}

float streak(vec3 l, vec3 n, vec3 t, vec3 b, float along, float across) {
  vec3 h = normalize(l + vec3(0.0, 0.0, 1.0));
  float ht = dot(h, t) / along;
  float hb = dot(h, b) / across;
  return exp(-2.0 * (ht * ht + hb * hb) / (1.0 + dot(h, n)));
}

float shadow(vec2 p, vec4 bowl, vec2 fall) {
  float near = length(p - bowl.xy) - bowl.z;
  float thrown = length(p - bowl.xy - fall * (0.55 + bowl.z)) - bowl.z;
  float contact = 0.50 * (1.0 - smoothstep(-0.01, 0.045, near));
  float soft = 0.42 * (1.0 - smoothstep(-0.05, 0.12, thrown));
  return 1.0 - bowl.w * max(contact, soft);
}

void main() {
  vec2 p = FlutterFragCoord().xy / uRadius;
  float r = length(p);
  float px = 1.0 / uRadius;
  if (r > 1.0 + px) { fragColor = vec4(0.0); return; }

  vec2 dir = r > 0.0001 ? p / r : vec2(1.0, 0.0);
  vec3 n = normalize(vec3(-dir * slope(r), 1.0));
  float angle = atan(p.y, p.x);

  // Each lathe groove catches the light at a slightly different angle.
  float ring = r * uRadius;
  float groove = noise1(ring * 0.55) * 0.6 + noise1(ring * 1.7 + 40.0) * 0.4 - 0.5;
  float scratch = noise2(vec2(ring * 0.9, angle * 5.0)) - 0.5;
  float wob = groove * 0.15 + (noise1(r * 22.0) - 0.5) * 0.07 + scratch * 0.04;
  vec2 tan2 = vec2(-dir.y, dir.x);
  vec3 t = normalize(vec3(tan2 + dir * wob, 0.0));
  t = normalize(t - n * dot(n, t));
  vec3 b = cross(n, t);

  vec2 lean = uLight * 0.75;
  vec3 window = normalize(vec3(vec2(-0.62, -0.95) + lean, 0.75));
  vec3 door = normalize(vec3(vec2(1.05, -0.28) + lean * 0.8, 0.8));
  vec3 bounce = normalize(vec3(vec2(0.15, 1.0) + lean * 0.5, 0.9));

  float face = smoothstep(0.80, 0.90, r);
  float key = streak(window, n, t, b, 0.105, 0.95);
  float keyWide = streak(window, n, t, b, 0.30, 1.2);
  float side = streak(door, n, t, b, 0.075, 0.9);
  float low = streak(bounce, n, t, b, 0.14, 0.9);

  // What the sheet reflects: bright ceiling by the window, darker room behind.
  vec3 ref = reflect(vec3(0.0, 0.0, -1.0), n);
  float sky = 0.5 + 0.5 * dot(normalize(ref + vec3(0.0, 0.0, 0.25)), window);
  float body = mix(0.36, 0.72, smoothstep(0.35, 1.0, sky));
  body += 0.035 * groove + 0.03 * scratch;

  float lum = body + 0.15 * keyWide + 0.42 * key + 0.17 * side + 0.11 * low;

  // The wall shades the base on the window side.
  float towards = dot(dir, normalize(window.xy));
  float base = 1.0 - smoothstep(0.825, 0.850, r);
  lum *= 1.0 - base * 0.30 * smoothstep(0.60, 0.845, r) * smoothstep(-0.2, 1.0, towards);
  lum *= 1.0 - 0.22 * (1.0 - smoothstep(0.0, 0.016, abs(r - 0.843)));

  vec2 fall = -normalize(window.xy) * 0.055;
  float shade = 1.0;
  shade *= shadow(p, uBowl0, fall);
  shade *= shadow(p, uBowl1, fall);
  shade *= shadow(p, uBowl2, fall);
  shade *= shadow(p, uBowl3, fall);
  shade *= shadow(p, uBowl4, fall);
  shade *= shadow(p, uBowl5, fall);
  shade *= shadow(p, uBowl6, fall);
  lum *= mix(shade, 1.0, 0.6 * face);

  // Cool in the shadows, clean white where it burns out.
  vec3 dark = vec3(0.255, 0.300, 0.330);
  vec3 mid = vec3(0.660, 0.708, 0.734);
  vec3 lit = vec3(0.992, 0.998, 1.0);
  vec3 col = lum < 0.6 ? mix(dark, mid, lum / 0.6) : mix(mid, lit, (lum - 0.6) / 0.4);
  col = mix(col, lit, smoothstep(0.9, 1.35, lum));
  col *= mix(vec3(1.0), vec3(1.045, 0.985, 0.87), uWarm);

  float cover = 1.0 - smoothstep(1.0 - px, 1.0 + px, r);
  col = clamp(col, 0.0, 1.0);
  fragColor = vec4(col * cover, cover);
}
