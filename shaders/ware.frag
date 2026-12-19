#version 460 core
#include <flutter/runtime_effect.glsl>
precision highp float;

// Everything food is served on that is not steel: porcelain, stoneware, enamel,
// a ramen bowl, cast iron, a bamboo steamer, a wooden board, a lacquer box and
// a tin tray. One window lights them all, from the upper left, like the thali.

uniform float uRadius;  // pixels per unit, round things end at 1
uniform vec2 uLight;    // where the window has moved to, about -1..1
uniform float uKind;    // 0 plate, 1 pasta bowl, 2 deep bowl, 3 enamel, 4 stoneware,
                        // 5 iron, 6 steamer, 7 board, 8 lacquer box, 9 tray
uniform vec3 uTone;     // glaze, wood or lacquer
uniform vec3 uEdge;     // rim line, outer glaze
uniform float uSeed;
uniform vec4 uSpot0;    // things lying on it: x, y, radius, strength
uniform vec4 uSpot1;
uniform vec4 uSpot2;
uniform vec4 uSpot3;
uniform vec4 uSpot4;
uniform vec4 uSpot5;
uniform vec4 uSpot6;

out vec4 fragColor;

float hash2(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

float noise2(vec2 p) {
  vec2 i = floor(p);
  vec2 f = fract(p);
  f = f * f * (3.0 - 2.0 * f);
  return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x),
             mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
  float s = 0.0;
  float a = 0.5;
  for (int i = 0; i < 4; i++) {
    s += a * noise2(p);
    p = mat2(1.6, 1.2, -1.2, 1.6) * p + 7.1;
    a *= 0.5;
  }
  return s;
}

float box(vec2 p, vec2 half_, float r) {
  vec2 q = abs(p) - half_ + r;
  return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

// A bump of slope between a and b, peaking in the middle.
float ramp(float a, float b, float x) {
  float t = clamp((x - a) / (b - a), 0.0, 1.0);
  return 6.75 * t * t * (1.0 - t);
}

// How steeply the profile climbs towards the rim at distance r.
float slope(float r) {
  float s = 0.0;
  float lip = 0.97;
  if (uKind < 0.5) {
    s = 0.46 * ramp(0.60, 0.74, r) + 0.12 * smoothstep(0.72, 0.78, r);
  } else if (uKind < 1.5) {
    s = 0.95 * ramp(0.40, 0.76, r) + 0.10 * smoothstep(0.74, 0.80, r);
  } else if (uKind < 2.5) {
    s = 1.9 * smoothstep(0.25, 0.80, r) * (1.0 - smoothstep(0.925, 0.945, r));
    lip = 0.955;
  } else if (uKind < 3.5) {
    s = 0.70 * ramp(0.70, 0.83, r) + 0.16 * smoothstep(0.82, 0.86, r);
  } else if (uKind < 4.5) {
    s = 0.05 * r + 0.95 * smoothstep(0.74, 0.90, r) * (1.0 - smoothstep(0.93, 0.96, r));
    lip = 0.955;
  } else if (uKind < 5.5) {
    s = 1.7 * smoothstep(0.80, 0.86, r) * (1.0 - smoothstep(0.91, 0.93, r));
    lip = 0.945;
  }
  float x = clamp((r - lip) / (1.0 - lip), -1.0, 1.0);
  float roll = -0.9 * smoothstep(0.0, 1.0, x) * 1.6;
  return s + roll;
}

float spot(vec2 p, vec4 s, vec2 fall) {
  float near = length(p - s.xy) - s.z;
  float thrown = length(p - s.xy - fall * (0.55 + s.z)) - s.z;
  float contact = 0.40 * (1.0 - smoothstep(-0.02, 0.05, near));
  float soft = 0.34 * (1.0 - smoothstep(-0.06, 0.13, thrown));
  return 1.0 - s.w * max(contact, soft);
}

// Long grain with the odd knot. x runs along the plank.
vec3 wood(vec2 p, vec3 tone) {
  vec2 q = p + vec2(uSeed, uSeed * 0.37);
  float bend = 0.10 * fbm(q * vec2(0.9, 1.6));
  float y = q.y + bend;
  float rings = fbm(vec2(q.x * 0.9, y * 9.0));
  float line = fbm(vec2(q.x * 2.5, y * 46.0));
  float pore = smoothstep(0.62, 0.80, noise2(vec2(q.x * 9.0, y * 150.0)));
  vec3 c = tone * (0.74 + 0.46 * rings);
  c = mix(c, tone * vec3(0.62, 0.50, 0.40), 0.38 * smoothstep(0.45, 0.80, line));
  return c * (1.0 - 0.26 * pore);
}

void main() {
  vec2 p = FlutterFragCoord().xy / uRadius;
  float r = length(p);
  float px = 1.0 / uRadius;
  float angle = atan(p.y, p.x);
  vec2 dir = r > 0.0001 ? p / r : vec2(1.0, 0.0);

  vec3 window = normalize(vec3(vec2(-0.62, -0.80) + uLight * 0.75, 0.95));
  vec3 n = vec3(0.0, 0.0, 1.0);
  vec3 col = uTone;
  float gloss = 0.0;     // how sharp the window shows
  float shine = 0.0;     // how much of it
  float cover = 0.0;
  float shade = 1.0;

  if (uKind < 5.5) {
    float edge = 1.0;
    // Hand-thrown pots are never quite round.
    if (uKind > 3.5 && uKind < 4.5) edge = 0.992 + 0.008 * sin(angle * 3.0 + uSeed);
    float q = r / edge;
    if (q > 1.0 + px) { fragColor = vec4(0.0); return; }
    cover = 1.0 - smoothstep(1.0 - px, 1.0 + px, q);
    n = normalize(vec3(-dir * slope(q), 1.0));
    gloss = 40.0;
    shine = 0.42;
    if (uKind < 1.5) {
      col = uTone;
      // A painted line just inside the rim.
      float line = smoothstep(px * 1.5, 0.0, abs(q - 0.945) - 0.006);
      col = mix(col, uEdge, line * 0.85);
    } else if (uKind < 2.5) {
      float out_ = smoothstep(0.928, 0.934, q);
      col = mix(uTone, uEdge, out_);
      // Brush rings inside.
      float ring = smoothstep(px * 1.5, 0.0, abs(q - 0.895) - 0.008) + 0.8 * smoothstep(px * 1.5, 0.0, abs(q - 0.868) - 0.003);
      col = mix(col, uEdge, ring * (0.75 + 0.25 * noise2(vec2(angle * 7.0, q * 60.0))));
      shine = 0.55;
    } else if (uKind < 3.5) {
      float worn = 0.004 * noise2(vec2(angle * 9.0, uSeed)) + 0.002 * noise2(vec2(angle * 41.0, 2.0));
      float rim = smoothstep(0.952 + worn, 0.956 + worn, q);
      col = mix(uTone, uEdge, rim);
      // A few chips down to the iron, always on the edge.
      float chip = smoothstep(0.80, 0.84, noise2(vec2(angle * 6.0 + uSeed, 3.0))) * smoothstep(0.972, 0.980, q + 0.01 * noise2(p * 40.0));
      col = mix(col, vec3(0.16, 0.13, 0.12), chip * 0.85);
      gloss = 70.0;
      shine = 0.50;
    } else if (uKind < 4.5) {
      // Glaze runs off the rim and pools in the well.
      float pool = fbm(p * 2.6 + uSeed);
      float thick = smoothstep(0.35, 0.95, 1.0 - q) * 0.4 + 0.5 * pool;
      col = mix(uTone * 1.22 + 0.03, uTone * 0.62, thick);
      float throw_ = 0.5 + 0.5 * sin(q * 95.0 + 3.0 * pool);
      col *= 0.965 + 0.05 * throw_;
      float broke = smoothstep(0.925, 0.985, q + 0.022 * (noise2(vec2(angle * 8.0, uSeed)) - 0.5));
      col = mix(col, uEdge, broke * 0.85);
      vec2 cell = floor(p * 46.0);
      float dot_ = step(0.955, hash2(cell + uSeed)) * smoothstep(0.42, 0.18, length(fract(p * 46.0) - 0.5 + 0.2 * (hash2(cell + 4.0) - 0.5)));
      col = mix(col, uEdge * 0.7, dot_ * 0.75);
      gloss = 26.0;
      shine = 0.30;
    } else {
      // Cast iron: pebbled, oiled, worn smoother in the middle.
      float grit = noise2(p * 95.0) * 0.6 + noise2(p * 200.0) * 0.4 - 0.5;
      float e = 0.006;
      float gx = noise2((p + vec2(e, 0.0)) * 95.0) - noise2(p * 95.0);
      float gy = noise2((p + vec2(0.0, e)) * 95.0) - noise2(p * 95.0);
      n = normalize(n + vec3(-vec2(gx, gy) * 0.34, 0.0));
      col = uTone * (0.92 + 0.35 * grit) + 0.035 * fbm(p * 5.0);
      gloss = 9.0;
      shine = 0.30;
    }
    // The wall shades the inside on the window side.
    float towards = dot(dir, normalize(window.xy));
    float deep = uKind < 0.5 ? 0.10 : uKind < 1.5 ? 0.22 : uKind < 2.5 ? 0.46 : uKind < 3.5 ? 0.14 : uKind < 4.5 ? 0.16 : 0.45;
    shade *= 1.0 - deep * (1.0 - smoothstep(0.80, 0.92, q)) * smoothstep(0.10, 0.80, q) * smoothstep(-0.3, 1.0, towards);
  } else if (uKind < 6.5) {
    // Bamboo: a bent wall, a band, slats and paper in the middle.
    if (r > 1.0 + px) { fragColor = vec4(0.0); return; }
    cover = 1.0 - smoothstep(1.0 - px, 1.0 + px, r);
    float inside = 1.0 - smoothstep(0.875, 0.880, r);
    float turns = floor((r - 0.88) / 0.030);
    float f = fract((r - 0.88) / 0.030) - 0.5;
    vec3 wall = wood(vec2(angle * 2.2 + turns * 3.0, r * 1.6 + turns), uTone * 1.05);
    wall *= 1.0 - 0.55 * smoothstep(0.34, 0.5, abs(f));
    vec3 wallN = normalize(vec3(dir * f * 1.5, 1.0));
    // Slats.
    float s = p.y / 0.135;
    float k = fract(s) - 0.5;
    vec3 slat = wood(vec2(p.x + floor(s) * 2.7, p.y), uTone * 1.12);
    float gap = smoothstep(0.40, 0.47, abs(k));
    slat = mix(slat, uTone * 0.16, gap);
    vec3 slatN = normalize(vec3(0.0, k * 0.9, 1.0));
    // Parchment with small holes.
    float paper = 1.0 - smoothstep(0.760, 0.766, r);
    vec2 hole = fract(p * 9.0) - 0.5;
    vec3 sheet = vec3(0.975, 0.955, 0.905) * (0.96 + 0.06 * fbm(p * 6.0));
    sheet = mix(sheet, uTone * 0.45, 0.75 * (1.0 - smoothstep(0.07, 0.09, length(hole))));
    slat = mix(slat, sheet, paper);
    slatN = mix(slatN, vec3(0.0, 0.0, 1.0), paper);
    col = mix(wall, slat, inside);
    n = normalize(mix(wallN, slatN, inside));
    gloss = 10.0;
    shine = 0.12;
    float towards = dot(dir, normalize(window.xy));
    shade *= 1.0 - 0.55 * inside * smoothstep(0.66, 0.88, r) * smoothstep(-0.35, 0.9, towards);
  } else if (uKind < 7.5) {
    // A round board with a handle.
    vec2 h = mat2(0.7071, 0.7071, -0.7071, 0.7071) * p;   // the handle points up right
    float body = r - 0.955;
    float grip = box(h - vec2(1.12, 0.0), vec2(0.30, 0.135), 0.12);
    // Smooth join.
    float m = clamp(0.5 + 0.5 * (grip - body) / 0.14, 0.0, 1.0);
    float d = mix(grip, body, m) - 0.14 * m * (1.0 - m);
    float eye = 0.052 - length(h - vec2(1.29, 0.0));
    d = max(d, eye);
    if (d > px) { fragColor = vec4(0.0); return; }
    cover = 1.0 - smoothstep(-px, px, d);
    vec2 e = vec2(0.004, 0.0);
    col = wood(h, uTone);
    // A groove for the juice.
    float groove = abs(r - 0.865);
    float g = 1.0 - smoothstep(0.008, 0.020, groove);
    vec2 out2 = length(h) > 1.02 ? normalize(p - vec2(0.79, -0.79)) : dir;
    n = normalize(vec3(dir * g * (r > 0.865 ? -0.75 : 0.75), 1.0));
    float bevel = smoothstep(-0.030, 0.0, d);
    n = normalize(n + vec3(out2 * bevel * 0.9, 0.0));
    col *= 1.0 - 0.20 * g;
    // Knife marks.
    float cut = smoothstep(0.80, 0.86, noise2(vec2(h.x * 2.6 + h.y * 7.0, h.y * 120.0 + h.x * 14.0)));
    col *= 1.0 - 0.10 * cut;
    gloss = 12.0;
    shine = 0.10;
  } else if (uKind < 8.5) {
    // Lacquer: black outside, red in the rooms, a thin gold line.
    float d = box(p, vec2(0.96, 0.96), 0.15);
    if (d > px) { fragColor = vec4(0.0); return; }
    cover = 1.0 - smoothstep(-px, px, d);
    col = uEdge;
    float bevel = smoothstep(-0.035, 0.0, d);
    vec2 out2 = abs(p.x) > abs(p.y) ? vec2(sign(p.x), 0.0) : vec2(0.0, sign(p.y));
    n = normalize(vec3(out2 * bevel * 0.9, 1.0));
    float line = smoothstep(px, 0.0, abs(d + 0.030) - 0.004);
    col = mix(col, vec3(0.80, 0.60, 0.28), line * 0.9);
    gloss = 90.0;
    shine = 0.75;
  } else {
    // A pressed tin tray with an enamel border.
    float d = box(p, vec2(1.0, 0.86), 0.16);
    if (d > px) { fragColor = vec4(0.0); return; }
    cover = 1.0 - smoothstep(-px, px, d);
    vec2 q = abs(p) - vec2(0.84, 0.70);
    vec2 out2 = length(max(q, 0.0)) > 0.0001 ? normalize(max(q, 0.0)) * sign(p) : vec2(0.0);
    float wall = smoothstep(-0.13, -0.10, d) * (1.0 - smoothstep(-0.060, -0.040, d));
    n = normalize(vec3(-out2 * wall * 0.95 + out2 * smoothstep(-0.030, 0.0, d) * 0.9, 1.0));
    float rim = smoothstep(-0.062, -0.056, d);
    col = mix(uTone, uEdge, rim);
    col *= 1.0 - 0.03 * noise2(p * 30.0);
    float inside = smoothstep(-0.10, -0.16, d);
    shade *= 1.0 - 0.14 * (1.0 - inside) * (1.0 - rim) * smoothstep(-0.2, 1.0, dot(out2, normalize(window.xy)));
    gloss = 60.0;
    shine = 0.45;
  }

  // Soft daylight plus the reflection of one tall window.
  float diff = dot(n, window) / window.z;
  float lit = 0.64 + 0.36 * clamp(diff, 0.0, 1.8);
  vec3 ref = reflect(vec3(0.0, 0.0, -1.0), n);
  vec3 look = normalize(ref + vec3(p * 0.42, 0.0));
  float w = max(dot(look, normalize(window + vec3(0.0, 0.0, 0.35))), 0.0);
  float spec = pow(w, gloss);
  vec3 door = normalize(vec3(vec2(0.95, -0.20) + uLight * 0.5, 0.85));
  float spec2 = pow(max(dot(look, door), 0.0), gloss * 1.6);

  vec2 fall = -normalize(window.xy) * 0.05;
  shade *= spot(p, uSpot0, fall);
  shade *= spot(p, uSpot1, fall);
  shade *= spot(p, uSpot2, fall);
  shade *= spot(p, uSpot3, fall);
  shade *= spot(p, uSpot4, fall);
  shade *= spot(p, uSpot5, fall);
  shade *= spot(p, uSpot6, fall);

  col *= lit * mix(vec3(0.80, 0.86, 0.92), vec3(1.0), clamp(lit, 0.0, 1.0));
  col *= mix(vec3(0.52, 0.55, 0.60), vec3(1.0), shade);
  col += vec3(1.0, 0.99, 0.96) * shine * (spec + 0.40 * spec2) * mix(0.4, 1.0, shade);

  col = clamp(col, 0.0, 1.0);
  fragColor = vec4(col * cover, cover);
}
