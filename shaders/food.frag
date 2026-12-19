#version 460 core
#include <flutter/runtime_effect.glsl>
precision highp float;

// The soft part of each dish: gravies, curd, halwa and roti.
// Painted once into an image, solids are drawn over it on the canvas.

uniform float uRadius;
uniform float uKind;    // 0 gravy, 1 curd, 2 halwa, 3 roti, 4 baked, 5 melted cheese, 6 broth, 7 seared meat
uniform float uSeed;
uniform vec3 uLow;
uniform vec3 uHigh;
uniform vec3 uOil;
uniform float uOilAmount;
uniform float uGloss;
uniform float uEdge;    // 0 fills a bowl, 1 lies on a plate with an edge of its own, 2 fills a square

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
  float a = 0.5;
  float s = 0.0;
  for (int i = 0; i < 5; i++) {
    s += a * noise2(p);
    p = mat2(1.6, 1.2, -1.2, 1.6) * p + 3.1;
    a *= 0.5;
  }
  return s;
}

// Round droplets of fat floating on top. x: cover, y: distance to the edge.
vec2 drops(vec2 p, float amount) {
  vec2 cell = floor(p);
  float cover = 0.0;
  float rim = 0.0;
  for (int y = -1; y <= 1; y++) {
    for (int x = -1; x <= 1; x++) {
      vec2 c = cell + vec2(float(x), float(y));
      float h = hash2(c + uSeed);
      if (h > amount) continue;
      vec2 at = c + 0.5 + 0.55 * (vec2(hash2(c + 7.3), hash2(c + 19.7)) - 0.5);
      float size = 0.14 + 0.30 * hash2(c + 31.9);
      float d = length(p - at) - size;
      cover = max(cover, 1.0 - smoothstep(-0.03, 0.02, d));
      rim = max(rim, (1.0 - smoothstep(0.0, 0.075, abs(d + 0.03))));
    }
  }
  return vec2(cover, rim);
}

float heightAt(vec2 p) {
  vec2 q = p + uSeed * 3.7;
  // Turned so the noise grid never lines up with the screen.
  vec2 a = mat2(0.80, 0.60, -0.60, 0.80) * q;
  vec2 b = mat2(0.38, 0.92, -0.92, 0.38) * q;
  if (uKind < 0.5) return 0.80 * fbm(a * 2.6) + 0.16 * fbm(b * 9.0);
  if (uKind < 1.5) return 0.9 * fbm(a * 1.7 + 0.9 * fbm(b * 1.5)) + 0.05 * noise2(b * 11.0);
  if (uKind < 2.5) return 0.75 * fbm(a * 3.4) + 0.30 * fbm(b * 12.0) + 0.16 * noise2(a * 31.0) + 0.10 * noise2(b * 53.0);
  if (uKind < 3.5) return 0.55 * fbm(q * 4.0) + 0.20 * fbm(q * 18.0);
  if (uKind < 4.5) return 0.50 * fbm(a * 2.2) + 0.12 * fbm(b * 16.0) + 0.05 * noise2(a * 47.0);
  if (uKind < 5.5) return 0.95 * fbm(a * 2.8 + 0.7 * fbm(b * 2.0)) + 0.06 * fbm(b * 14.0);
  if (uKind < 6.5) return 0.55 * fbm(a * 1.6) + 0.05 * fbm(b * 5.0);
  vec2 f = mat2(0.92, 0.38, -0.38, 0.92) * q;
  return 0.60 * fbm(f * vec2(3.0, 9.0)) + 0.26 * fbm(b * 15.0) + 0.10 * noise2(a * 44.0);
}

void main() {
  vec2 p = FlutterFragCoord().xy / uRadius;
  float r = length(p);
  float px = 1.0 / uRadius;

  float edge = 1.0;
  bool own = (uKind > 2.5 && uKind < 3.5) || uEdge > 0.5;
  if (uEdge > 1.5) { r = max(abs(p.x), abs(p.y)); own = false; }
  if (own) {
    float a = atan(p.y, p.x);
    edge = 0.965 + 0.020 * sin(a * 2.0 + uSeed * 4.0) + 0.014 * sin(a * 3.0 - uSeed * 7.0)
         + 0.007 * sin(a * 7.0 + uSeed * 2.0);
  }
  if (r > edge + px) { fragColor = vec4(0.0); return; }

  float e = 0.012;
  float h = heightAt(p);
  float hx = heightAt(p + vec2(e, 0.0)) - h;
  float hy = heightAt(p + vec2(0.0, e)) - h;
  float bump = uKind < 0.5 ? 0.115 : uKind < 1.5 ? 0.15 : uKind < 2.5 ? 0.13 : uKind < 3.5 ? 0.10 : uKind < 4.5 ? 0.055 : uKind < 5.5 ? 0.13 : uKind < 6.5 ? 0.05 : 0.16;
  vec3 n = normalize(vec3(-vec2(hx, hy) / e * bump, 1.0));
  // A liquid climbs a little where it meets the bowl.
  vec2 away = p / max(length(p), 0.001);
  bool runny = uKind < 1.5 || (uKind > 4.5 && uKind < 6.5);
  if (!own && runny) n = normalize(n - vec3(away * 0.9 * smoothstep(0.93, 1.0, r), 0.0));
  // On a plate the edge rounds off instead.
  if (own) n = normalize(n + vec3(away * (runny ? 1.5 : 1.1) * smoothstep(runny ? 0.90 : 0.86, 0.99, r / edge), 0.0));
  // Buns and cakes are domes.
  if (uKind > 3.5 && uKind < 4.5) n = normalize(n + vec3(p * (0.35 + 0.75 * smoothstep(0.55, 1.0, r / edge)), 0.0));

  vec3 l = normalize(vec3(-0.55, -0.78, 0.95));
  float lit = clamp(dot(n, l), 0.0, 1.0) / 0.66;
  vec3 col = mix(uLow, uHigh, smoothstep(0.25, 0.80, h));

  if (uKind < 0.5) {
    // Lentils, seeds and spice showing through.
    float grit = noise2(p * 34.0 + uSeed * 11.0);
    col = mix(col, uHigh * 1.10, 0.35 * smoothstep(0.62, 0.85, grit));
    col = mix(col, uLow * 0.62, 0.40 * smoothstep(0.70, 0.92, noise2(p * 27.0 + 50.0)));
    float pool = smoothstep(0.50, 0.66, fbm(p * 2.1 + uSeed * 5.0 + 8.0));
    col = mix(col, uOil, uOilAmount * 0.75 * pool);
    vec2 d = drops(p * 6.5 + uSeed, uOilAmount * 0.75);
    vec2 d2 = drops(p * 12.0 + uSeed + 20.0, uOilAmount * 0.6);
    col = mix(col, uOil * 1.05, 0.55 * max(d.x, d2.x));
    col = mix(col, uOil * 1.45 + 0.08, 0.40 * max(d.y, d2.y * 0.8));
  } else if (uKind > 6.5) {
    // Browned fibres, dark where the pan touched.
    float char_ = fbm(p * 3.2 + uSeed * 7.0);
    col = mix(col, uOil, uOilAmount * smoothstep(0.46, 0.70, char_));
    col = mix(col, uHigh * 1.15, 0.30 * smoothstep(0.66, 0.86, noise2(p * vec2(12.0, 30.0) + uSeed)));
  } else if (uKind > 5.5) {
    // Clear stock: darker where it is deep, with round eyes of fat.
    col = mix(uHigh, uLow, 0.35 + 0.55 * fbm(p * 1.3 + uSeed * 2.0));
    vec2 d = drops(p * 5.0 + uSeed, uOilAmount * 0.8);
    vec2 d2 = drops(p * 10.0 + uSeed + 20.0, uOilAmount * 0.7);
    col = mix(col, uOil, 0.42 * max(d.x, d2.x));
    col = mix(col, uOil * 1.35 + 0.12, 0.60 * max(d.y, d2.y * 0.8));
  } else if (uKind > 4.5) {
    // Cheese that bubbled: pale pools, gold, brown blisters.
    float blister = noise2(p * 5.2 + uSeed * 13.0) * 0.68 + noise2(p * 11.0 + uSeed * 3.0) * 0.36;
    col = mix(col, uHigh * 1.08 + 0.02, 0.40 * smoothstep(0.50, 0.75, fbm(p * 4.0 + 30.0)));
    col = mix(col, uOil, uOilAmount * 0.75 * smoothstep(0.60, 0.74, blister));
    col = mix(col, uOil * 0.45, uOilAmount * 0.80 * smoothstep(0.75, 0.88, blister));
  } else if (uKind > 3.5) {
    // Baked: gold on top, paler towards the rim where the heat came last.
    float tan_ = 1.0 - smoothstep(0.35, 1.02, r / edge + 0.25 * (fbm(p * 2.4 + uSeed) - 0.5));
    col = mix(uLow, uHigh, 0.55 * h + 0.25);
    col = mix(col, uOil, uOilAmount * (0.35 + 0.65 * tan_));
    col = mix(col, uOil * 0.62, uOilAmount * 0.45 * smoothstep(0.62, 0.85, noise2(p * 7.0 + uSeed * 5.0)));
  } else if (uKind > 2.5) {
    // Flour, soft brown patches and the dark blisters from the open flame.
    float warm = fbm(p * 2.7 + uSeed * 9.0);
    col = mix(col, vec3(0.76, 0.52, 0.28), 0.55 * smoothstep(0.50, 0.70, warm));
    vec2 w = p + 0.06 * (vec2(fbm(p * 7.0 + uSeed), fbm(p * 7.0 + 9.0 + uSeed)) - 0.5);
    float spots = noise2(w * 6.2 + uSeed * 13.0) * 0.72 + noise2(w * 13.0 + uSeed * 3.0) * 0.34;
    col = mix(col, vec3(0.62, 0.36, 0.17), 0.75 * smoothstep(0.66, 0.78, spots));
    col = mix(col, vec3(0.25, 0.13, 0.07), 0.88 * smoothstep(0.76, 0.87, spots));
    col = mix(col, vec3(0.97, 0.91, 0.80), 0.35 * smoothstep(0.70, 0.95, noise2(p * 23.0 + 3.0)));
    col *= 1.0 - 0.18 * smoothstep(0.90, 1.0, r / edge);
  }

  col *= 0.50 + 0.52 * lit;

  vec3 half_ = normalize(l + vec3(0.0, 0.0, 1.0));
  float s = max(dot(n, half_), 0.0);
  float sheen = pow(s, 90.0) * 0.55 + pow(s, 16.0) * 0.10;
  // Break the shine up so it reads as wet, not as plastic.
  sheen *= 0.35 + 1.1 * smoothstep(0.35, 0.65, fbm(p * 5.0 + uSeed * 2.0));
  col += uGloss * sheen * vec3(1.0, 0.99, 0.95);

  if (uEdge < 0.5 && uKind < 6.5 && (uKind < 2.5 || uKind > 4.5)) {
    float lip = smoothstep(0.80, 1.0, r);
    float near = dot(p, vec2(-0.55, -0.78));
    col *= 1.0 - 0.42 * lip * smoothstep(-0.5, 0.9, near) - 0.10 * lip;
  }

  float cover = 1.0 - smoothstep(edge - px, edge + px, r);
  col = clamp(col, 0.0, 1.0);
  fragColor = vec4(col * cover, cover);
}
