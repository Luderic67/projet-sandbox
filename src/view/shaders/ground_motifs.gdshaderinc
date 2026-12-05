// Ground motifs of palier 1c (ADR-0014 §1), ported from docs/maquettes/sols/*.html (WebGL2, world y down
// like Godot 2D). Each takes the world position, the large (B) and fine (F) shade noises and the zoom detail
// factor, and returns the colour of the mockup. Needs hash12, vnoise, fbm, spot from ground.gdshader.

const vec2 LIGHT_DIR = vec2(0.6097, 0.7926); // normalize(1, 1.3): pointing away from the light (top left)
const vec3 L3 = vec3(-0.45, -0.58, 0.68);  // towards the light, from above
const vec3 SNOW_LIT = vec3(0.95, 0.95, 0.93);
const vec3 SNOW_SHADOW = vec3(0.64, 0.71, 0.83);

vec3 voroR(vec2 x, out vec2 rn) {
  vec2 n = floor(x), f = fract(x);
  float F1 = 8.0, F2 = 8.0, id = 0.0; rn = vec2(0.0);
  for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
    vec2 g = vec2(float(i), float(j)); vec2 c = n + g;
    vec2 r = g + vec2(hash12(c + 3.1), hash12(c + 9.7)) * 0.8 + 0.1 - f;
    float d = dot(r, r);
    if (d < F1) { F2 = F1; F1 = d; id = hash12(c + 5.5); rn = r; } else if (d < F2) { F2 = d; }
  }
  return vec3(sqrt(F1), sqrt(F2), id);
}
vec3 voro(vec2 x) { vec2 r; return voroR(x, r); }
float segDist(vec2 p, vec2 a, vec2 b, out float t) {
  vec2 pa = p - a, ba = b - a;
  t = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
  return length(pa - ba * t);
}
vec3 tint(vec3 c, float teinte) { float t = (teinte - 0.5) * 0.12; return c * vec3(1.0 + t, 1.0, 1.0 - t); }
vec2 rot(vec2 p, float a) { return vec2(cos(a) * p.x + sin(a) * p.y, -sin(a) * p.x + cos(a) * p.y); }
// fbm with each octave turned: for noise that a sharp threshold cuts into patches, where the lattices of a plain
// fbm show as straight edges.
float fbmTurned(vec2 x, float s, int octaves) {
  float f = 0.0, amp = 0.5;
  x = rot(x, 0.45);
  for (int i = 0; i < octaves; i++) {
    f += amp * vnoise(x, s + float(i) * 13.0);
    x = rot(x * 2.03, 0.83);
    amp *= 0.5;
  }
  return f / (1.0 - pow(0.5, float(octaves)));
}

vec3 terreBattue(vec2 wp, float B, float F, float detail) {
  vec3 base = vec3(124.0, 102.0, 74.0) / 255.0;
  float D = fbm(wp / 220.0, 71.0, 4);
  base = mix(base, base * vec3(1.16, 1.12, 1.04), smoothstep(0.55, 0.75, D) * 0.7);
  base = mix(base, base * vec3(0.80, 0.76, 0.74), (1.0 - smoothstep(0.25, 0.45, D)) * 0.6);
  float trod = smoothstep(0.55, 0.72, fbm(wp / 38.0, 44.0, 3));
  float g = detail * (1.0 - 0.6 * trod);
  float k = 0.86 + (B - 0.5) * 0.28 - trod * 0.06
    + (F - 0.5) * 0.18 * g
    + (vnoise(wp / 2.4, 19.0) - 0.5) * 0.07 * g
    + (hash12(floor(wp / 0.9) + 3.0) - 0.5) * 0.07 * g
    + spot(wp, 1.7, 31.0, 0.22) * 0.10 * g
    - spot(wp, 2.3, 37.0, 0.16) * 0.11 * g;
  return tint(base * k, 0.6);
}
vec3 terreCraquelee(vec2 wp, float B, float F, float detail) {
  vec3 base = vec3(138.0, 114.0, 82.0) / 255.0;
  float D = fbm(wp / 200.0, 73.0, 4);
  float dry = smoothstep(0.42, 0.6, D);
  base = mix(base * vec3(0.82, 0.78, 0.76), base, smoothstep(0.25, 0.5, D));
  vec2 wq = wp / 11.0 + (vec2(vnoise(wp / 16.0, 5.0), vnoise(wp / 16.0, 6.0)) - 0.5) * 1.2;
  vec3 vr = voro(wq);
  float edge = vr.y - vr.x;
  float crack = (1.0 - smoothstep(0.0, 0.05 + fwidth(edge), edge)) * dry;
  vec3 vr2 = voro(wq * 2.3 + 17.0);
  float e2 = vr2.y - vr2.x;
  float crack2 = (1.0 - smoothstep(0.0, 0.03 + fwidth(e2), e2)) * smoothstep(0.55, 0.75, D)
    * smoothstep(0.35, 0.6, vnoise(wp / 9.0, 12.0));
  float curl = (1.0 - smoothstep(0.0, 0.25, edge)) * 0.07 * dry;
  float k = 0.86 + (B - 0.5) * 0.22 + (F - 0.5) * 0.14 * detail + (vr.z - 0.5) * 0.10 * dry + curl * detail
    + (hash12(floor(wp / 0.9) + 5.0) - 0.5) * 0.06 * detail
    - crack * 0.38 - crack2 * 0.22 * detail;
  return tint(base * k, 0.62);
}
vec3 rocheDalles(vec2 wp, float B, float F, float detail) {
  vec3 base = vec3(128.0, 124.0, 116.0) / 255.0;
  float L = fbm(wp / 90.0, 801.0, 3);
  base = mix(base, base * vec3(0.94, 1.02, 0.92), smoothstep(0.5, 0.7, L) * 0.6);
  base = mix(base, base * vec3(1.07, 1.02, 0.94), (1.0 - smoothstep(0.3, 0.45, L)) * 0.5);
  vec2 rn;
  vec2 wq = wp / 26.0 + (vec2(vnoise(wp / 20.0, 803.0), vnoise(wp / 20.0, 804.0)) - 0.5) * 0.9;
  vec3 vr = voroR(wq, rn);
  float edge = vr.y - vr.x;
  float jm = smoothstep(0.3, 0.55, vnoise(wp / 12.0, 809.0));
  float joint = (1.0 - smoothstep(0.0, 0.012 + 0.02 * vnoise(wp / 5.0, 810.0) + fwidth(edge), edge)) * jm;
  float bevel = (1.0 - smoothstep(0.0, 0.12, edge)) * jm;
  float lit = dot(normalize(rn + 1e-5), LIGHT_DIR);
  base *= mix(vec3(1.03, 1.0, 0.96), vec3(0.97, 1.0, 1.03), vr.z);
  float k = 0.86 + (B - 0.5) * 0.18 + (vr.z - 0.5) * 0.10 * jm + (fbm(wp / 6.0, 812.0, 3) - 0.5) * 0.14 + bevel * lit * 0.12 * detail
    + (F - 0.5) * 0.12 * detail + (vnoise(wp / 1.6, 806.0) - 0.5) * 0.07 * detail
    + (hash12(floor(wp / 0.8) + 807.0) - 0.5) * 0.05 * detail
    - spot(wp, 2.2, 805.0, 0.10) * 0.14 * detail - joint * 0.45;
  return tint(base * k, 0.5);
}
vec3 sableRides(vec2 wp, float B, float F, float detail) {
  vec3 base = vec3(190.0, 170.0, 128.0) / 255.0;
  float D = fbm(wp / 160.0, 901.0, 4);
  vec2 dir = vec2(cos(0.5), sin(0.5));
  float ph = dot(wp, dir) / 3.2 + (fbm(wp / 70.0, 903.0, 3) - 0.5) * 14.0
    + (fbm(wp / 25.0, 905.0, 3) - 0.5) * 1.6 + (vnoise(wp / 6.0, 907.0) - 0.5) * 0.35;
  float t = fract(ph);
  float lee = smoothstep(0.72, 0.8, t) * (1.0 - smoothstep(0.96, 1.0, t));
  float wind = 1.0 - lee;
  float sl0 = dot(dir, LIGHT_DIR);
  float sl = sign(sl0) * max(abs(sl0), 0.6);
  float shade = wind * sl * 0.07 - lee * sl * 0.2;
  float rp = clamp(smoothstep(0.3, 0.6, vnoise(wp / 40.0, 909.0)) + 0.35, 0.0, 1.0);
  float rf = 1.0 - smoothstep(0.2, 0.45, fwidth(ph));
  float trough = (1.0 - smoothstep(0.0, 0.12, t)) * rp * rf;
  float k = 0.9 + (D - 0.5) * 0.22 + (B - 0.5) * 0.08 + shade * rp * rf - trough * 0.04
    + (vnoise(wp / 0.5, 917.0) - 0.5) * 0.06 * detail
    - spot(wp, 0.9, 911.0, 0.10 + 0.25 * trough) * 0.18 * detail + spot(wp, 0.7, 913.0, 0.2) * 0.07 * detail;
  return tint(base * k, 0.6);
}
vec3 sableFin(vec2 wp, float B, float F, float detail) {
  vec3 base = vec3(200.0, 183.0, 144.0) / 255.0;
  // damp patches: the threshold below brings out the square lattice of the noise, so every octave is turned
  // (the lattices no longer line up: curved edges instead of straight ones)
  float D = fbmTurned(wp / 120.0, 931.0, 4);
  base = mix(base, base * vec3(0.80, 0.78, 0.77), (1.0 - smoothstep(0.25, 0.42, D)) * 0.8);
  vec2 wn = normalize(WIND);
  vec2 wpp = vec2(-wn.y, wn.x);
  float streak = fbm(vec2(dot(wp, wn) / 30.0, dot(wp, wpp) / 2.5), 933.0, 3);
  vec3 grain = vec3(1.0) - vec3(0.4, 0.42, 0.45) * spot(wp, 0.8, 935.0, 0.07) * detail
    + vec3(0.12, 0.1, 0.08) * spot(wp, 0.7, 936.0, 0.12) * detail + vec3(0.1, -0.03, -0.04) * spot(wp, 0.75, 938.0, 0.06) * detail;
  float k = 0.93 + (B - 0.5) * 0.12 + (streak - 0.5) * 0.1 + (F - 0.5) * 0.05 * detail
    + (vnoise(wp / 0.6, 937.0) - 0.5) * 0.05 * detail;
  return tint(base * grain * k, 0.58);
}
float mudH(vec2 wp, float s) { return fbm(wp / 9.0, s, 2) * 0.88 + vnoise(wp / 4.0, s + 50.0) * 0.12; }
vec3 mudNormal(vec2 wp, float s, float relief, out float h) {
  h = mudH(wp, s);
  float e = 0.4;
  vec2 g = vec2(mudH(wp + vec2(e, 0.0), s) - h, mudH(wp + vec2(0.0, e), s) - h) / e;
  return normalize(vec3(-g * relief, 1.0));
}
float specOf(vec3 nrm, float power) {
  vec3 hv = normalize(normalize(L3) + vec3(0.0, 0.0, 1.0));
  return pow(clamp(dot(nrm, hv), 0.0, 1.0), power);
}
float churnH(vec2 wp) {
  float r1 = 1.0 - abs(vnoise(wp / 4.0, 1121.0) * 2.0 - 1.0);
  float r2 = 1.0 - abs(vnoise(wp / 2.0 + 7.0, 1122.0) * 2.0 - 1.0);
  return r1 * 0.65 + r2 * 0.35;
}
vec3 boueRetournee(vec2 wp, float B, float F, float detail) {
  vec3 base = vec3(98.0, 78.0, 56.0) / 255.0;
  float D = fbm(wp / 140.0, 1125.0, 4);
  float churn = 0.25 + 0.75 * smoothstep(0.38, 0.6, fbm(wp / 35.0, 1127.0, 3));
  vec2 w = wp + (vec2(vnoise(wp / 6.0, 1128.0), vnoise(wp / 6.0, 1129.0)) - 0.5) * 3.0;
  float h = churnH(w);
  float e = 0.25;
  vec2 g = vec2(churnH(w + vec2(e, 0.0)) - h, churnH(w + vec2(0.0, e)) - h) / e;
  vec3 nrm = normalize(vec3(-g * 0.9 * churn * detail, 1.0));
  float lit = dot(nrm, normalize(L3)) - 0.70;
  float trough = (1.0 - smoothstep(0.25, 0.55, h)) * churn;
  float k = 0.86 + (D - 0.5) * 0.22 + (B - 0.5) * 0.1 + lit * 0.8 - trough * 0.14 * detail
    + (F - 0.5) * 0.08 * detail + (vnoise(wp / 0.5, 1131.0) - 0.5) * 0.05 * detail;
  vec3 c = base * k;
  c = mix(c, c * vec3(0.82, 0.80, 0.80), trough * 0.6);
  c += vec3(0.45, 0.47, 0.48) * specOf(nrm, 30.0) * trough * 0.35 * detail;
  return tint(c, 0.42);
}
vec3 boueArgile(vec2 wp, float B, float F, float detail) {
  vec3 base = vec3(116.0, 104.0, 86.0) / 255.0;
  float D = fbm(wp / 120.0, 1141.0, 4);
  base = mix(base, base * vec3(1.10, 0.97, 0.82), smoothstep(0.5, 0.72, D) * 0.7);
  float dry = smoothstep(0.56, 0.7, fbm(wp / 45.0, 1143.0, 3));
  base = mix(base, base * vec3(1.16, 1.14, 1.10), dry);
  float h; vec3 nrm = mudNormal(wp * 0.6, 1145.0, 2.0 * detail, h);
  float lit = dot(nrm, normalize(L3)) - 0.70;
  float spec = specOf(nrm, 26.0) * (1.0 - dry);
  vec2 sd = normalize(vec2(1.0, 0.35));
  vec2 pd = vec2(-sd.y, sd.x);
  vec2 sw = wp + vec2(0.0, (fbm(wp / 40.0, 1147.0, 2) - 0.5) * 30.0);
  float streak = fbm(vec2(dot(sw, sd) / 16.0, dot(sw, pd) / 1.1), 1148.0, 3);
  vec2 wq = wp / 4.5 + (vec2(vnoise(wp / 7.0, 1149.0), vnoise(wp / 7.0, 1150.0)) - 0.5) * 1.1;
  vec3 vr = voro(wq);
  float edge = vr.y - vr.x;
  float crack = (1.0 - smoothstep(0.0, 0.04 + fwidth(edge), edge)) * smoothstep(0.2, 0.8, dry);
  float k = 0.9 + (D - 0.5) * 0.16 + (B - 0.5) * 0.1 + lit * 0.6 + (streak - 0.5) * 0.12 * detail * (1.0 - dry)
    + (vr.z - 0.5) * 0.06 * dry * detail - crack * 0.3 * detail + (vnoise(wp / 0.6, 1151.0) - 0.5) * 0.03 * detail;
  vec3 c = base * k + vec3(0.55, 0.57, 0.58) * spec * 0.22 * detail;
  return tint(c, 0.5);
}
vec3 snowShade(vec3 nrm) {
  float lit = clamp(dot(nrm, normalize(L3)), 0.0, 1.0);
  return mix(SNOW_SHADOW, SNOW_LIT, smoothstep(0.3, 0.85, lit));
}
float powderH(vec2 wp) { return fbm(wp / 16.0, 1501.0, 3) * 0.9 + vnoise(wp / 5.0, 1502.0) * 0.1; }
float sparkle(vec2 wp, float detail) {
  float g = spot(wp, 0.55, 1505.0, 0.05) * smoothstep(0.55, 0.8, vnoise(wp / 6.0, 1506.0));
  return g * detail;
}
vec3 neigePoudreuse(vec2 wp, float B, float F, float detail) {
  float h = powderH(wp);
  float e = 0.5;
  vec2 g = vec2(powderH(wp + vec2(e, 0.0)) - h, powderH(wp + vec2(0.0, e)) - h) / e;
  vec3 nrm = normalize(vec3(-g * 5.0 * (0.4 + 0.6 * detail), 1.0));
  float D = fbm(wp / 180.0, 1503.0, 4);
  vec3 c = snowShade(nrm) * (0.98 + (D - 0.5) * 0.05 + (B - 0.5) * 0.04)
    * (1.0 + (vnoise(wp / 0.6, 1504.0) - 0.5) * 0.025 * detail);
  c += vec3(0.08, 0.08, 0.1) * sparkle(wp, detail) * 3.0;
  return c;
}
vec3 neigeSoufflee(vec2 wp, float B, float F, float detail) {
  vec2 dir = normalize(vec2(0.85, 0.53));
  float ph = dot(wp, dir) / 6.5 + (fbm(wp / 80.0, 1511.0, 3) - 0.5) * 12.0
    + (fbm(wp / 22.0, 1512.0, 3) - 0.5) * 1.4;
  float t = fract(ph);
  // gentle rise on the wind side, sharp crest, shadowed lee
  float lee = smoothstep(0.74, 0.80, t) * (1.0 - smoothstep(0.80, 1.0, t));
  float crest = smoothstep(0.45, 0.74, t) * (1.0 - smoothstep(0.74, 0.77, t));
  float sl0 = dot(dir, LIGHT_DIR);
  float sl = sign(sl0) * max(abs(sl0), 0.6);
  float rp = clamp(smoothstep(0.25, 0.7, fbm(wp / 50.0, 1513.0, 3)) * 1.1, 0.0, 1.0);
  float rf = 1.0 - smoothstep(0.2, 0.45, fwidth(ph));
  float shadow = clamp(lee * sl * 1.6, 0.0, 1.0) * rp * rf;
  float litUp = clamp(-lee * sl * 1.2, 0.0, 1.0) * rp * rf + crest * 0.4 * rp * rf;
  vec3 c = mix(SNOW_LIT * 0.97, SNOW_SHADOW, shadow * 0.55);
  c = mix(c, vec3(1.0), litUp * 0.3);
  vec2 pd = vec2(-dir.y, dir.x);
  float streak = fbm(vec2(dot(wp, dir) / 1.2, dot(wp, pd) / 18.0), 1514.0, 3);
  float D = fbm(wp / 150.0, 1515.0, 4);
  c *= 0.99 + (D - 0.5) * 0.08 + (B - 0.5) * 0.04 + (streak - 0.5) * 0.06 * detail;
  c = mix(c, c * vec3(0.92, 0.95, 1.0), (1.0 - smoothstep(0.3, 0.45, D)) * 0.6);
  c += vec3(0.07, 0.07, 0.09) * sparkle(wp, detail) * 2.0;
  return c;
}
vec3 neigeTassee(vec2 wp, float B, float F, float detail) {
  vec3 packed = vec3(0.84, 0.85, 0.85);
  float D = fbm(wp / 140.0, 1521.0, 4);
  packed *= 0.97 + (D - 0.5) * 0.1 + (B - 0.5) * 0.05;
  packed = mix(packed, packed * vec3(0.96, 0.94, 0.90), smoothstep(0.55, 0.75, fbm(wp / 50.0, 1522.0, 3)) * 0.7);
  vec2 wq = wp / 6.0 + (vec2(vnoise(wp / 9.0, 1523.0), vnoise(wp / 9.0, 1524.0)) - 0.5) * 1.0;
  vec3 vr = voro(wq);
  float edge = vr.y - vr.x;
  float seam = (1.0 - smoothstep(0.0, 0.06 + fwidth(edge), edge));
  vec3 c = packed * (1.0 + (vr.z - 0.5) * 0.025 * detail - seam * 0.025 * detail + (vnoise(wp / 0.6, 1525.0) - 0.5) * 0.04 * detail);
  c *= 1.0 - spot(wp, 1.3, 1526.0, 0.05) * 0.25 * detail;
  // ice
  float iceF = fbm(wp / 26.0, 1527.0, 4);
  float fw = fwidth(iceF);
  float ice = smoothstep(0.6 - fw, 0.6 + fw, iceF);
  float frost = smoothstep(0.55, 0.6, iceF) * (1.0 - ice);
  vec3 iceCol = mix(vec3(0.55, 0.63, 0.70), vec3(0.72, 0.79, 0.85), vnoise(wp / vec2(14.0, 5.0), 1528.0));
  float scratch = 1.0 - smoothstep(0.0, 0.025 + fwidth(vnoise(rot(wp, 0.6) / vec2(1.2, 14.0), 1529.0)), abs(vnoise(rot(wp, 0.6) / vec2(1.2, 14.0), 1529.0) - 0.5));
  iceCol += scratch * 0.06 * detail;
  float gl = smoothstep(0.5, 0.9, vnoise(wp / vec2(18.0, 6.0) + 3.0, 1530.0)) * 0.18;
  iceCol += gl;
  c = mix(c, iceCol, ice);
  c = mix(c, vec3(0.95, 0.96, 0.97), frost * 0.6);
  return c;
}
