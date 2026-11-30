// Bakes the beta card art: renders each scene in scenes.glsl to a greyscale
// PNG in godot/project/art/<deck>/, and the glyph atlas the card art shader
// rains with to godot/project/art/glyphs.png. See README.md.
//
// Usage, from the repository root:
//   node Tools/card-art/bake.cjs [card-id ...]
// With no ids it bakes every card of every deck and the atlas. An id names
// a card in either deck.
"use strict";
const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");

const repo = path.resolve(__dirname, "../..");
const artDir = path.join(repo, "godot/project/art");
const atlasPath = path.join(repo, "godot/project/art/glyphs.png");

// For each deck, its folder under godot/project/art/: each card id, and the
// scene function that draws it. A breach card with no entry here uses the
// contract card of the same id (CardArtView looks in breach/, then cards/).
const CONTRACT = {
  "brute": "brute",
  "overflow": "overflow",
  "stack-smash": "stackSmash",
  "sudo": "sudo",
  "setuid": "setuid",
  "inject": "inject",
  "phish": "phish",
  "forkbomb": "forkbomb",
  "dictionary": "dictionary",
  "proxy": "proxy",
  "proxy-chain": "proxyChain",
  "spoof": "spoof",
  "honeypot": "honeypot",
  "probe": "probe",
  "grep": "grep",
  "cron": "cron",
  "defrag": "defrag",
  "sniffer": "sniffer",
  "firewall-dmn": "firewall",
  "keylogger": "keylogger",
  "cloak": "cloak",
  "payload": "payload",
  "corrupt-sector": "corruptSector",
  "tracer": "tracer",
  "compress": "compress",
  "scrub": "scrub",
  "ghost-dmn": "ghost",
  "null-route": "nullRoute",
};
const BREACH = {
  "nmap": "nmap",
  "ftp-anon": "ftpAnon",
  "smb-null": "smbNull",
  "telnet": "telnet",
  "web-shell": "webShell",
  "port-knock": "portKnock",
  "brute-force": "bruteForce",
  "rainbow-table": "rainbowTable",
  "botnet": "botnet",
  "password-reuse": "passwordReuse",
  "pivot": "pivot",
  "sudo-misuse": "sudoMisuse",
  "kernel-exploit": "kernelExploit",
  "token-forge": "tokenForge",
  "trust-hop": "trustHop",
  "wait-for-admin": "waitForAdmin",
};
// The region breach's cards (addendum 05) sit in breach/ too. Five reuse a
// scene from another deck.
const REGIONS = {
  "r-brute": "bruteForce",
  "r-tunnel": "sshTunnel",
  "r-exploit": "exploit",
  "r-kill": "kill9",
  "r-phish": "phish",
  "r-keylogger": "keylogger",
  "r-rootkit": "rootkit",
  "r-worm": "worm",
  "r-ghost": "ghost",
  "r-zero-day": "zeroDay",
  "r-fingerprint": "fingerprint",
  "r-sniffer": "sniffer",
};
const DECKS = { cards: CONTRACT, breach: { ...BREACH, ...REGIONS } };

// The size of a baked picture: twice the card's art window in Godot.
const WIDTH = 368, HEIGHT = 220, SUPERSAMPLE = 2;

// A 5x7 pixel font for the glyph rain: each glyph is seven rows of five bits.
const GLYPHS = [
  [0x0E, 0x11, 0x13, 0x15, 0x19, 0x11, 0x0E], [0x04, 0x0C, 0x04, 0x04, 0x04, 0x04, 0x0E],
  [0x0E, 0x11, 0x01, 0x02, 0x04, 0x08, 0x1F], [0x1F, 0x02, 0x04, 0x02, 0x01, 0x11, 0x0E],
  [0x02, 0x06, 0x0A, 0x12, 0x1F, 0x02, 0x02], [0x1F, 0x10, 0x1E, 0x01, 0x01, 0x11, 0x0E],
  [0x06, 0x08, 0x10, 0x1E, 0x11, 0x11, 0x0E], [0x1F, 0x01, 0x02, 0x04, 0x08, 0x08, 0x08],
  [0x0E, 0x11, 0x11, 0x0E, 0x11, 0x11, 0x0E], [0x0E, 0x11, 0x11, 0x0F, 0x01, 0x02, 0x0C],
  [0x0E, 0x11, 0x11, 0x1F, 0x11, 0x11, 0x11], [0x1E, 0x11, 0x11, 0x1E, 0x11, 0x11, 0x1E],
  [0x0E, 0x11, 0x10, 0x10, 0x10, 0x11, 0x0E], [0x1C, 0x12, 0x11, 0x11, 0x11, 0x12, 0x1C],
  [0x1F, 0x10, 0x10, 0x1E, 0x10, 0x10, 0x1F], [0x1F, 0x10, 0x10, 0x1E, 0x10, 0x10, 0x10],
  [0x0A, 0x0A, 0x1F, 0x0A, 0x1F, 0x0A, 0x0A], [0x04, 0x0F, 0x14, 0x0E, 0x05, 0x1E, 0x04],
  [0x18, 0x19, 0x02, 0x04, 0x08, 0x13, 0x03], [0x0C, 0x12, 0x14, 0x08, 0x15, 0x12, 0x0D],
  [0x00, 0x04, 0x15, 0x0E, 0x15, 0x04, 0x00], [0x00, 0x04, 0x04, 0x1F, 0x04, 0x04, 0x00],
  [0x00, 0x00, 0x1F, 0x00, 0x1F, 0x00, 0x00], [0x02, 0x04, 0x08, 0x10, 0x08, 0x04, 0x02],
  [0x08, 0x04, 0x02, 0x01, 0x02, 0x04, 0x08], [0x00, 0x01, 0x02, 0x04, 0x08, 0x10, 0x00],
  [0x00, 0x10, 0x08, 0x04, 0x02, 0x01, 0x00], [0x04, 0x04, 0x04, 0x04, 0x04, 0x04, 0x04],
  [0x0E, 0x11, 0x01, 0x0D, 0x15, 0x15, 0x0E], [0x11, 0x11, 0x0A, 0x04, 0x0A, 0x11, 0x11],
  [0x11, 0x12, 0x14, 0x18, 0x14, 0x12, 0x11], [0x1F, 0x01, 0x02, 0x04, 0x08, 0x10, 0x1F],
];
// Atlas layout: 16 columns by 2 rows of 32x48 cells, each glyph drawn at 4x.
const ATLAS = { cols: 16, rows: 2, cellW: 32, cellH: 48, scale: 4 };

function fragmentShader(sceneSource, fn) {
  return `#version 300 es
precision highp float;
out vec4 o;
uniform vec2 uRes;
${sceneSource}
vec2 map(vec3 p) { vec2 r = vec2(p.y - G, 0.); vec2 s = ${fn}(p); return s.x < r.x ? s : r; }
vec3 calcN(vec3 p) { const vec2 e = vec2(1., -1.) * 0.0012;
  return normalize(e.xyy * map(p + e.xyy).x + e.yyx * map(p + e.yyx).x + e.yxy * map(p + e.yxy).x + e.xxx * map(p + e.xxx).x); }
float shadow(vec3 ro, vec3 rd) { float res = 1., t = 0.02;
  for (int i = 0; i < 48; i++) { float h = map(ro + rd * t).x; res = min(res, 10. * h / t); t += clamp(h, 0.01, 0.15); if (res < 0.002 || t > 4.) break; }
  return clamp(res, 0., 1.); }
float ao(vec3 p, vec3 n) { float oc = 0., s = 1.;
  for (int i = 1; i <= 5; i++) { float h = 0.03 * float(i); oc += (h - map(p + n * h).x) * s; s *= 0.7; }
  return clamp(1. - 2.5 * oc, 0., 1.); }
void main() {
  vec2 fc = gl_FragCoord.xy;
  vec2 uv = (fc - 0.5 * uRes) / uRes.y;
  vec3 ro = vec3(0., 0.55, 3.2);
  vec3 ww = normalize(-ro), uu = normalize(cross(ww, vec3(0., 1., 0.))), vv = cross(uu, ww);
  vec3 rd = normalize(uv.x * uu + uv.y * vv + 1.6 * ww);
  float t = 0.; vec2 h = vec2(1., 0.); bool hit = false;
  for (int i = 0; i < 200; i++) { h = map(ro + rd * t); if (h.x < 0.0007) { hit = true; break; } t += h.x * 0.9; if (t > 14.) break; }
  float bg = 0.03 + 0.06 * (1. - length(uv));
  float lum = bg;
  if (hit) {
    vec3 p = ro + rd * t; vec3 n = calcN(p);
    vec3 L = normalize(vec3(-0.6, 0.9, 0.5));
    float dif = clamp(dot(n, L), 0., 1.);
    float sh = shadow(p + n * 0.003, L);
    float occ = ao(p, n);
    vec3 hv = normalize(L - rd);
    float m = h.y, base = 0.6, shin = 32., spec = 0., emiss = 0.;
    if (m < 0.5) { vec2 g = abs(fract(p.xz * 2.) - 0.5); base = 0.3 + smoothstep(0.46, 0.5, max(g.x, g.y)) * 0.18; }
    else if (m < 1.5) { vec3 k = floor(p * vec3(240., 3., 240.)); base = 0.52 * (0.92 + 0.16 * fract(sin(dot(k, vec3(12.9, 78.2, 37.7))) * 43758.5)); shin = 40.; spec = 0.7; }
    else if (m < 2.5) { base = 0.7; shin = 90.; spec = 1.3; }
    else if (m < 3.5) { base = 0.6; }
    else if (m < 4.5) { base = 0.78; shin = 24.; spec = 0.5; }
    else if (m < 5.5) { emiss = 1.; base = 0.3; }
    else if (m < 6.5) { base = 0.8 * (0.72 + 0.28 * step(0.45, fract(p.z * 18.))); }
    else if (m < 7.5) { base = step(0.5, fract((p.x + p.y) * 3.)) > 0.5 ? 0.85 : 0.18; spec = 0.3; }
    else if (m < 8.5) { base = 0.08; }
    else { base = 0.85; emiss = 0.25; spec = 0.6; shin = 60.; }
    spec *= pow(clamp(dot(n, hv), 0., 1.), shin) * sh;
    float fill = clamp(0.5 + 0.5 * dot(n, normalize(vec3(0.7, 0.2, 0.6))), 0., 1.) * 0.18;
    float rim = m < 0.5 ? 0. : pow(clamp(1. + dot(n, rd), 0., 1.), 3.) * 0.4;
    lum = base * (dif * sh * 0.95 + fill) * occ + spec + rim * occ + emiss;
    if (m < 0.5) lum = mix(bg, lum, exp(-0.035 * t * t));
  }
  lum *= 1. - 0.3 * dot(uv * vec2(0.55, 1.), uv * vec2(0.55, 1.));
  float v = pow(clamp(lum, 0., 1.), 1. / 1.1);
  o = vec4(v, v, v, 1.);
}`;
}

const PAGE = `<!doctype html><canvas id="gl"></canvas><canvas id="out"></canvas><script>
const W = ${WIDTH}, H = ${HEIGHT}, S = ${SUPERSAMPLE};
const gl = document.getElementById("gl").getContext("webgl2", { preserveDrawingBuffer: true });
gl.canvas.width = W * S; gl.canvas.height = H * S;
const VS = "#version 300 es\\nin vec2 a; void main(){ gl_Position = vec4(a, 0., 1.); }";
const buf = gl.createBuffer(); gl.bindBuffer(gl.ARRAY_BUFFER, buf);
gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([-1, -1, 3, -1, -1, 3]), gl.STATIC_DRAW);
function shader(type, src) { const s = gl.createShader(type); gl.shaderSource(s, src); gl.compileShader(s);
  if (!gl.getShaderParameter(s, gl.COMPILE_STATUS)) throw new Error(gl.getShaderInfoLog(s)); return s; }
window.render = (fs) => {
  const p = gl.createProgram();
  gl.attachShader(p, shader(gl.VERTEX_SHADER, VS)); gl.attachShader(p, shader(gl.FRAGMENT_SHADER, fs));
  gl.bindAttribLocation(p, 0, "a"); gl.linkProgram(p);
  if (!gl.getProgramParameter(p, gl.LINK_STATUS)) throw new Error(gl.getProgramInfoLog(p));
  gl.useProgram(p); gl.enableVertexAttribArray(0); gl.vertexAttribPointer(0, 2, gl.FLOAT, false, 0, 0);
  gl.uniform2f(gl.getUniformLocation(p, "uRes"), W * S, H * S);
  gl.viewport(0, 0, W * S, H * S); gl.drawArrays(gl.TRIANGLES, 0, 3); gl.finish();
  const out = document.getElementById("out"); out.width = W; out.height = H;
  const x = out.getContext("2d"); x.imageSmoothingQuality = "high";
  x.drawImage(gl.canvas, 0, 0, W, H);
  return out.toDataURL("image/png");
};
window.atlas = (glyphs, a) => {
  const c = document.createElement("canvas"); c.width = a.cols * a.cellW; c.height = a.rows * a.cellH;
  const x = c.getContext("2d"); x.fillStyle = "#000"; x.fillRect(0, 0, c.width, c.height); x.fillStyle = "#fff";
  glyphs.forEach((rows, i) => {
    const ox = (i % a.cols) * a.cellW + (a.cellW - 5 * a.scale) / 2, oy = Math.floor(i / a.cols) * a.cellH + (a.cellH - 7 * a.scale) / 2;
    rows.forEach((bits, r) => { for (let col = 0; col < 5; col++) if (bits & (16 >> col)) x.fillRect(ox + col * a.scale, oy + r * a.scale, a.scale, a.scale); });
  });
  return c.toDataURL("image/png");
};
</script>`;

function save(file, dataURL) {
  fs.writeFileSync(file, Buffer.from(dataURL.split(",")[1], "base64"));
  console.log("bake: " + path.relative(repo, file));
}

(async () => {
  const wanted = process.argv.slice(2);
  for (const id of wanted) {
    if (!Object.values(DECKS).some((deck) => deck[id])) { console.error("bake: no scene for card " + id); process.exit(1); }
  }
  const scenes = fs.readFileSync(path.join(__dirname, "scenes.glsl"), "utf8");
  const browser = await chromium.launch();
  const page = await browser.newPage();
  await page.setContent(PAGE);
  for (const [folder, deck] of Object.entries(DECKS)) {
    const outDir = path.join(artDir, folder);
    fs.mkdirSync(outDir, { recursive: true });
    for (const [id, fn] of Object.entries(deck)) {
      if (wanted.length && !wanted.includes(id)) continue;
      save(path.join(outDir, id + ".png"), await page.evaluate((src) => window.render(src), fragmentShader(scenes, fn)));
    }
  }
  if (!wanted.length) save(atlasPath, await page.evaluate(([g, a]) => window.atlas(g, a), [GLYPHS, ATLAS]));
  await browser.close();
})().catch((e) => { console.error(e); process.exit(1); });
