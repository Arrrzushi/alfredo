#version 460 core
#include <flutter/runtime_effect.glsl>
precision highp float;

// Steam over the hot dishes, looking down into it.

uniform float uRadius;
uniform float uTime;
uniform vec4 uHot0;   // x, y, radius, heat
uniform vec4 uHot1;
uniform vec4 uHot2;
uniform vec4 uHot3;
uniform vec4 uHot4;
uniform vec4 uHot5;
uniform vec4 uHot6;

out vec4 fragColor;

float hash2(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise2(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x),
             mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
  float s = 0.5 * noise2(p);
  p = mat2(1.6, 1.2, -1.2, 1.6) * p;
  s += 0.25 * noise2(p);
  p = mat2(1.6, 1.2, -1.2, 1.6) * p;
  s += 0.125 * noise2(p);
  return s / 0.875;
}

float over(vec2 p, vec4 hot) {
  vec2 d = p - hot.xy - vec2(0.05, -0.16) * hot.z / 0.24;
  return hot.w * (1.0 - smoothstep(hot.z * 0.25, hot.z * 1.75, length(d * vec2(1.1, 0.82))));
}

void main() {
  vec2 p = FlutterFragCoord().xy / uRadius;
  float heat = over(p, uHot0) + over(p, uHot1) + over(p, uHot2) + over(p, uHot3)
             + over(p, uHot4) + over(p, uHot5) + over(p, uHot6);
  if (heat < 0.004) { fragColor = vec4(0.0); return; }
  heat = min(heat, 1.25);

  float t = uTime;
  vec2 q = p * vec2(3.3, 2.1) + vec2(0.03 * t, 0.30 * t);
  vec2 curl = vec2(fbm(q + vec2(0.0, 0.16 * t)), fbm(q + vec2(5.2, 0.11 * t + 1.3))) - 0.5;
  float wisp = fbm(q + curl * 2.3);
  float thread = 1.0 - abs(2.0 * fbm(q * 1.3 + curl * 3.1 + 11.0) - 1.0);
  float a = smoothstep(0.42, 0.80, wisp) * 0.75 + smoothstep(0.80, 1.0, thread) * 0.35;
  a *= heat * 0.80;
  a = clamp(a, 0.0, 0.86);
  fragColor = vec4(vec3(0.985, 0.995, 1.0) * a, a);
}
