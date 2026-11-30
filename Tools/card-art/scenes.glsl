// The beta card art: one small signed-distance scene per card, lit and
// rendered to a greyscale picture by bake.cjs. The game never runs this; it
// shows the baked PNGs through godot/project/shaders/card_art.gdshader.
//
// Each scene is a function `vec2 name(vec3 p)` that returns the distance to
// the nearest surface and its material:
//   1 brushed metal  2 polished metal  3 matte  4 gloss  5 light source
//   6 page lines     7 hazard stripes  8 dark cavity  10 faint glow
// The ground (material 0) is added by the renderer at y = G. The camera
// looks at the origin from (0, 0.55, 3.2); the frame is about 3.5 units wide
// at the origin and 2.1 high.

const float G = -0.62;

mat2 rot(float a) { float c = cos(a), s = sin(a); return mat2(c, -s, s, c); }
float sdBox(vec3 p, vec3 b) { vec3 q = abs(p) - b; return length(max(q, 0.)) + min(max(q.x, max(q.y, q.z)), 0.); }
float sdRBox(vec3 p, vec3 b, float r) { return sdBox(p, b - r) - r; }
float sdBox2(vec2 p, vec2 b) { vec2 q = abs(p) - b; return length(max(q, 0.)) + min(max(q.x, q.y), 0.); }
float sdCap(vec3 p, vec3 a, vec3 b, float r) { vec3 pa = p - a, ba = b - a; float h = clamp(dot(pa, ba) / dot(ba, ba), 0., 1.); return length(pa - ba * h) - r; }
float sdSeg2(vec2 p, vec2 a, vec2 b) { vec2 pa = p - a, ba = b - a; float h = clamp(dot(pa, ba) / dot(ba, ba), 0., 1.); return length(pa - ba * h); }
float sdTorus(vec3 p, float R, float r) { return length(vec2(length(p.xz) - R, p.y)) - r; }
float sdCyl(vec3 p, float r, float h) { vec2 d = abs(vec2(length(p.xz), p.y)) - vec2(r, h); return min(max(d.x, d.y), 0.) + length(max(d, 0.)); }
float sdEll(vec3 p, vec3 r) { float k0 = length(p / r); float k1 = length(p / (r * r)); return k0 * (k0 - 1.) / k1; }
float sdCone2(vec2 q, float r1, float r2, float h) {
  vec2 k1 = vec2(r2, h), k2 = vec2(r2 - r1, 2. * h);
  vec2 ca = vec2(q.x - min(q.x, q.y < 0. ? r1 : r2), abs(q.y) - h);
  vec2 cb = q - k1 + k2 * clamp(dot(k1 - q, k2) / dot(k2, k2), 0., 1.);
  float s = (cb.x < 0. && ca.y < 0.) ? -1. : 1.;
  return s * sqrt(min(dot(ca, ca), dot(cb, cb)));
}
float smin(float a, float b, float k) { float h = clamp(0.5 + 0.5 * (b - a) / k, 0., 1.); return mix(b, a, h) - k * h * (1. - h); }
vec2 U(vec2 a, vec2 b) { return a.x < b.x ? a : b; }
float hash1(float n) { return fract(sin(n) * 43758.5453); }

// BRUTE.EXE: a padlock with its shackle forced open.
vec2 brute(vec3 p) {
  float open = 0.75;
  p.xz = rot(0.38) * p.xz;
  vec3 b = p - vec3(0., -0.22, 0.);
  float body = sdRBox(b, vec3(0.46, 0.36, 0.16), 0.07);
  vec3 k = b - vec3(0., 0.04, 0.);
  float kh = min(length(k.xy) - 0.065, sdBox2(k.xy - vec2(0., -0.09), vec2(0.028, 0.09)));
  body = max(body, -max(kh, 0.1 - k.z));
  vec3 s = p - vec3(0., 0.26 + open * 0.2, 0.);
  s.x += 0.27; s.xz = rot(-open * 1.3) * s.xz; s.x -= 0.27;
  float sh = s.y > 0. ? length(vec2(length(s.xy) - 0.27, s.z)) - 0.065 : length(vec2(abs(s.x) - 0.27, s.z)) - 0.065;
  sh = max(sh, -(s.y + 0.4));
  return U(vec2(body, 1.), vec2(sh, 2.));
}

// OVERFLOW: a glass filled past the brim, spilling down its side.
vec2 overflow(vec3 p) {
  p.xz = rot(0.3) * p.xz;
  vec3 q = p - vec3(0., -0.2, 0.);
  float glass = max(sdCyl(q, 0.34, 0.42), -sdCyl(q - vec3(0., 0.05, 0.), 0.31, 0.42));
  float liq = sdCyl(q, 0.305, 0.41);
  liq = smin(liq, sdEll(q - vec3(0., 0.43, 0.), vec3(0.34, 0.1, 0.34)), 0.05);
  for (int i = 0; i < 3; i++) {
    float a = 0.5 + float(i) * 0.8;
    vec2 c = vec2(cos(a), sin(a)) * 0.36;
    float len = 0.3 + 0.35 * hash1(float(i) * 7.1);
    liq = smin(liq, sdCap(q, vec3(c.x, 0.44, c.y), vec3(c.x * 1.02, 0.44 - len, c.y * 1.02), 0.03), 0.07);
    liq = smin(liq, length(q - vec3(c.x * 1.04, 0.42 - len, c.y * 1.04)) - 0.048, 0.04);
  }
  liq = min(liq, sdEll(p - vec3(0.42, G, 0.3), vec3(0.42, 0.025, 0.3)));
  liq = min(liq, length(p - vec3(0.36, -0.2, 0.56)) - 0.04);
  return U(vec2(glass, 2.), vec2(liq, 4.));
}

// STACK SMASH: a stack of blocks with its top knocked apart.
vec2 stackSmash(vec3 p) {
  p.xz = rot(0.5) * p.xz;
  float d = 1e5;
  for (int i = 0; i < 4; i++) {
    vec3 q = p - vec3(0., G + 0.09 + float(i) * 0.17, 0.);
    q.xz = rot(float(i) * 0.06) * q.xz;
    d = min(d, sdRBox(q, vec3(0.42, 0.075, 0.3), 0.015));
  }
  vec3 q = p - vec3(-0.45, 0.3, 0.1);
  q.xy = rot(0.6) * q.xy; q.yz = rot(0.3) * q.yz;
  d = min(d, sdRBox(q, vec3(0.22, 0.075, 0.28), 0.015));
  q = p - vec3(0.5, 0.42, -0.05);
  q.xy = rot(-0.8) * q.xy; q.xz = rot(0.5) * q.xz;
  d = min(d, sdRBox(q, vec3(0.2, 0.075, 0.25), 0.015));
  float shards = 1e5;
  for (int i = 0; i < 9; i++) {
    float f = float(i);
    vec3 r = p - vec3(sin(f * 2.3) * 0.75, 0.05 + 0.55 * hash1(f * 3.7), cos(f * 1.7) * 0.4);
    r.xy = rot(f) * r.xy; r.yz = rot(f * 1.3) * r.yz;
    shards = min(shards, sdBox(r, vec3(0.05, 0.03, 0.04)));
  }
  return U(vec2(d, 3.), vec2(shards, 4.));
}

// SUDO: a key.
vec2 sudo(vec3 p) {
  p.xy = rot(-0.45) * p.xy; p.xz = rot(0.45) * p.xz;
  vec3 b = p - vec3(-0.5, 0., 0.);
  float bow = length(vec2(length(b.xy) - 0.22, b.z)) - 0.06;
  float shaft = sdCap(p, vec3(-0.28, 0., 0.), vec3(0.68, 0., 0.), 0.05);
  float teeth = min(sdBox(p - vec3(0.58, -0.11, 0.), vec3(0.04, 0.1, 0.035)), sdBox(p - vec3(0.43, -0.08, 0.), vec3(0.035, 0.08, 0.035)));
  teeth = min(teeth, sdBox(p - vec3(0.3, -0.06, 0.), vec3(0.03, 0.06, 0.035)));
  float collar = sdCyl(vec3(p.y, p.x + 0.27, p.z), 0.09, 0.025);
  return vec2(min(min(bow, shaft), min(teeth, collar)), 2.);
}

// SETUID: a king, with a pawn behind it.
vec2 setuid(vec3 p) {
  vec3 q = p - vec3(0.15, 0., 0.);
  vec2 r = vec2(length(q.xz), q.y);
  float d = sdCyl(q - vec3(0., G + 0.05, 0.), 0.32, 0.05);
  d = min(d, sdTorus(q - vec3(0., G + 0.12, 0.), 0.25, 0.04));
  d = smin(d, sdCone2(r - vec2(0., -0.21), 0.24, 0.11, 0.26), 0.03);
  d = min(d, sdCyl(q - vec3(0., 0.07, 0.), 0.19, 0.03));
  d = smin(d, sdEll(q - vec3(0., 0.25, 0.), vec3(0.17, 0.2, 0.17)), 0.04);
  d = min(d, sdCyl(q - vec3(0., 0.43, 0.), 0.1, 0.03));
  d = min(d, sdBox(q - vec3(0., 0.57, 0.), vec3(0.035, 0.11, 0.035)));
  d = min(d, sdBox(q - vec3(0., 0.59, 0.), vec3(0.1, 0.035, 0.035)));
  vec3 w = p - vec3(-0.65, 0., -0.55);
  vec2 wr = vec2(length(w.xz), w.y);
  float pawn = sdCyl(w - vec3(0., G + 0.04, 0.), 0.2, 0.04);
  pawn = smin(pawn, sdCone2(wr - vec2(0., -0.4), 0.15, 0.06, 0.18), 0.03);
  pawn = smin(pawn, length(w - vec3(0., -0.14, 0.)) - 0.1, 0.03);
  return U(vec2(d, 4.), vec2(pawn, 3.));
}

// INJECT: a syringe with a glowing drop on the needle.
vec2 inject(vec3 p) {
  p.xy = rot(1.0) * p.xy; p.yz = rot(0.35) * p.yz;
  float liquid = sdCyl(p - vec3(0., -0.12, 0.), 0.1, 0.3);
  float glass = 1e5;
  for (int i = 0; i < 7; i++) glass = min(glass, sdTorus(p - vec3(0., -0.4 + float(i) * 0.13, 0.), 0.115, float(i) == 0. || i == 6 ? 0.02 : 0.009));
  float flange = sdRBox(p - vec3(0., 0.42, 0.), vec3(0.24, 0.02, 0.1), 0.01);
  float rod = sdCyl(p - vec3(0., 0.5, 0.), 0.03, 0.22);
  float plunger = sdCyl(p - vec3(0., 0.2, 0.), 0.1, 0.025);
  float thumb = sdCyl(p - vec3(0., 0.73, 0.), 0.12, 0.02);
  float tip = sdCap(p, vec3(0., -0.42, 0.), vec3(0., -0.5, 0.), 0.035);
  float needle = sdCap(p, vec3(0., -0.5, 0.), vec3(0., -0.9, 0.), 0.008);
  float drop = sdEll(p - vec3(0., -0.94, 0.), vec3(0.028, 0.04, 0.028));
  vec2 m = U(vec2(liquid, 4.), vec2(min(glass, min(flange, tip)), 2.));
  m = U(m, vec2(min(min(rod, plunger), thumb), 3.));
  m = U(m, vec2(needle, 2.));
  return U(m, vec2(drop, 5.));
}

// PHISH: a fish hook through an envelope.
vec2 phish(vec3 p) {
  p.xz = rot(0.3) * p.xz;
  vec3 h = p - vec3(0., 0.15, 0.);
  float hook = sdCap(h, vec3(0., 1.2, 0.), vec3(0., -0.25, 0.), 0.03);
  vec3 b = h - vec3(0.17, -0.25, 0.);
  if (b.y < 0.) hook = min(hook, length(vec2(length(b.xy) - 0.17, b.z)) - 0.03);
  hook = min(hook, sdCap(h, vec3(0.34, -0.25, 0.), vec3(0.34, -0.02, 0.), 0.03));
  hook = min(hook, sdCap(h, vec3(0.34, -0.02, 0.), vec3(0.26, -0.13, 0.), 0.022));
  vec3 e = p - vec3(0.25, -0.22, 0.);
  e.xy = rot(0.22) * e.xy; e.xz = rot(-0.2) * e.xz;
  float env = sdRBox(e, vec3(0.4, 0.25, 0.015), 0.01);
  float seg = sdSeg2(vec2(abs(e.x), e.y), vec2(0.4, 0.25), vec2(0., -0.03));
  float flap = length(vec2(seg, e.z - 0.017)) - 0.01;
  return U(vec2(hook, 2.), vec2(min(env, flap), 3.));
}

// FORKBOMB: a tree that keeps splitting, each tip a lit process.
vec2 forkbomb(vec3 p) {
  vec3 q = p - vec3(0., G, 0.);
  float s = 1.;
  float d = sdCap(q, vec3(0.), vec3(0., 0.4, 0.), 0.055);
  q.y -= 0.4;
  for (int i = 0; i < 6; i++) {
    q.x = abs(q.x);
    q.xy = rot(-0.6) * q.xy;
    q.xz = rot(1.5708) * q.xz;
    q /= 0.72; s *= 0.72;
    d = min(d, sdCap(q, vec3(0.), vec3(0., 0.4, 0.), 0.055) * s);
    q.y -= 0.4;
  }
  float tips = (length(q) - 0.16) * s;
  return U(vec2(d, 3.), vec2(tips, 5.));
}

// DICTIONARY: a thick book lying open.
vec2 dictionary(vec3 p) {
  p.xz = rot(-0.3) * p.xz;
  vec3 q = p - vec3(0., G + 0.02, 0.);
  float cover = 1e5, pages = 1e5;
  for (int side = 0; side < 2; side++) {
    vec3 r = q;
    if (side == 1) r.x = -r.x;
    r.xy = rot(-0.14) * r.xy;
    cover = min(cover, sdRBox(r - vec3(0.44, 0.02, 0.), vec3(0.44, 0.015, 0.56), 0.01));
    float block = sdRBox(r - vec3(0.42, 0.1, 0.), vec3(0.4, 0.07, 0.53), 0.01);
    pages = min(pages, smin(block, sdEll(r - vec3(0.3, 0.15, 0.), vec3(0.3, 0.05, 0.52)), 0.05));
  }
  return U(vec2(cover, 3.), vec2(pages, 6.));
}

// PROXY: a shield.
vec2 proxy(vec3 p) {
  p.xz = rot(0.35) * p.xz; p.yz = rot(-0.1) * p.yz;
  vec2 s = p.xy;
  float top = sdBox2(s - vec2(0., 0.25), vec2(0.42, 0.3));
  float bot = max(max(length(s - vec2(-0.42, 0.15)) - 0.84, length(s - vec2(0.42, 0.15)) - 0.84), s.y - 0.25);
  float d2 = min(top, bot);
  float z = p.z + 0.35 * p.x * p.x;
  float plate = max(d2, abs(z) - 0.035);
  float rim = max(abs(d2 + 0.03) - 0.03, abs(z - 0.02) - 0.05);
  float boss = sdEll(vec3(p.x, p.y - 0.12, z - 0.03), vec3(0.13, 0.13, 0.09));
  return U(U(vec2(plate, 1.), vec2(rim, 2.)), vec2(boss, 2.));
}

// PROXY CHAIN: interlocked chain links.
float link(vec3 p) { vec3 q = vec3(max(abs(p.x) - 0.17, 0.), p.y, p.z); return length(vec2(length(q.xy) - 0.21, q.z)) - 0.06; }
vec2 proxyChain(vec3 p) {
  p -= vec3(0., 0.1, 0.);
  p.xy = rot(0.42) * p.xy;
  p.xz = rot(0.45) * p.xz;
  p.yz = rot(0.6) * p.yz;
  float pitch = 0.64;
  float x = p.x + 0.3;
  float a = link(vec3(mod(x + pitch, 2. * pitch) - pitch, p.y, p.z));
  float b = link(vec3(mod(x, 2. * pitch) - pitch, p.z, p.y));
  return vec2(min(a, b), 2.);
}

// SPOOF: a masquerade mask on a stick.
vec2 spoof(vec3 p) {
  p -= vec3(0., 0.08, 0.);
  p.xz = rot(-0.35) * p.xz; p.xy = rot(0.12) * p.xy;
  float shell = abs(sdEll(p, vec3(0.5, 0.36, 0.3))) - 0.02;
  shell = max(shell, 0.02 - p.z);
  shell = max(shell, -sdEll(vec3(abs(p.x) - 0.19, p.y - 0.04, p.z), vec3(0.11, 0.06, 0.6)));
  float mask = smin(shell, sdEll(p - vec3(0., -0.1, 0.29), vec3(0.05, 0.12, 0.06)), 0.03);
  mask = max(mask, -(p.y + 0.2));
  float plume = 1e5;
  for (int i = 0; i < 3; i++) {
    float f = float(i);
    plume = min(plume, sdEll(p - vec3(-0.38 - f * 0.05, 0.38 + f * 0.08, 0.05), vec3(0.06, 0.28 - f * 0.04, 0.03)));
  }
  float stick = sdCap(p, vec3(0.42, -0.12, 0.06), vec3(0.72, -0.78, 0.12), 0.025);
  return U(U(vec2(mask, 4.), vec2(stick, 3.)), vec2(plume, 3.));
}

// HONEYPOT: a honey pot, dripping.
vec2 honeypot(vec3 p) {
  vec3 q = p - vec3(0., G, 0.);
  float body = sdEll(q - vec3(0., 0.36, 0.), vec3(0.42, 0.36, 0.42));
  float pot = smin(body, sdCyl(q - vec3(0., 0.72, 0.), 0.26, 0.06), 0.06);
  pot = min(pot, sdTorus(q - vec3(0., 0.78, 0.), 0.26, 0.04));
  pot = max(pot, -sdCyl(q - vec3(0., 0.82, 0.), 0.22, 0.2));
  float honey = sdCyl(q - vec3(0., 0.77, 0.), 0.225, 0.015);
  for (int i = 0; i < 2; i++) {
    float a = 1.1 + float(i) * 0.9;
    vec2 c = vec2(cos(a), sin(a));
    float L = 0.1 + 0.25 * hash1(float(i) + 2.);
    vec3 r0 = vec3(c.x * 0.29, 0.79, c.y * 0.29), r1 = vec3(c.x * 0.41, 0.6, c.y * 0.41), r2 = vec3(c.x * 0.435, 0.5 - L, c.y * 0.435);
    honey = smin(honey, min(sdCap(q, r0, r1, 0.028), sdCap(q, r1, r2, 0.026)), 0.05);
    honey = smin(honey, length(q - r2) - 0.04, 0.03);
  }
  float stick = sdCap(q, vec3(0.08, 0.6, 0.), vec3(0.42, 1.28, 0.1), 0.025);
  return U(U(vec2(pot, 3.), vec2(honey, 4.)), vec2(stick, 1.));
}

// PROBE: a magnifying glass over a chip.
vec2 probe(vec3 p) {
  vec3 c = p - vec3(-0.15, G + 0.05, 0.);
  c.xz = rot(0.4) * c.xz;
  float chip = sdRBox(c, vec3(0.48, 0.05, 0.3), 0.01);
  vec3 pc = vec3(mod(c.x + 0.06, 0.12) - 0.06, c.y + 0.02, abs(c.z) - 0.34);
  float pins = max(sdBox(pc, vec3(0.025, 0.015, 0.05)), abs(c.x) - 0.44);
  vec3 m = p - vec3(0.1, 0.2, 0.25);
  m.xy = rot(0.35) * m.xy; m.yz = rot(-1.05) * m.yz;
  float ring = sdTorus(m, 0.32, 0.035);
  float lens = sdCyl(m, 0.3, 0.006);
  float handle = sdCap(m, vec3(0.34, 0., 0.), vec3(0.85, 0., 0.), 0.045);
  vec2 r = U(vec2(chip, 3.), vec2(pins, 2.));
  r = U(r, vec2(ring, 2.));
  r = U(r, vec2(handle, 3.));
  return U(r, vec2(lens, 10.));
}

// GREP: a funnel that lets one bright match through.
vec2 grep(vec3 p) {
  vec3 q = p - vec3(0., 0.05, 0.);
  vec2 r = vec2(length(q.xz), q.y);
  float fun = min(sdSeg2(r, vec2(0.5, 0.32), vec2(0.07, -0.12)) - 0.015, sdSeg2(r, vec2(0.07, -0.12), vec2(0.06, -0.38)) - 0.013);
  float bits = 1e5;
  for (int i = 0; i < 16; i++) {
    float f = float(i);
    vec3 c = vec3((hash1(f * 1.3) - 0.5) * 0.75, 0.3 + hash1(f * 2.1) * 0.42, (hash1(f * 3.7) - 0.5) * 0.55);
    bits = min(bits, i % 2 == 0 ? length(q - c) - 0.05 : sdBox(q - c, vec3(0.04)));
  }
  float match = length(q - vec3(0., -0.52, 0.)) - 0.06;
  return U(U(vec2(fun, 2.), vec2(bits, 3.)), vec2(match, 5.));
}

// CRON: an alarm clock.
vec2 cron(vec3 p) {
  p.xz = rot(0.35) * p.xz;
  vec3 q = p - vec3(0., -0.02, 0.);
  float body = sdCyl(vec3(q.x, q.z, q.y), 0.42, 0.12);
  body = max(body, -sdCyl(vec3(q.x, q.z - 0.14, q.y), 0.36, 0.04));
  float rim = sdTorus(vec3(q.x, q.z - 0.12, q.y), 0.39, 0.035);
  float sector = 6.2832 / 12.;
  float an = mod(atan(q.y, q.x) + sector * 0.5, sector) - sector * 0.5;
  float rr = length(q.xy);
  float ticks = sdBox(vec3(cos(an) * rr - 0.3, sin(an) * rr, q.z - 0.1), vec3(0.035, 0.012, 0.012));
  vec3 h = q - vec3(0., 0., 0.1);
  float hands = sdBox(vec3(rot(2.2) * h.xy - vec2(0., 0.1), h.z), vec3(0.022, 0.12, 0.01));
  hands = min(hands, sdBox(vec3(rot(-0.4) * h.xy - vec2(0., 0.15), h.z), vec3(0.015, 0.18, 0.01)));
  hands = min(hands, sdCyl(vec3(h.x, h.z, h.y), 0.03, 0.02));
  float bells = 1e5;
  for (int i = 0; i < 2; i++) {
    float s = float(i) * 2. - 1.;
    vec3 b = q - vec3(s * 0.3, 0.42, -0.02);
    b.xy = rot(-s * 0.6) * b.xy;
    bells = min(bells, max(length(b) - 0.16, -b.y));
  }
  float hammer = sdCap(q, vec3(0., 0.42, -0.02), vec3(0., 0.56, -0.02), 0.022);
  float legs = min(sdCap(q, vec3(-0.25, -0.33, 0.), vec3(-0.36, -0.6, 0.), 0.03), sdCap(q, vec3(0.25, -0.33, 0.), vec3(0.36, -0.6, 0.), 0.03));
  vec2 r = U(vec2(body, 4.), vec2(rim, 2.));
  r = U(r, vec2(min(ticks, hands), 8.));
  return U(r, vec2(min(min(bells, hammer), legs), 2.));
}

// DEFRAG: blocks on a grid, one moving into the gap.
vec2 defrag(vec3 p) {
  p.xz = rot(0.6) * p.xz;
  float d = 1e5;
  for (int i = 0; i < 4; i++) for (int j = 0; j < 4; j++) {
    if (i == 1 && j == 2) continue;
    float h = floor(hash1(float(i * 4 + j) * 1.7 + 0.3) * 3.);
    for (int k = 0; k < 3; k++) {
      if (float(k) > h) break;
      vec3 c = vec3((float(i) - 1.5) * 0.3, G + 0.12 + float(k) * 0.25, (float(j) - 1.5) * 0.3);
      d = min(d, sdRBox(p - c, vec3(0.12), 0.015));
    }
  }
  float moving = sdRBox(p - vec3(-0.15, G + 0.62, 0.15), vec3(0.12), 0.015);
  return U(vec2(d, 3.), vec2(moving, 4.));
}

// SNIFFER.DMN: a dish antenna.
vec2 sniffer(vec3 p) {
  float post = sdCap(p, vec3(0., G, 0.), vec3(0., 0.12, 0.), 0.045);
  float base = sdRBox(p - vec3(0., G + 0.03, 0.), vec3(0.24, 0.03, 0.24), 0.02);
  vec3 q = p - vec3(0., 0.12, 0.);
  q.xz = rot(0.75) * q.xz;
  q.yz = rot(0.5) * q.yz;
  const float R = 0.95;
  float shell = max(abs(length(q - vec3(0., 0., R)) - R) - 0.022, q.z - 0.19);
  float feed = sdCap(q, vec3(0.), vec3(0., 0., 0.47), 0.014);
  float horn = sdRBox(q - vec3(0., 0., 0.49), vec3(0.045, 0.045, 0.05), 0.01);
  float st = 1e5;
  for (int i = 0; i < 3; i++) {
    float a = float(i) * 2.0944 + 0.5;
    st = min(st, sdCap(q, vec3(cos(a) * 0.56, sin(a) * 0.56, 0.19), vec3(0., 0., 0.47), 0.008));
  }
  float led = length(q - vec3(0., 0., 0.555)) - 0.024;
  float d = min(min(post, base), min(min(shell, feed), min(horn, st)));
  return U(vec2(d, 4.), vec2(led, 5.));
}

// FIREWALL.DMN: a brick wall with fire along the top.
vec2 firewall(vec3 p) {
  p.xz = rot(0.55) * p.xz;
  vec3 q = p - vec3(0., G, 0.);
  float bh = 0.15, bw = 0.34;
  float row = floor(q.y / bh);
  vec3 c = vec3(mod(q.x + mod(row, 2.) * 0.5 * bw, bw) - 0.5 * bw, mod(q.y, bh) - 0.5 * bh, q.z);
  float bound = sdBox(q - vec3(0., 0.45, 0.), vec3(1.4, 0.45, 0.16));
  float wall = max(sdRBox(c, vec3(bw * 0.5 - 0.012, bh * 0.5 - 0.012, 0.15), 0.02), bound);
  float mortar = sdBox(q - vec3(0., 0.45, 0.), vec3(1.4, 0.45, 0.12));
  float fire = 1e5;
  for (int i = 0; i < 8; i++) {
    float f = float(i);
    float h = 0.12 + 0.12 * hash1(f * 2.3);
    vec3 c = q - vec3(-1.2 + f * 0.34, 0.9 + h, 0.);
    c.x += 0.04 * sin(c.y * 14. + f);
    fire = smin(fire, sdCone2(vec2(length(c.xz), c.y), 0.13, 0.01, h), 0.06);
  }
  return U(U(vec2(wall, 1.), vec2(mortar, 8.)), vec2(fire, 5.));
}

// KEYLOGGER.DMN: keys on a board, one held down and lit.
vec2 keylogger(vec3 p) {
  p.xz = rot(0.4) * p.xz;
  vec3 q = p - vec3(0., G, 0.);
  float base = sdRBox(q - vec3(0., 0.06, 0.), vec3(0.85, 0.06, 0.5), 0.03);
  vec2 id = clamp(floor((q.xz + vec2(0.8, 0.45)) / vec2(0.4, 0.3)), vec2(0.), vec2(3., 2.));
  vec2 c = (id + 0.5) * vec2(0.4, 0.3) - vec2(0.8, 0.45);
  bool held = id.x == 1. && id.y == 1.;
  vec3 k = q - vec3(c.x, held ? 0.15 : 0.2, c.y);
  float taper = 1. - 0.22 * clamp((k.y + 0.06) / 0.12, 0., 1.);
  float cap = sdRBox(vec3(k.x / taper, k.y, k.z / taper), vec3(0.16, 0.06, 0.12), 0.025) * taper;
  float cable = sdCap(q, vec3(0.85, 0.08, 0.), vec3(1.7, 0.03, 0.4), 0.025);
  return U(U(vec2(base, 3.), vec2(cap, held ? 5. : 4.)), vec2(cable, 3.));
}

// CLOAK.DMN: a hooded figure with no face.
vec2 cloak(vec3 p) {
  vec3 q = p - vec3(0., G, 0.);
  q.xz = rot(-0.3) * q.xz;
  float ang = atan(q.z, q.x);
  float folds = 0.025 * sin(ang * 9. + q.y * 2.) * smoothstep(0.8, 0., q.y);
  float robe = sdCone2(vec2(length(q.xz), q.y - 0.4), 0.42 + folds, 0.17, 0.4);
  vec3 h = q - vec3(0., 0.92, 0.02);
  float hood = max(sdEll(h, vec3(0.2, 0.24, 0.22)), -sdEll(h - vec3(0., -0.03, 0.14), vec3(0.12, 0.15, 0.14)));
  float body = smin(robe, hood, 0.08);
  float face = sdEll(h - vec3(0., -0.03, 0.06), vec3(0.11, 0.14, 0.1));
  float eyes = length(vec3(abs(h.x) - 0.045, h.y, h.z - 0.13)) - 0.016;
  return U(U(vec2(body, 3.), vec2(face, 8.)), vec2(eyes, 5.));
}

// PAYLOAD: a bomb with a lit fuse.
vec2 payload(vec3 p) {
  vec3 q = p - vec3(0., G + 0.42, 0.);
  float ball = length(q) - 0.42;
  vec3 cq = q - vec3(0.12, 0.38, 0.);
  cq.xy = rot(-0.3) * cq.xy;
  float cap = sdCyl(cq, 0.11, 0.06);
  vec3 a = vec3(0.16, 0.44, 0.), b = vec3(0.25, 0.6, 0.02), c = vec3(0.42, 0.66, 0.05), e = vec3(0.55, 0.6, 0.08);
  float fuse = min(min(sdCap(q, a, b, 0.02), sdCap(q, b, c, 0.02)), sdCap(q, c, e, 0.02));
  float spark = length(q - e) - 0.05;
  for (int i = 0; i < 7; i++) {
    float t = float(i) * 0.9;
    vec3 dir = normalize(vec3(cos(t), sin(t * 1.7), sin(t)));
    spark = min(spark, sdCap(q, e, e + dir * 0.13, 0.006));
  }
  return U(U(vec2(ball, 4.), vec2(cap, 2.)), U(vec2(fuse, 3.), vec2(spark, 5.)));
}

// CORRUPT SECTOR: a floppy disk cracked in two, bits falling out.
float jag(vec3 x) { return x.x - 0.05 * (abs(fract(x.y * 5. + 0.3) - 0.5) * 4. - 1.); }
vec2 floppy(vec3 x, float side) {
  float cut = side * jag(x);
  float body = max(sdRBox(x, vec3(0.36, 0.37, 0.02), 0.01), cut);
  float shutter = max(sdBox(x - vec3(0.02, 0.25, 0.), vec3(0.16, 0.12, 0.026)), cut);
  float label = max(sdBox(x - vec3(0., -0.14, 0.), vec3(0.28, 0.18, 0.024)), cut);
  return U(U(vec2(body, 3.), vec2(shutter, 2.)), vec2(label, 6.));
}
vec2 corruptSector(vec3 p) {
  p -= vec3(0., 0.08, 0.);
  p.yz = rot(-0.2) * p.yz; p.xz = rot(0.3) * p.xz;
  vec3 a = p - vec3(-0.07, 0., 0.); a.xy = rot(-0.1) * a.xy;
  vec3 b = p - vec3(0.1, -0.05, 0.06); b.xy = rot(0.14) * b.xy; b.yz = rot(0.18) * b.yz;
  vec2 r = U(floppy(a, 1.), floppy(b, -1.));
  float bits = 1e5;
  for (int i = 0; i < 6; i++) {
    float f = float(i);
    bits = min(bits, sdBox(p - vec3(0.02 + (hash1(f) - 0.5) * 0.12, -0.45 - f * 0.05, 0.1 + hash1(f * 2.) * 0.1), vec3(0.022)));
  }
  return U(r, vec2(bits, 5.));
}

// TRACER: a bug, its antennae lit.
vec2 tracer(vec3 p) {
  vec3 q = p - vec3(0., G + 0.22, 0.);
  q.xz = rot(0.7) * q.xz;
  float body = smin(sdEll(q - vec3(0., 0., -0.2), vec3(0.24, 0.17, 0.34)), sdEll(q - vec3(0., 0.02, 0.15), vec3(0.15, 0.12, 0.13)), 0.04);
  body = smin(body, sdEll(q - vec3(0., 0.02, 0.33), vec3(0.11, 0.09, 0.09)), 0.03);
  body = max(body, -sdBox(q - vec3(0., 0.17, -0.2), vec3(0.006, 0.05, 0.34)));
  vec3 l = vec3(abs(q.x), q.y, q.z);
  float legs = 1e5;
  for (int i = 0; i < 3; i++) {
    float f = float(i) - 1.;
    float z = 0.1 - f * 0.15;
    vec3 k = vec3(0.12, 0., z), kn = vec3(0.32, 0.1, z - f * 0.12), ft = vec3(0.45, -0.22, z - f * 0.24);
    legs = min(legs, min(sdCap(l, k, kn, 0.018), sdCap(l, kn, ft, 0.014)));
  }
  float ant = sdCap(l, vec3(0.04, 0.06, 0.4), vec3(0.16, 0.26, 0.62), 0.008);
  float tips = length(l - vec3(0.16, 0.26, 0.62)) - 0.022;
  return U(U(vec2(body, 4.), vec2(min(legs, ant), 3.)), vec2(tips, 5.));
}

// COMPRESS: a press squeezing a block flat.
vec2 compress(vec3 p) {
  p.xz = rot(0.45) * p.xz;
  vec3 q = p - vec3(0., G, 0.);
  float frame = sdRBox(q - vec3(0., 0.04, 0.), vec3(0.6, 0.04, 0.35), 0.02);
  frame = min(frame, min(sdCyl(q - vec3(-0.52, 0.47, 0.), 0.04, 0.44), sdCyl(q - vec3(0.52, 0.47, 0.), 0.04, 0.44)));
  frame = min(frame, sdRBox(q - vec3(0., 0.92, 0.), vec3(0.62, 0.05, 0.12), 0.02));
  float plate = sdRBox(q - vec3(0., 0.4, 0.), vec3(0.46, 0.04, 0.3), 0.02);
  vec3 s = q - vec3(0., 0.66, 0.);
  float screw = sdCyl(s, 0.05 + 0.008 * sin(s.y * 90.), 0.24) * 0.8;
  float wheel = min(sdTorus(q - vec3(0., 1.04, 0.), 0.2, 0.022), sdCyl(q - vec3(0., 1.0, 0.), 0.04, 0.06));
  float block = sdRBox(q - vec3(0., 0.23, 0.), vec3(0.4, 0.12, 0.27), 0.05);
  block = smin(block, sdEll(q - vec3(0., 0.23, 0.), vec3(0.5, 0.08, 0.34)), 0.04);
  float bits = 1e5;
  for (int i = 0; i < 5; i++) {
    float f = float(i);
    bits = min(bits, sdBox(q - vec3(0.6 + f * 0.09, 0.2 + hash1(f) * 0.08, (hash1(f * 3.) - 0.5) * 0.3), vec3(0.025)));
  }
  vec2 r = U(vec2(frame, 1.), vec2(min(plate, min(screw, wheel)), 2.));
  return U(U(r, vec2(block, 4.)), vec2(bits, 5.));
}

// SCRUB.SH: a scrubbing brush in suds.
vec2 scrub(vec3 p) {
  vec3 q = p - vec3(-0.1, G + 0.27, 0.);
  q.xz = rot(0.5) * q.xz; q.xy = rot(0.2) * q.xy;
  float block = sdRBox(q - vec3(0., 0.1, 0.), vec3(0.46, 0.08, 0.19), 0.06);
  vec3 b = q - vec3(0., -0.08, 0.);
  vec2 id = clamp(floor(b.xz / 0.06 + 0.5), vec2(-6., -2.), vec2(6., 2.));
  float bristle = sdCap(vec3(b.x - id.x * 0.06, b.y, b.z - id.y * 0.06), vec3(0., 0.1, 0.), vec3(0., -0.12, 0.), 0.016);
  float suds = 1e5;
  for (int i = 0; i < 14; i++) {
    float f = float(i);
    suds = min(suds, length(p - vec3(0.15 + hash1(f) * 0.9, G + 0.03 + hash1(f * 2.) * 0.1, (hash1(f * 3.) - 0.5) * 1.)) - (0.04 + hash1(f * 5.) * 0.08));
  }
  return U(U(vec2(block, 1.), vec2(bristle, 3.)), vec2(suds, 4.));
}

// GHOST.DMN: a sheet ghost, floating.
vec2 ghost(vec3 p) {
  vec3 q = p - vec3(0., -0.02, 0.);
  q.xz = rot(-0.3) * q.xz;
  float ang = atan(q.z, q.x);
  float side = length(q.xz) - (0.3 + 0.09 * smoothstep(0., -0.42, q.y));
  float d = q.y > 0.15 ? length(q - vec3(0., 0.15, 0.)) - 0.3 : side;
  d = max(d, (-0.42 + 0.05 * sin(ang * 7.)) - q.y) * 0.8;
  float eyes = sdEll(vec3(abs(q.x) - 0.1, q.y - 0.18, q.z - 0.28), vec3(0.05, 0.08, 0.1));
  float mouth = sdEll(vec3(q.x, q.y + 0.0, q.z - 0.3), vec3(0.06, 0.04, 0.1));
  float holes = min(eyes, mouth);
  d = max(d, -holes);
  return U(vec2(d, 10.), vec2(max(holes, length(q - vec3(0., 0.1, 0.)) - 0.32) + 0.01, 8.));
}

// NULL ROUTE: a road barricade with a warning lamp.
vec2 nullRoute(vec3 p) {
  p.xz = rot(0.4) * p.xz;
  vec3 q = p - vec3(0., G, 0.);
  float legs = 1e5;
  for (int i = 0; i < 2; i++) {
    vec3 l = q - vec3(float(i) * 1.3 - 0.65, 0., 0.);
    l.z = abs(l.z);
    legs = min(legs, sdCap(l, vec3(0., 0.62, 0.), vec3(0., 0., 0.22), 0.03));
  }
  float boards = min(sdRBox(q - vec3(0., 0.52, 0.04), vec3(0.88, 0.07, 0.015), 0.01), sdRBox(q - vec3(0., 0.3, 0.06), vec3(0.88, 0.07, 0.015), 0.01));
  float lamp = length(q - vec3(-0.65, 0.72, 0.)) - 0.06;
  float lampBase = sdCyl(q - vec3(-0.65, 0.64, 0.), 0.04, 0.03);
  return U(U(vec2(min(legs, lampBase), 3.), vec2(boards, 7.)), vec2(lamp, 5.));
}

// ---- The breach deck. Cards that share an id with a contract card
// (DICTIONARY, KEYLOGGER, PHISH, OVERFLOW, PAYLOAD) use its picture.

// The key shape of SUDO, for PASSWORD REUSE.
float keyShape(vec3 p) {
  vec3 b = p - vec3(-0.5, 0., 0.);
  float bow = length(vec2(length(b.xy) - 0.22, b.z)) - 0.06;
  float shaft = sdCap(p, vec3(-0.28, 0., 0.), vec3(0.68, 0., 0.), 0.05);
  float teeth = min(sdBox(p - vec3(0.58, -0.11, 0.), vec3(0.04, 0.1, 0.035)), sdBox(p - vec3(0.43, -0.08, 0.), vec3(0.035, 0.08, 0.035)));
  teeth = min(teeth, sdBox(p - vec3(0.3, -0.06, 0.), vec3(0.03, 0.06, 0.035)));
  return min(min(bow, shaft), teeth);
}

// NMAP: a sonar scope with a sweep and lit contacts.
vec2 nmap(vec3 p) {
  vec3 q = p - vec3(0., -0.1, 0.);
  q.yz = rot(0.8) * q.yz;
  float body = sdCyl(q, 0.62, 0.06);
  float rings = 1e5;
  for (int i = 1; i <= 3; i++) rings = min(rings, sdTorus(q - vec3(0., 0.06, 0.), float(i) * 0.15, 0.008));
  float rim = sdTorus(q - vec3(0., 0.06, 0.), 0.6, 0.03);
  float a = atan(q.z, q.x);
  float sweep = max(sdBox(vec3(q.x, q.y - 0.065, q.z), vec3(0.58, 0.006, 0.58)), max(length(q.xz) - 0.58, abs(mod(a - 0.6, 6.2832) - 0.3) - 0.3));
  float blips = 1e5;
  for (int i = 0; i < 5; i++) {
    float f = float(i), r = 0.15 + hash1(f * 2.1) * 0.4, b = hash1(f * 5.3) * 6.2832;
    blips = min(blips, length(q - vec3(cos(b) * r, 0.08, sin(b) * r)) - 0.028);
  }
  float stand = sdCap(p, vec3(0., G, -0.3), vec3(0., -0.2, -0.3), 0.05);
  vec2 r = U(vec2(min(body, stand), 3.), vec2(min(rings, rim), 2.));
  return U(U(r, vec2(sweep, 10.)), vec2(blips, 5.));
}

// FTP ANON: a filing cabinet with a drawer open to anyone.
vec2 ftpAnon(vec3 p) {
  p.xz = rot(0.5) * p.xz;
  vec3 q = p - vec3(0., G, 0.);
  float cab = sdRBox(q - vec3(0., 0.55, 0.), vec3(0.32, 0.55, 0.36), 0.02);
  for (int i = 0; i < 3; i++) cab = max(cab, -sdBox(q - vec3(0., 0.22 + float(i) * 0.34, 0.37), vec3(0.28, 0.14, 0.03)));
  float drawer = sdRBox(q - vec3(0., 0.9, 0.56), vec3(0.28, 0.14, 0.32), 0.01);
  drawer = max(drawer, -sdBox(q - vec3(0., 0.98, 0.56), vec3(0.26, 0.14, 0.3)));
  float handles = 1e5;
  for (int i = 0; i < 3; i++) handles = min(handles, sdBox(q - vec3(0., 0.22 + float(i) * 0.34, i == 2 ? 0.9 : 0.38), vec3(0.08, 0.015, 0.02)));
  float files = 1e5;
  for (int i = 0; i < 6; i++) {
    vec3 f = q - vec3(0., 0.98 + hash1(float(i)) * 0.05, 0.36 + float(i) * 0.07);
    f.yz = rot(0.15) * f.yz;
    files = min(files, sdBox(f, vec3(0.24, 0.13, 0.006)));
  }
  return U(U(vec2(min(cab, drawer), 1.), vec2(handles, 2.)), vec2(files, 4.));
}

// SMB NULL: a crate, open, with nothing in it.
vec2 smbNull(vec3 p) {
  p.xz = rot(0.45) * p.xz;
  vec3 q = p - vec3(0., G + 0.3, 0.);
  float box = sdRBox(q, vec3(0.45, 0.3, 0.35), 0.02);
  box = max(box, -sdBox(q - vec3(0., 0.05, 0.), vec3(0.41, 0.3, 0.31)));
  vec3 l = q - vec3(0., 0.3, -0.35);
  l.yz = rot(1.9) * l.yz;
  float lid = sdRBox(l - vec3(0., 0., 0.35), vec3(0.46, 0.025, 0.36), 0.015);
  vec3 s = vec3(q.x, mod(q.y + 0.3, 0.15) - 0.075, q.z);
  float slats = max(sdBox(s, vec3(0.455, 0.006, 0.355)), box - 0.01);
  float inside = sdBox(q - vec3(0., -0.2, 0.), vec3(0.41, 0.06, 0.31));
  return U(U(vec2(min(box, lid), 3.), vec2(slats, 8.)), vec2(inside, 8.));
}

// TELNET: an old terminal, its screen lit.
vec2 telnet(vec3 p) {
  p.xz = rot(0.4) * p.xz;
  vec3 q = p - vec3(0., G, 0.);
  float crt = sdRBox(q - vec3(0., 0.62, -0.05), vec3(0.42, 0.34, 0.36), 0.08);
  crt = smin(crt, sdRBox(q - vec3(0., 0.6, -0.4), vec3(0.28, 0.24, 0.2), 0.06), 0.05);
  crt = max(crt, -sdRBox(q - vec3(0., 0.64, 0.33), vec3(0.32, 0.25, 0.06), 0.04));
  float screen = sdRBox(q - vec3(0., 0.64, 0.27), vec3(0.31, 0.24, 0.02), 0.04);
  float lines = 1e5;
  for (int i = 0; i < 5; i++) lines = min(lines, sdBox(q - vec3(-0.12 + hash1(float(i)) * 0.05, 0.8 - float(i) * 0.07, 0.3), vec3(0.12 + hash1(float(i) * 3.) * 0.08, 0.012, 0.01)));
  float stand = sdCyl(q - vec3(0., 0.15, -0.05), 0.2, 0.15);
  float kb = sdRBox(q - vec3(0., 0.05, 0.62), vec3(0.45, 0.04, 0.16), 0.02);
  return U(U(vec2(min(min(crt, stand), kb), 3.), vec2(screen, 10.)), vec2(lines, 5.));
}

// WEB SHELL: a wire globe with a shell lodged in it.
vec2 webShell(vec3 p) {
  vec3 q = p - vec3(0., 0.02, 0.);
  q.xz = rot(0.4) * q.xz; q.xy = rot(0.25) * q.xy;
  float wires = 1e5;
  for (int i = -2; i <= 2; i++) {
    float y = float(i) * 0.15;
    wires = min(wires, sdTorus(q - vec3(0., y, 0.), sqrt(0.36 - y * y), 0.012));
  }
  for (int i = 0; i < 4; i++) {
    vec3 m = q;
    m.xz = rot(float(i) * 0.785) * m.xz;
    wires = min(wires, length(vec2(length(m.xy) - 0.6, m.z)) - 0.012);
  }
  vec3 s = q - vec3(0.32, 0.18, 0.42);
  s.xz = rot(-0.6) * s.xz;
  float cone = sdCone2(vec2(length(s.xy), s.z), 0.16, 0.01, 0.2);
  float ridges = sin(s.z * 60. + atan(s.y, s.x) * 2.) * 0.008;
  float shell = cone + ridges;
  float stand = min(sdCap(p, vec3(0., G, 0.), vec3(0., -0.55, 0.), 0.035), sdCyl(p - vec3(0., G + 0.02, 0.), 0.22, 0.02));
  return U(U(vec2(wires, 2.), vec2(shell, 4.)), vec2(stand, 3.));
}

// PORT KNOCK: a heavy door with a ring knocker.
vec2 portKnock(vec3 p) {
  p.xz = rot(0.35) * p.xz;
  vec3 q = p - vec3(0., G, 0.);
  float frame = sdBox(q - vec3(0., 0.62, 0.), vec3(0.55, 0.62, 0.08));
  frame = max(frame, -sdBox(q - vec3(0., 0.56, 0.), vec3(0.42, 0.56, 0.2)));
  float door = sdBox(q - vec3(0., 0.56, -0.02), vec3(0.42, 0.56, 0.05));
  vec3 pl = vec3(abs(q.x) - 0.2, mod(q.y, 0.37) - 0.185, q.z - 0.04);
  float panels = max(sdRBox(pl, vec3(0.16, 0.14, 0.02), 0.02), door - 0.03);
  vec3 k = q - vec3(0., 0.75, 0.09);
  float ringK = length(vec2(length(k.xy - vec2(0., -0.1)) - 0.1, k.z)) - 0.018;
  float boss = sdCyl(vec3(k.x, k.z, k.y), 0.05, 0.02);
  float studs = 1e5;
  for (int i = 0; i < 3; i++) studs = min(studs, length(q - vec3(0., 0.3 + float(i) * 0.1, 0.06)) - 0.02 - 0.012 * float(2 - i));
  return U(U(vec2(min(frame, door), 1.), vec2(panels, 3.)), U(vec2(min(ringK, boss), 2.), vec2(studs, 5.)));
}

// BRUTE FORCE: a sledgehammer cracking a block.
vec2 bruteForce(vec3 p) {
  p.xz = rot(0.35) * p.xz;
  vec3 b = p - vec3(0.2, G + 0.22, 0.);
  float block = sdRBox(b, vec3(0.32, 0.22, 0.3), 0.02);
  float crack = abs(b.x + 0.06 * sin(b.y * 25.) + 0.04 * sin(b.z * 17.)) - 0.012;
  block = max(block, -max(crack, -(b.y - 0.0)));
  vec3 h = p - vec3(-0.15, 0.3, 0.);
  h.xy = rot(0.65) * h.xy;
  float head = sdRBox(h - vec3(0., -0.02, 0.), vec3(0.12, 0.22, 0.12), 0.02);
  float handle = sdCap(h, vec3(0., 0., 0.), vec3(-0.85, 0., 0.), 0.035);
  float chips = 1e5;
  for (int i = 0; i < 7; i++) {
    float f = float(i);
    vec3 c = p - vec3(0.25 + (hash1(f) - 0.5) * 0.7, G + 0.5 + hash1(f * 2.) * 0.35, (hash1(f * 3.) - 0.5) * 0.5);
    c.xy = rot(f) * c.xy;
    chips = min(chips, sdBox(c, vec3(0.035, 0.025, 0.03)));
  }
  return U(U(vec2(block, 3.), vec2(head, 1.)), U(vec2(handle, 3.), vec2(chips, 4.)));
}

// RAINBOW TABLE: a table, and a prism fanning light across it.
vec2 rainbowTable(vec3 p) {
  p.xz = rot(0.4) * p.xz;
  vec3 q = p - vec3(0., G, 0.);
  float table = sdRBox(q - vec3(0., 0.5, 0.), vec3(0.75, 0.03, 0.45), 0.01);
  vec3 l = vec3(abs(q.x) - 0.65, q.y - 0.25, abs(q.z) - 0.37);
  table = min(table, sdBox(l, vec3(0.03, 0.25, 0.03)));
  vec3 pr = q - vec3(-0.3, 0.75, 0.);
  pr.xz = rot(1.2) * pr.xz;
  float prism = max(sdBox(pr, vec3(0.25, 0.25, 0.2)), max(abs(pr.x) * 0.866 + pr.y * 0.5 - 0.1, -pr.y - 0.22));
  float beams = sdBox(q - vec3(-0.85, 0.72, 0.), vec3(0.45, 0.012, 0.015));
  for (int i = 0; i < 4; i++) {
    vec3 c = q - vec3(-0.22, 0.7 - float(i) * 0.025, 0.);
    c.xz = rot(-0.25 + float(i) * 0.17) * c.xz;
    beams = min(beams, sdBox(c - vec3(0.45, 0., 0.), vec3(0.45, 0.012, 0.012 + float(i) * 0.006)));
  }
  float sheets = 1e5;
  for (int i = 0; i < 4; i++) sheets = min(sheets, sdBox(q - vec3(0.35 + float(i) * 0.04, 0.54 + float(i) * 0.012, -0.18 + float(i) * 0.06), vec3(0.18, 0.004, 0.13)));
  return U(U(vec2(table, 1.), vec2(prism, 2.)), U(vec2(beams, 5.), vec2(sheets, 6.)));
}

// BOTNET: a web of machines, the infected ones lit.
vec2 botnet(vec3 p) {
  p.xz = rot(0.3) * p.xz;
  vec3 nodes[7] = vec3[7](vec3(0., 0.1, 0.), vec3(-0.7, -0.2, 0.2), vec3(0.65, -0.15, 0.3), vec3(-0.4, 0.5, -0.3), vec3(0.45, 0.5, -0.2), vec3(-0.1, -0.4, 0.5), vec3(0.2, -0.3, -0.5));
  float boxes = 1e5, lit = 1e5, links = 1e5;
  for (int i = 0; i < 7; i++) {
    float d = sdRBox(p - nodes[i], vec3(0.1, 0.08, 0.08), 0.015);
    if (i % 2 == 0) lit = min(lit, d); else boxes = min(boxes, d);
    if (i > 0) links = min(links, sdCap(p, nodes[0], nodes[i], 0.008));
  }
  links = min(links, sdCap(p, nodes[1], nodes[3], 0.008));
  links = min(links, sdCap(p, nodes[2], nodes[4], 0.008));
  links = min(links, sdCap(p, nodes[5], nodes[2], 0.008));
  return U(U(vec2(boxes, 3.), vec2(lit, 5.)), vec2(links, 2.));
}

// PASSWORD REUSE: one key, copied, on a ring.
vec2 passwordReuse(vec3 p) {
  p.xz = rot(0.35) * p.xz;
  float keys = 1e5;
  for (int i = 0; i < 3; i++) {
    vec3 k = p - vec3(0.15, 0.3 - float(i) * 0.28, float(i) * 0.12 - 0.12);
    k.xy = rot(0.12 * float(i - 1)) * k.xy;
    keys = min(keys, keyShape(k));
  }
  vec3 r = p - vec3(-0.35, 0.02, 0.);
  float ringD = length(vec2(length(r.yz) - 0.36, r.x)) - 0.022;
  return U(vec2(ringD, 1.), vec2(keys, 2.));
}

// PIVOT: a lever on its fulcrum.
vec2 pivot(vec3 p) {
  p.xz = rot(0.3) * p.xz;
  vec3 q = p - vec3(0., G, 0.);
  vec2 t = vec2(abs(q.x) * 0.85 + q.y * 0.53 - 0.2, -q.y);
  float fulcrum = max(max(t.x, t.y), abs(q.z) - 0.2);
  vec3 b = q - vec3(0., 0.36, 0.);
  b.xy = rot(0.28) * b.xy;
  float beam = sdRBox(b, vec3(0.95, 0.03, 0.12), 0.01);
  float load = sdRBox(q - vec3(0.72, 0.68, 0.), vec3(0.15, 0.13, 0.13), 0.02);
  float ball = length(q - vec3(-0.78, 0.22, 0.)) - 0.11;
  return U(U(vec2(fulcrum, 1.), vec2(beam, 3.)), U(vec2(load, 4.), vec2(ball, 5.)));
}

// SUDO MISUSE: a crown, taken.
vec2 sudoMisuse(vec3 p) {
  vec3 q = p - vec3(0., G + 0.05, 0.);
  q.xz = rot(0.3) * q.xz; q.xy = rot(0.2) * q.xy;
  float band = max(abs(length(q.xz) - 0.36) - 0.03, abs(q.y - 0.15) - 0.15);
  float a = atan(q.z, q.x);
  float sector = 6.2832 / 7.;
  float an = mod(a + sector * 0.5, sector) - sector * 0.5;
  float rr = length(q.xz);
  vec3 sp = vec3(cos(an) * rr - 0.36, q.y - 0.3, sin(an) * rr);
  float spikes = sdCone2(vec2(length(sp.xz), sp.y - 0.12), 0.07, 0.0, 0.12);
  float jewels = length(sp - vec3(0., 0.25, 0.)) - 0.035;
  float gems = length(vec3(cos(an) * rr - 0.39, q.y - 0.15, sin(an) * rr)) - 0.03;
  float cushion = sdEll(p - vec3(0., G + 0.02, 0.), vec3(0.6, 0.05, 0.5));
  return U(U(vec2(min(band, spikes), 2.), vec2(min(jewels, gems), 5.)), vec2(cushion, 3.));
}

// KERNEL EXPLOIT: a nut cracked open, its kernel glowing.
vec2 kernelExploit(vec3 p) {
  p.xz = rot(0.4) * p.xz;
  vec3 q = p - vec3(0., G + 0.3, 0.);
  float bumps = 0.02 * sin(q.x * 30.) * sin(q.y * 26.) * sin(q.z * 28.);
  vec3 a = q - vec3(-0.12, 0., 0.); a.xy = rot(-0.35) * a.xy;
  float halfA = max(abs(length(a) - 0.3) - 0.03 + bumps, a.x);
  vec3 b = q - vec3(0.2, -0.05, 0.05); b.xy = rot(0.5) * b.xy;
  float halfB = max(abs(length(b) - 0.3) - 0.03 + bumps, -b.x);
  float kernel = sdEll(q - vec3(0.03, -0.02, 0.), vec3(0.17, 0.22, 0.17)) + 0.01 * sin(q.y * 40.);
  return U(vec2(min(halfA, halfB), 1.), vec2(kernel, 5.));
}

// TOKEN FORGE: an anvil, a hammer and a coin still glowing.
vec2 tokenForge(vec3 p) {
  p.xz = rot(0.35) * p.xz;
  vec3 q = p - vec3(0., G, 0.);
  float anvil = sdRBox(q - vec3(0., 0.08, 0.), vec3(0.32, 0.08, 0.22), 0.02);
  anvil = min(anvil, sdBox(q - vec3(0., 0.28, 0.), vec3(0.16, 0.14, 0.12)));
  anvil = min(anvil, sdRBox(q - vec3(0.02, 0.48, 0.), vec3(0.4, 0.07, 0.16), 0.02));
  vec3 h = q - vec3(0.58, 0.58, 0.);
  anvil = min(anvil, sdCone2(vec2(length(h.yz), -h.x), 0.07, 0.0, 0.2));
  float coin = sdCyl(q - vec3(-0.05, 0.57, 0.), 0.12, 0.018);
  vec3 m = q - vec3(-0.3, 0.75, 0.2);
  m.xy = rot(-0.7) * m.xy;
  float hammer = min(sdRBox(m, vec3(0.08, 0.14, 0.08), 0.01), sdCap(m, vec3(0.), vec3(-0.6, 0., 0.), 0.03));
  float sparks = 1e5;
  for (int i = 0; i < 6; i++) {
    float f = float(i);
    sparks = min(sparks, length(q - vec3(-0.05 + (hash1(f) - 0.5) * 0.6, 0.62 + hash1(f * 2.) * 0.3, (hash1(f * 3.) - 0.5) * 0.4)) - 0.015);
  }
  return U(U(vec2(anvil, 1.), vec2(min(coin, sparks), 5.)), vec2(hammer, 3.));
}

// TRUST HOP: stepping stones across a gap, a path arcing between them.
vec2 trustHop(vec3 p) {
  p.xz = rot(0.25) * p.xz;
  float stones = 1e5, path = 1e5;
  vec3 tops[3] = vec3[3](vec3(-0.8, -0.2, 0.2), vec3(0., 0.05, -0.1), vec3(0.8, 0.3, 0.1));
  for (int i = 0; i < 3; i++) {
    vec3 t = tops[i];
    stones = min(stones, sdCyl(p - vec3(t.x, (G + t.y) * 0.5, t.z), 0.18 + 0.02 * float(i), (t.y - G) * 0.5));
    if (i < 2) {
      vec3 n = tops[i + 1];
      for (int k = 1; k < 8; k++) {
        float s = float(k) / 8.;
        vec3 c = mix(t, n, s) + vec3(0., 0.05 + sin(s * 3.1416) * 0.3, 0.);
        path = min(path, length(p - c) - 0.022);
      }
    }
  }
  float token = length(p - (tops[2] + vec3(0., 0.08, 0.))) - 0.07;
  return U(U(vec2(stones, 1.), vec2(path, 10.)), vec2(token, 5.));
}

// WAIT FOR ADMIN: an hourglass running.
vec2 waitForAdmin(vec3 p) {
  vec3 q = p - vec3(0., -0.05, 0.);
  q.xz = rot(0.3) * q.xz;
  float y = q.y;
  float r = 0.06 + 0.22 * pow(abs(y) / 0.42, 1.4);
  float glass = abs(length(q.xz) - r) - 0.012;
  glass = max(glass, abs(y) - 0.42);
  float caps = min(sdCyl(q - vec3(0., 0.47, 0.), 0.33, 0.04), sdCyl(q - vec3(0., -0.47, 0.), 0.33, 0.04));
  vec3 pp = vec3(abs(q.x), q.y, abs(q.z));
  float posts = sdCap(pp, vec3(0.26, -0.45, 0.26), vec3(0.26, 0.45, 0.26), 0.025);
  float sandTop = max(length(q.xz) - r + 0.015, max(y - 0.16, -y));
  float sandBot = max(length(q.xz) - r + 0.015, max(-0.42 - y, y + 0.42 - 0.18 * (1. - smoothstep(0., 0.28, length(q.xz)))));
  float stream = sdCap(q, vec3(0., 0.02, 0.), vec3(0., -0.3, 0.), 0.008);
  return U(U(vec2(glass, 2.), vec2(min(caps, posts), 3.)), vec2(min(min(sandTop, sandBot), stream), 4.));
}

// ---- The region breach deck (addendum 05). Its ids start with r-; the
// cards that match an earlier picture reuse that scene in bake.cjs.

// SSH TUNNEL: a pipe that dives into the ground and comes up far away.
vec2 sshTunnel(vec3 p) {
  p.xz = rot(0.5) * p.xz;
  float pipe = 1e5, rings = 1e5;
  for (int i = 0; i < 2; i++) {
    float s = float(i) * 2. - 1.;
    vec3 q = p - vec3(s * 0.65, G, 0.);
    q.x *= s;
    vec2 b = vec2(q.x - 0.0, q.y - 0.0);
    float arc = q.x > -0.35 ? length(vec2(length(vec2(q.x + 0.35, q.y)) - 0.35, q.z)) - 0.09 : 1e5;
    float up = sdCap(q, vec3(-0.7, 0., 0.), vec3(-0.7, 0.55, 0.), 0.09);
    arc = q.y < 0. ? 1e5 : arc;
    pipe = min(pipe, min(up, max(arc, -q.x - 0.35 > 0. ? 1e5 : 0.)));
    rings = min(rings, sdTorus(q - vec3(-0.7, 0.55, 0.), 0.1, 0.025));
    rings = min(rings, sdCyl(q - vec3(0.0, 0.02, 0.), 0.16, 0.02));
  }
  float glow = length(p - vec3(-0.05, G + 0.03, 0.)) - 0.0;
  float lamp = 1e5;
  for (int i = 0; i < 2; i++) lamp = min(lamp, sdCyl(p - vec3(float(i) * 1.3 - 0.65, G + 0.035, 0.), 0.12, 0.012));
  return U(U(vec2(pipe, 2.), vec2(rings, 1.)), vec2(lamp, 5.));
}

// EXPLOIT: a crowbar levering open a hatch, light spilling out.
vec2 exploit(vec3 p) {
  p.xz = rot(0.4) * p.xz;
  vec3 q = p - vec3(0., G, 0.);
  float frame = sdRBox(q - vec3(0., 0.04, 0.), vec3(0.5, 0.04, 0.4), 0.02);
  frame = max(frame, -sdBox(q - vec3(0., 0.05, 0.), vec3(0.4, 0.06, 0.3)));
  vec3 h = q - vec3(0., 0.08, -0.3);
  h.yz = rot(-0.6) * h.yz;
  float hatch = sdRBox(h - vec3(0., 0., 0.3), vec3(0.4, 0.025, 0.3), 0.01);
  float lightD = sdBox(q - vec3(0., 0.03, 0.), vec3(0.4, 0.01, 0.3));
  vec3 c = q - vec3(0.15, 0.22, 0.25);
  c.xy = rot(-0.5) * c.xy; c.xz = rot(0.4) * c.xz;
  float bar = sdCap(c, vec3(-0.6, 0., 0.), vec3(0.25, 0., 0.), 0.03);
  bar = min(bar, sdCap(c, vec3(0.25, 0., 0.), vec3(0.33, -0.1, 0.), 0.03));
  return U(U(vec2(frame, 1.), vec2(hatch, 3.)), U(vec2(lightD, 5.), vec2(bar, 2.)));
}

// KILL -9: a big switch thrown to OFF, a dead lamp beside it.
vec2 kill9(vec3 p) {
  p.xz = rot(0.35) * p.xz;
  vec3 q = p - vec3(0., G, 0.);
  float box = sdRBox(q - vec3(0., 0.45, -0.1), vec3(0.32, 0.45, 0.12), 0.03);
  float plate = sdRBox(q - vec3(0., 0.5, 0.03), vec3(0.18, 0.28, 0.02), 0.01);
  vec3 l = q - vec3(0., 0.5, 0.06);
  l.yz = rot(-0.9) * l.yz;
  float lever = sdCap(l, vec3(0.), vec3(0., -0.35, 0.), 0.03);
  float knob = length(l - vec3(0., -0.37, 0.)) - 0.07;
  float pivotD = sdCyl(vec3(q.x, q.z - 0.06, q.y - 0.5), 0.05, 0.08);
  float lamp = length(q - vec3(0.55, 0.12, 0.1)) - 0.1;
  float lampBase = sdCyl(q - vec3(0.55, 0.02, 0.1), 0.08, 0.02);
  float cable = sdCap(q, vec3(0.3, 0.1, -0.05), vec3(0.5, 0.03, 0.1), 0.015);
  vec2 r = U(vec2(box, 1.), vec2(plate, 8.));
  r = U(r, vec2(min(lever, pivotD), 2.));
  r = U(r, vec2(knob, 4.));
  return U(r, vec2(min(min(lamp, lampBase), cable), 3.));
}

// ROOTKIT: a box sunk into the ground, roots spreading under it.
vec2 rootkit(vec3 p) {
  p.xz = rot(0.5) * p.xz;
  float box = sdRBox(p - vec3(0., G + 0.18, 0.), vec3(0.25, 0.2, 0.25), 0.02);
  float roots = 1e5;
  for (int i = 0; i < 7; i++) {
    float f = float(i), a = f * 0.9 + 0.3;
    vec3 a0 = vec3(cos(a) * 0.15, G + 0.02, sin(a) * 0.15);
    vec3 a1 = vec3(cos(a) * 0.5, G + 0.03, sin(a) * 0.5 + 0.05 * sin(f));
    vec3 a2 = vec3(cos(a + 0.3) * 0.9, G + 0.02, sin(a + 0.3) * 0.85);
    roots = min(roots, min(sdCap(p, a0, a1, 0.035), sdCap(p, a1, a2, 0.02)));
  }
  float glowD = 1e5;
  for (int i = 0; i < 7; i++) {
    float a = float(i) * 0.9 + 0.6;
    glowD = min(glowD, length(p - vec3(cos(a) * 0.9, G + 0.03, sin(a) * 0.85)) - 0.03);
  }
  return U(U(vec2(box, 1.), vec2(roots, 3.)), vec2(glowD, 5.));
}

// WORM: a segmented worm, rearing, its head lit.
vec2 worm(vec3 p) {
  p.xz = rot(0.3) * p.xz;
  float body = 1e5;
  vec3 prev = vec3(-0.8, G + 0.09, 0.2);
  for (int i = 1; i < 11; i++) {
    float t = float(i) / 10.;
    vec3 c = vec3(-0.8 + t * 1.2, G + 0.09 + pow(t, 3.) * 0.6, 0.2 * cos(t * 6.) - 0.05);
    body = min(body, length(p - c) - (0.08 + 0.02 * sin(t * 3.14)));
    prev = c;
  }
  float head = length(p - prev - vec3(0.06, 0.05, 0.)) - 0.11;
  float eyes = length(vec3(p.x - prev.x - 0.14, p.y - prev.y - 0.09, abs(p.z - prev.z) - 0.05)) - 0.022;
  return U(U(vec2(body, 4.), vec2(head, 4.)), vec2(eyes, 5.));
}

// ZERO DAY: lightning striking a chip.
vec2 zeroDay(vec3 p) {
  p.xz = rot(0.4) * p.xz;
  vec3 c = p - vec3(0., G + 0.06, 0.);
  float chip = sdRBox(c, vec3(0.38, 0.05, 0.38), 0.01);
  vec3 pc = vec3(mod(c.x + 0.06, 0.12) - 0.06, c.y + 0.02, abs(c.z) - 0.42);
  float pins = max(sdBox(pc, vec3(0.025, 0.015, 0.05)), abs(c.x) - 0.34);
  vec3 pz = vec3(abs(c.x) - 0.42, c.y + 0.02, mod(c.z + 0.06, 0.12) - 0.06);
  pins = min(pins, max(sdBox(pz, vec3(0.05, 0.015, 0.025)), abs(c.z) - 0.34));
  vec3 pts[6] = vec3[6](vec3(-0.25, 1.1, -0.1), vec3(0.05, 0.75, 0.), vec3(-0.12, 0.6, 0.05), vec3(0.12, 0.3, 0.), vec3(-0.04, 0.2, 0.02), vec3(0.03, G + 0.11, 0.));
  float bolt = 1e5;
  for (int i = 0; i < 5; i++) bolt = min(bolt, sdCap(p, pts[i], pts[i + 1], 0.025));
  float burn = sdCyl(c - vec3(0.03, 0.05, 0.), 0.1, 0.006);
  return U(U(vec2(chip, 3.), vec2(pins, 2.)), vec2(min(bolt, burn), 5.));
}

// FINGERPRINT: a print on a glass pad, its ridges lit by a scan line.
vec2 fingerprint(vec3 p) {
  vec3 q = p - vec3(0., -0.05, 0.);
  q.yz = rot(0.9) * q.yz;
  float pad = sdRBox(q, vec3(0.6, 0.04, 0.45), 0.03);
  vec2 f = q.xz * vec2(1., 1.25);
  float ridge = abs(fract(length(f + vec2(0.05 * sin(f.y * 6.), 0.)) * 18.) - 0.5);
  float print = max(max(sdEll(vec3(f.x, q.y - 0.04, f.y), vec3(0.3, 0.02, 0.38)), (ridge - 0.22) * 0.03), -(q.y - 0.035));
  float scan = sdBox(q - vec3(0., 0.05, 0.1), vec3(0.58, 0.008, 0.012));
  return U(U(vec2(pad, 2.), vec2(print, 4.)), vec2(scan, 5.));
}
