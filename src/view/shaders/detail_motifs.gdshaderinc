// Detail motifs of palier 1c (ADR-0014 §3), ported from docs/maquettes/sols/*.html. Plants and objects return
// rgb + coverage and raise the common shadow; marks pressed into the ground change the ground colour through
// how the ground receives them (GP, mixed per pixel from the "marques" of the ground types).
// Needs ground.gdshader's noise and ground_motifs.gdshaderinc.

// How the ground under this pixel receives a mark (ADR-0014 §2).
struct GP { float depth; vec3 tint; float soft; float rim; float water; };
// The stroke trace at this pixel (ADR-0014 §5): across = signed distance to the stroke centre, along = length
// along the stroke (mod 64), T = stroke direction. on = false where no stroke was recorded.
struct TR { bool on; float across; float along; vec2 T; };

vec3 skyCol(vec2 wp) { return mix(vec3(0.30, 0.35, 0.38), vec3(0.50, 0.55, 0.58), vnoise(wp / vec2(10.0, 4.0), 1203.0)); }
vec3 markHollow(vec3 c, float d, float e, vec2 pw, GP g, vec2 wp, float wet) {
  float m = 1.0 - smoothstep(-e - g.soft, e + g.soft, d);
  float rim = (1.0 - smoothstep(0.0, 0.5 + g.soft, d)) * (1.0 - m);
  c = mix(c, min(c * (1.0 + g.rim), vec3(1.0)), rim);
  float wall = clamp(dot(normalize(pw + 1e-4), LIGHT_DIR) * 1.2, -1.0, 1.0);
  vec3 dark = c * g.tint * 0.92;
  vec3 lit = min(c * 1.05, vec3(1.0));
  c = mix(c, mix(dark, lit, clamp(wall * 0.5 + 0.35, 0.0, 1.0)), m * g.depth);
  float inner = 1.0 - smoothstep(-0.35 - e, -0.35 + e, d);
  return mix(c, mix(c * 0.7, skyCol(wp), 0.5), inner * wet * 0.9);
}
float ell(vec2 q, vec2 r) { return (length(q / r) - 1.0) * min(r.x, r.y); }

// ---- Plants and objects ----
vec4 gravel(vec2 wp, float dens, float aa, inout float shadow) {
  float zone = smoothstep(0.42, 0.62, fbm(wp / 26.0, 131.0, 3));
  float cell = 1.4; vec2 n = floor(wp / cell);
  vec4 acc = vec4(0.0);
  for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
    vec2 c = n + vec2(float(i), float(j));
    if (hash12(c + 301.0) > dens * (0.04 + 0.55 * zone)) continue;
    vec2 ctr = (c + vec2(hash12(c + 303.0), hash12(c + 307.0)) * 0.8 + 0.1) * cell;
    float r = 0.22 + hash12(c + 311.0) * 0.3;
    vec2 p = wp - ctr;
    float nf = 5.0 + floor(hash12(c + 313.0) * 3.0);
    float seg = 6.2832 / nf;
    float a = atan(p.y, p.x) + hash12(c + 317.0) * 6.2832;
    float rr = r * cos(3.1416 / nf) / cos(mod(a, seg) - seg * 0.5);
    shadow = max(shadow, (1.0 - smoothstep(r * 0.6, r * 1.4, length(p - vec2(0.12, 0.16)))) * 0.8);
    float m = 1.0 - smoothstep(rr - aa, rr + aa, length(p));
    if (m <= 0.0) continue;
    float pk = hash12(c + 319.0);
    vec3 stone = pk < 0.4 ? vec3(0.60, 0.58, 0.54) : (pk < 0.65 ? vec3(0.68, 0.57, 0.40)
      : (pk < 0.85 ? vec3(0.44, 0.41, 0.38) : vec3(0.76, 0.73, 0.66)));
    float lit = clamp(0.5 - 0.5 * dot(p / r, LIGHT_DIR), 0.0, 1.0);
    vec3 col = stone * (0.70 + 0.5 * lit);
    if (m > acc.a) acc = vec4(col, m);
  }
  return acc;
}
vec4 leaves(vec2 wp, float dens, float aa, inout float shadow) {
  float zone = smoothstep(0.45, 0.65, fbm(wp / 34.0, 141.0, 3));
  float cell = 2.6; vec2 n = floor(wp / cell);
  vec4 acc = vec4(0.0);
  for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
    vec2 c = n + vec2(float(i), float(j));
    if (hash12(c + 331.0) > dens * (0.02 + 0.5 * zone)) continue;
    vec2 ctr = (c + vec2(hash12(c + 333.0), hash12(c + 337.0))) * cell;
    float L = 0.9 + hash12(c + 339.0) * 0.8;
    float W = L * (0.36 + 0.16 * hash12(c + 341.0));
    float ang = hash12(c + 343.0) * 6.2832;
    vec2 q = rot(wp - ctr, ang);
    vec2 qs = rot(wp - ctr - vec2(0.25, 0.35), ang);
    float ts = qs.x / L;
    float hs = W * max(1.0 - ts * ts, 0.0);
    shadow = max(shadow, (1.0 - smoothstep(-0.2, 0.25, abs(qs.y) - hs)) * step(abs(ts), 1.0) * 0.7);
    float tx = q.x / L;
    float hw = W * max(1.0 - tx * tx, 0.0);
    float m = (1.0 - smoothstep(-aa, aa, abs(q.y) - hw)) * step(abs(tx), 1.0);
    float stem = (1.0 - smoothstep(0.06 - aa, 0.06 + aa, abs(q.y))) * step(L, q.x) * step(q.x, L * 1.3);
    m = max(m, stem);
    if (m <= 0.0) continue;
    float pk = hash12(c + 347.0);
    vec3 leaf = pk < 0.35 ? vec3(0.78, 0.58, 0.26) : (pk < 0.6 ? vec3(0.66, 0.34, 0.16)
      : (pk < 0.85 ? vec3(0.50, 0.36, 0.21) : vec3(0.80, 0.70, 0.45)));
    leaf *= 0.9 + 0.2 * hash12(c + 349.0);
    float rib = (1.0 - smoothstep(0.04, 0.04 + aa, abs(q.y))) * step(abs(tx), 0.92);
    vec3 col = leaf * (q.y > 0.0 ? 0.86 : 1.0) * (1.0 - 0.28 * max(rib, stem));
    if (m > acc.a) acc = vec4(col, m);
  }
  return acc;
}
vec4 roots(vec2 wp, float dens, float aa, inout float shadow) {
  float cell = 16.0; vec2 n = floor(wp / cell);
  vec4 acc = vec4(0.0);
  float buried = smoothstep(0.18, 0.32, vnoise(wp / 3.0, 23.0));
  for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
    vec2 c = n + vec2(float(i), float(j));
    if (hash12(c + 401.0) > dens * 0.5) continue;
    vec2 pt = (c + vec2(hash12(c + 403.0), hash12(c + 407.0)) * 0.6 + 0.2) * cell;
    float ang = hash12(c + 409.0) * 6.2832;
    for (int s = 0; s < 5; s++) {
      float segL = 2.8 + hash12(c + float(s) * 3.1 + 411.0) * 1.6;
      ang += (hash12(c + float(s) * 5.7 + 419.0) - 0.5) * 1.1;
      vec2 dir = vec2(cos(ang), sin(ang));
      vec2 nxt = pt + dir * segL;
      float t;
      float d = segDist(wp, pt, nxt, t);
      float u = (float(s) + t) / 5.0;
      float w = mix(0.8, 0.18, u);
      float ts2; float dsh = segDist(wp - vec2(0.3, 0.4), pt, nxt, ts2);
      shadow = max(shadow, (1.0 - smoothstep(w * 0.8, w * 1.8, dsh)) * 0.8 * buried);
      float m = (1.0 - smoothstep(w - aa, w + aa, d)) * buried;
      if (m > acc.a) {
        vec2 perp = vec2(-dir.y, dir.x);
        float side = clamp(dot(wp - pt, perp) / w, -1.0, 1.0);
        float lit = clamp(0.5 - 0.5 * dot(perp * side, LIGHT_DIR), 0.0, 1.0);
        vec3 col = vec3(0.42, 0.29, 0.18) * (0.55 + 0.8 * lit) * (0.9 + 0.2 * hash12(c + 421.0));
        acc = vec4(col, m);
      }
      pt = nxt;
    }
  }
  return acc;
}
vec4 dryTufts(vec2 wp, float dens, float aa, inout float shadow) {
  float cell = 6.0; vec2 n = floor(wp / cell);
  vec4 acc = vec4(0.0);
  for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
    vec2 c = n + vec2(float(i), float(j));
    float h = hash12(c + 501.0);
    float zone = smoothstep(0.5, 0.7, fbm(c * cell / 50.0, 151.0, 3));
    if (h > dens * (0.03 + 0.45 * zone)) continue;
    vec2 root = (c + vec2(hash12(c + 503.0), hash12(c + 507.0))) * cell;
    float size = 2.0 + hash12(c + 509.0) * 2.0;
    float nb = 5.0 + floor(hash12(c + 513.0) * 3.0);
    float rt = hash12(c + 527.0) * 6.2832;
    shadow = max(shadow, (1.0 - smoothstep(0.0, size * 0.7, length(wp - root - vec2(0.25, 0.35)))) * 0.35);
    for (int k = 0; k < 7; k++) {
      if (float(k) >= nb) break;
      float hk = hash12(c + float(k) * 7.3 + 531.0);
      float ang = rt + float(k) * 6.2832 / nb + (hk - 0.5) * 0.8;
      float L = size * (0.6 + 0.4 * hk);
      vec2 tip = root + vec2(cos(ang), sin(ang)) * L + WIND * L * 0.45;
      float t;
      float d = segDist(wp, root, tip, t);
      float w = 0.24 * (1.0 - t * 0.7);
      float m = 1.0 - smoothstep(w - aa, w + aa, d);
      if (m > acc.a) acc = vec4(mix(vec3(0.50, 0.44, 0.24), vec3(0.84, 0.76, 0.48), t) * (0.88 + 0.24 * h), m);
    }
  }
  return acc;
}
vec4 moss(vec2 wp, float dens, float aa, inout float shadow) {
  float th = 0.70 - 0.16 * dens;
  float f = fbm(wp / 22.0, 721.0, 4) + (vnoise(wp / 1.2, 723.0) - 0.5) * 0.12 + (vnoise(wp / 0.5, 727.0) - 0.5) * 0.05;
  float fw = fwidth(f);
  float m = smoothstep(th - fw, th + fw, f) * smoothstep(0.05, 0.4, dens);
  float fs = fbm((wp - vec2(0.35, 0.45)) / 22.0, 721.0, 4);
  shadow = max(shadow, smoothstep(th - 0.05, th, fs) * 0.7 * smoothstep(0.05, 0.4, dens));
  if (m <= 0.0) return vec4(0.0);
  float lump = vnoise(wp / 1.8, 729.0) * 0.7 + vnoise(wp / 0.6, 730.0) * 0.3;
  float lit = (lump - vnoise((wp + LIGHT_DIR * 0.5) / 1.8, 729.0) * 0.7 - vnoise((wp + LIGHT_DIR * 0.5) / 0.6, 730.0) * 0.3) * 2.0;
  float depth = smoothstep(th, th + 0.08, f);
  vec3 col = mix(vec3(0.22, 0.29, 0.13), vec3(0.38, 0.46, 0.21), lump) * (0.88 + lit * 0.4) * (0.8 + 0.2 * depth);
  col = mix(col, vec3(0.58, 0.40, 0.20), spot(wp, 0.7, 731.0, 0.18) * 0.8);
  return vec4(col, m);
}
vec4 boulders(vec2 wp, float dens, float aa, inout float shadow) {
  float cell = 24.0; vec2 n = floor(wp / cell);
  vec4 acc = vec4(0.0);
  for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
    vec2 c = n + vec2(float(i), float(j));
    if (hash12(c + 741.0) > dens * 0.35) continue;
    vec2 ctr = (c + vec2(hash12(c + 742.0), hash12(c + 743.0)) * 0.5 + 0.25) * cell;
    float R = 4.0 + hash12(c + 744.0) * 5.0;
    float nf = 6.0 + floor(hash12(c + 745.0) * 4.0);
    float seg = 6.2832 / nf;
    float ph = hash12(c + 746.0) * 6.2832;
    vec2 p = wp - ctr; float r = length(p);
    float a = atan(p.y, p.x) + ph;
    float poly = R * cos(3.1416 / nf) / cos(mod(a, seg) - seg * 0.5);
    float rr = mix(R, poly, 0.7) * (1.0 + (hash12(vec2(floor(a / seg), c.x + 747.0)) - 0.5) * 0.12);
    vec2 ps = p - vec2(0.3, 0.4) * R;
    float rs = length(ps);
    shadow = max(shadow, (1.0 - smoothstep(rr * 0.85, rr * 1.25, rs)) * 2.0);
    float m = 1.0 - smoothstep(rr - aa, rr + aa, r);
    if (m <= 0.0) continue;
    float q = min(r / rr, 1.0);
    float facet = hash12(vec2(floor(a / seg), c.y + 748.0));
    vec2 fdir = vec2(cos(floor(a / seg) * seg + seg * 0.5 - ph), sin(floor(a / seg) * seg + seg * 0.5 - ph));
    vec3 nrm = normalize(vec3(mix(p / rr, fdir * q, 0.5), max(sqrt(1.0 - q * q), 0.2) + 0.25));
    float lit = clamp(dot(nrm, normalize(L3)), 0.0, 1.0);
    vec3 tone = mix(vec3(0.55, 0.53, 0.49), vec3(0.60, 0.56, 0.48), hash12(c + 749.0));
    vec3 col = tone * (0.35 + 0.85 * lit) * (0.92 + 0.16 * facet) * (0.92 + 0.12 * vnoise(wp / 0.6, 750.0));
    if (m > acc.a) acc = vec4(col, m);
  }
  return acc;
}
vec4 shells(vec2 wp, float dens, float aa, inout float shadow) {
  float zone = smoothstep(0.45, 0.65, fbm(vec2(wp.x / 50.0, wp.y / 14.0), 951.0, 3));
  float cell = 2.4; vec2 n = floor(wp / cell);
  vec4 acc = vec4(0.0);
  for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
    vec2 c = n + vec2(float(i), float(j));
    if (hash12(c + 952.0) > dens * (0.03 + 0.4 * zone)) continue;
    vec2 ctr = (c + vec2(hash12(c + 953.0), hash12(c + 954.0)) * 0.6 + 0.2) * cell;
    float R = 0.45 + hash12(c + 955.0) * 0.45;
    vec2 q = rot(wp - ctr, hash12(c + 956.0) * 6.2832);
    float r = length(q);
    if (r > R * 1.8) continue;
    shadow = max(shadow, (1.0 - smoothstep(R * 0.6, R * 1.3, length(q - rot(vec2(0.18, 0.24), hash12(c + 956.0) * 6.2832)))) * 0.8);
    float pk = hash12(c + 957.0);
    vec3 col0 = pk < 0.3 ? vec3(0.93, 0.88, 0.78) : (pk < 0.55 ? vec3(0.92, 0.76, 0.70) : (pk < 0.8 ? vec3(0.90, 0.68, 0.44) : vec3(0.96, 0.95, 0.92)));
    float kind = hash12(c + 958.0);
    float m; vec3 col;
    if (kind < 0.45) { // scallop: a fan with ribs and a hinge
      float a = atan(q.x, -q.y);
      float fan = (1.0 - smoothstep(R - aa, R + aa, r)) * (1.0 - smoothstep(1.05 - aa / R, 1.15, abs(a)));
      float hinge = (1.0 - smoothstep(0.0, aa, abs(q.x) - R * 0.35)) * (1.0 - smoothstep(0.0, aa, abs(q.y - R * 0.05) - R * 0.14));
      m = max(fan, hinge * step(0.0, q.y));
      float ribs = 0.5 + 0.5 * cos(a * 9.0);
      col = col0 * (0.82 + 0.18 * ribs) * (0.9 + 0.15 * (r / R));
    } else if (kind < 0.8) { // periwinkle: a spiral
      m = 1.0 - smoothstep(R * 0.85 - aa, R * 0.85 + aa, r);
      float s = fract(r / R * 2.2 - atan(q.y, q.x) / 6.2832);
      col = col0 * vec3(0.75, 0.68, 0.62) * (0.8 + 0.35 * smoothstep(0.0, 0.5, s)) * (1.0 - 0.3 * (1.0 - smoothstep(0.0, 0.1, s)));
    } else { // cowrie: an oval with a slit
      float e = length(q / vec2(R * 0.6, R)) - 1.0;
      m = 1.0 - smoothstep(-aa / R, aa / R, e);
      float slit = (1.0 - smoothstep(0.03, 0.03 + aa, abs(q.x + sin(q.y * 6.0) * 0.03))) * step(abs(q.y), R * 0.8);
      col = col0 * (0.95 + 0.15 * (1.0 - r / R)) * (1.0 - 0.45 * slit);
    }
    if (m > acc.a) acc = vec4(col, m);
  }
  return acc;
}
vec4 galets(vec2 wp, float dens, float aa, inout float shadow) {
  float zone = smoothstep(0.5, 0.7, fbm(wp / 26.0, 961.0, 3));
  float cell = 3.0; vec2 n = floor(wp / cell);
  vec4 acc = vec4(0.0);
  for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
    vec2 c = n + vec2(float(i), float(j));
    if (hash12(c + 962.0) > dens * (0.04 + 0.35 * zone)) continue;
    vec2 ctr = (c + vec2(hash12(c + 963.0), hash12(c + 964.0)) * 0.6 + 0.2) * cell;
    float r = 0.45 + hash12(c + 965.0) * 0.6;
    float asp = 0.65 + 0.35 * hash12(c + 966.0);
    float ang = hash12(c + 967.0) * 3.1416;
    vec2 p = wp - ctr;
    vec2 q = rot(p, ang) / vec2(r, r * asp);
    float d = length(q);
    vec2 sq = rot(p - vec2(0.2, 0.28) * r, ang) / vec2(r, r * asp);
    shadow = max(shadow, (1.0 - smoothstep(0.8, 1.35, length(sq))) * 1.2);
    float m = 1.0 - smoothstep(1.0 - aa / (r * asp), 1.0 + aa / (r * asp), d);
    if (m <= 0.0) continue;
    vec3 nrm = normalize(vec3(p / r, sqrt(max(1.0 - d * d, 0.0)) + 0.15));
    float lit = clamp(dot(nrm, normalize(L3)), 0.0, 1.0);
    float spec = pow(clamp(dot(nrm, normalize(normalize(L3) + vec3(0.0, 0.0, 1.0))), 0.0, 1.0), 24.0);
    float pk = hash12(c + 968.0);
    vec3 st = pk < 0.3 ? vec3(0.86, 0.84, 0.80) : (pk < 0.6 ? vec3(0.58, 0.58, 0.57) : (pk < 0.8 ? vec3(0.66, 0.44, 0.30) : vec3(0.24, 0.24, 0.25)));
    vec3 col = st * (0.45 + 0.7 * lit) + spec * 0.35;
    if (m > acc.a) acc = vec4(col, m);
  }
  return acc;
}
vec4 driftwood(vec2 wp, float dens, float aa, inout float shadow) {
  float cell = 18.0; vec2 n = floor(wp / cell);
  vec4 acc = vec4(0.0);
  for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
    vec2 c = n + vec2(float(i), float(j));
    if (hash12(c + 971.0) > dens * 0.45) continue;
    vec2 a = (c + vec2(hash12(c + 972.0), hash12(c + 973.0)) * 0.5 + 0.25) * cell;
    float ang = hash12(c + 974.0) * 6.2832;
    float L = 3.0 + hash12(c + 975.0) * 5.0;
    vec2 dir = vec2(cos(ang), sin(ang));
    vec2 b = a + dir * L;
    float bend = (hash12(c + 976.0) - 0.5) * 0.6;
    vec2 mid = (a + b) * 0.5 + vec2(-dir.y, dir.x) * L * bend * 0.25;
    float w0 = 0.35 + hash12(c + 977.0) * 0.35;
    // main branch in two pieces, plus a fork
    for (int s = 0; s < 3; s++) {
      vec2 p0 = s == 0 ? a : (s == 1 ? mid : mid);
      vec2 p1 = s == 0 ? mid : (s == 1 ? b : mid + vec2(cos(ang + 0.7 * sign(bend + 0.01)), sin(ang + 0.7 * sign(bend + 0.01))) * L * 0.35);
      if (s == 2 && hash12(c + 978.0) < 0.4) continue;
      float t;
      float w = s == 2 ? w0 * 0.5 : w0 * (s == 0 ? 1.0 : 0.8);
      float dsh = segDist(wp - vec2(0.3, 0.4) * w * 1.6, p0, p1, t);
      shadow = max(shadow, (1.0 - smoothstep(w * 0.8, w * 1.6, dsh)) * 1.2);
      float d = segDist(wp, p0, p1, t);
      float wt = w * (s == 1 ? 1.0 - t * 0.4 : (s == 2 ? 1.0 - t * 0.6 : 1.0));
      float m = 1.0 - smoothstep(wt - aa, wt + aa, d);
      if (m <= acc.a) continue;
      vec2 sd = normalize(p1 - p0);
      vec2 perp = vec2(-sd.y, sd.x);
      float side = clamp(dot(wp - p0, perp) / wt, -1.0, 1.0);
      float lit = clamp(0.5 - 0.5 * dot(perp * side, LIGHT_DIR), 0.0, 1.0) * sqrt(max(1.0 - side * side, 0.0) * 0.6 + 0.4);
      float fib = vnoise(vec2(dot(wp, sd) / 1.5, side * 4.0), 979.0);
      vec3 col = mix(vec3(0.62, 0.58, 0.52), vec3(0.86, 0.83, 0.77), lit) * (0.88 + 0.18 * fib);
      acc = vec4(col, m);
    }
  }
  return acc;
}
vec4 duneGrass(vec2 wp, float dens, float aa, inout float shadow) {
  float zone = smoothstep(0.45, 0.65, fbm(wp / 40.0, 981.0, 3));
  float cell = 7.0; vec2 n = floor(wp / cell);
  vec4 acc = vec4(0.0);
  for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
    vec2 c = n + vec2(float(i), float(j));
    float h = hash12(c + 982.0);
    if (h > dens * (0.03 + 0.6 * zone)) continue;
    vec2 root = (c + vec2(hash12(c + 983.0), hash12(c + 984.0)) * 0.6 + 0.2) * cell;
    float size = 3.0 + hash12(c + 985.0) * 3.0;
    float nb = 7.0 + floor(hash12(c + 986.0) * 5.0);
    float rt = hash12(c + 987.0) * 6.2832;
    shadow = max(shadow, (1.0 - smoothstep(0.0, size * 0.75, length(wp - root - vec2(0.6, 0.8) - WIND * size * 0.3))) * 0.6);
    for (int k = 0; k < 12; k++) {
      if (float(k) >= nb) break;
      float hk = hash12(c + float(k) * 7.3 + 988.0);
      float ang = rt + float(k) * 6.2832 / nb + (hk - 0.5) * 0.9;
      float L = size * (0.55 + 0.45 * hk);
      vec2 d0 = vec2(cos(ang), sin(ang));
      vec2 mid = root + d0 * L * 0.5 + WIND * L * 0.25;
      vec2 tip = root + d0 * L * 0.85 + WIND * L * 0.75;
      float t;
      float d1 = segDist(wp, root, mid, t);
      float w1 = 0.2 * (1.0 - t * 0.3);
      float t2;
      float d2 = segDist(wp, mid, tip, t2);
      float w2 = 0.14 * (1.0 - t2 * 0.85);
      float m = max(1.0 - smoothstep(w1 - aa, w1 + aa, d1), 1.0 - smoothstep(w2 - aa, w2 + aa, d2));
      float along = d1 - w1 < d2 - w2 ? t * 0.5 : 0.5 + t2 * 0.5;
      if (m > acc.a) acc = vec4(mix(vec3(0.42, 0.50, 0.40), vec3(0.74, 0.76, 0.60), along) * (0.86 + 0.24 * h), m);
    }
  }
  return acc;
}
vec4 seaweed(vec2 wp, float dens, float aa, inout float shadow) {
  float zone = fbm(vec2(wp.x / 40.0, wp.y / 10.0), 991.0, 3);
  float pile = smoothstep(0.66 - 0.12 * dens, 0.74 - 0.12 * dens, zone + (vnoise(wp / 3.0, 992.0) - 0.5) * 0.15);
  if (pile <= 0.0) return vec4(0.0);
  float f1 = fbm(wp / 2.2, 993.0, 3);
  float f2 = fbm(wp / 1.7 + 9.0, 994.0, 3);
  float l1 = 1.0 - smoothstep(0.015, 0.015 + fwidth(f1) * 1.5, abs(f1 - 0.5));
  float l2 = 1.0 - smoothstep(0.015, 0.015 + fwidth(f2) * 1.5, abs(f2 - 0.5));
  float blob = smoothstep(0.55, 0.62, vnoise(wp / 0.9, 995.0));
  float m = max(max(l1, l2), blob * 0.9) * pile;
  shadow = max(shadow, pile * 0.5);
  vec3 col = mix(vec3(0.26, 0.22, 0.13), vec3(0.34, 0.36, 0.18), vnoise(wp / 1.5, 996.0)) * (0.85 + 0.3 * vnoise(wp / 0.4, 997.0));
  return vec4(col, m);
}

// ---- Water and ice ----
vec3 icePatches(vec3 c, vec2 wp, float dens, float aa) {
  float f = fbm(wp / 15.0, 1631.0, 4) + (vnoise(wp / 3.0, 1632.0) - 0.5) * 0.05;
  float th = 0.74 - 0.1 * dens;
  float fw = fwidth(f);
  float m = smoothstep(th - fw, th + fw, f);
  float rim = smoothstep(th - 0.05, th, f) * (1.0 - m);
  vec3 iceCol = mix(vec3(0.52, 0.61, 0.69), vec3(0.72, 0.79, 0.85), vnoise(wp / vec2(12.0, 5.0), 1633.0));
  iceCol += smoothstep(0.55, 0.9, vnoise(wp / vec2(16.0, 6.0) + 3.0, 1634.0)) * 0.16;
  vec3 vr = voro(wp / 3.5 + (vec2(vnoise(wp / 5.0, 1635.0), vnoise(wp / 5.0, 1636.0)) - 0.5));
  float ed = vr.y - vr.x;
  float crack = (1.0 - smoothstep(0.0, 0.03 + fwidth(ed), ed)) * smoothstep(0.4, 0.6, vnoise(wp / 4.0, 1637.0));
  iceCol = mix(iceCol, vec3(0.90, 0.94, 0.97), crack * 0.7);
  c = mix(c, vec3(0.97, 0.98, 1.0), rim * 0.7);
  return mix(c, iceCol, m);
}
vec3 puddles(vec3 c, vec2 wp, float dens, float aa) {
  float field = fbm(wp / 16.0, 1201.0, 4) + (vnoise(wp / 3.0, 1202.0) - 0.5) * 0.06;
  float th = 0.76 - 0.1 * dens;
  float fw = fwidth(field);
  float wet = smoothstep(th - 0.08, th, field);
  float m = smoothstep(th - fw, th + fw, field);
  c *= 1.0 - wet * 0.3;
  float deep = smoothstep(th, th + 0.1, field);
  float ripple = smoothstep(0.85, 0.95, vnoise(wp * vec2(0.35, 1.3), 1204.0)) * 0.1;
  vec3 water = mix(c * 0.6, skyCol(wp) + ripple, 0.42 + 0.35 * deep);
  return mix(c, water, m);
}

// ---- Marks: the same shapes on every ground ----
vec3 animals(vec3 c, vec2 wp, float dens, float aa, GP g) {
  float cell = 30.0; vec2 n0 = floor(wp / cell);
  for (int j = -1; j <= 1; j++) for (int i = -1; i <= 1; i++) {
    vec2 cc = n0 + vec2(float(i), float(j));
    if (hash12(cc + 1621.0) > dens * 0.7) continue;
    vec2 o = (cc + vec2(hash12(cc + 1622.0), hash12(cc + 1623.0)) * 0.6 + 0.2) * cell;
    float ang = hash12(cc + 1624.0) * 6.2832;
    vec2 T = vec2(cos(ang), sin(ang)), N = vec2(-T.y, T.x);
    vec2 p = wp - o;
    float u = dot(p, T);
    float v = dot(p, N) - sin(u / 13.0 + cc.y) * 2.5;
    float half_ = 20.0 + hash12(cc + 1625.0) * 10.0;
    if (abs(u) > half_ + 5.0) continue;
    float d; vec2 pl; float s;
    float sc = 1.5;
    if (hash12(cc + 1626.0) < 0.5) { // hare
      float sp = 10.0;
      s = floor(u / sp + 0.5);
      if (abs(s * sp) > half_) continue;
      vec2 q = vec2(u - s * sp, v) / sc;
      d = 1e3; pl = q;
      for (int f = 0; f < 4; f++) {
        vec2 fc = f == 0 ? vec2(1.7, 0.85) : (f == 1 ? vec2(1.7, -0.85) : (f == 2 ? vec2(-1.0, 0.2) : vec2(-2.3, -0.15)));
        vec2 fr = f < 2 ? vec2(1.15, 0.45) : vec2(0.45, 0.4);
        float df = ell(q - fc, fr);
        if (df < d) { d = df; pl = q - fc; }
      }
    } else { // fox
      float sp = 3.6;
      s = floor(u / sp + 0.5);
      if (abs(s * sp) > half_) continue;
      float side = mod(s, 2.0) < 0.5 ? -1.0 : 1.0;
      vec2 q = vec2(u - s * sp, v - side * 0.25) / sc;
      d = ell(q, vec2(0.6, 0.45)); pl = q;
    }
    float wet = hash12(vec2(s, cc.x) + 1627.0) < g.water * 0.6 ? 1.0 : 0.0;
    c = markHollow(c, d, aa / sc + 0.03, T * pl.x + N * pl.y, g, wp, wet);
  }
  return c;
}
vec3 fracturesA(vec3 c, vec2 wp, float dens, GP g) {
  vec2 jw = wp + (vec2(vnoise(wp / 1.5, 31.0), vnoise(wp / 1.5, 32.0)) - 0.5) * 0.9;
  float f = fbm(jw / 45.0, 181.0, 3);
  float along = vnoise(wp / 25.0, 183.0);
  float seg = smoothstep(0.55 - 0.2 * dens, 0.7 - 0.2 * dens, along);
  float w = (0.004 + 0.01 * smoothstep(0.5, 1.0, along)) * (1.0 + g.soft * 3.0);
  float dd = abs(f - 0.5);
  float fw = fwidth(f);
  float core = (1.0 - smoothstep(w * 0.4, w + fw, dd)) * seg;
  float halo = (1.0 - smoothstep(w, w * 2.6 + fw, dd)) * seg - core;
  vec2 gr = vec2(dFdx(f), -dFdy(f));
  float lit = dot(sign(f - 0.5) * normalize(gr + 1e-6), LIGHT_DIR);
  float f2 = fbm(jw / 14.0, 187.0, 2);
  float br = (1.0 - smoothstep(0.0, 0.012 * (1.0 + g.soft * 3.0) + fwidth(f2), abs(f2 - 0.5))) * (1.0 - smoothstep(0.0, 0.05, dd)) * seg;
  if (seg <= 0.0) return c;
  c = lit > 0.0 ? mix(c, min(c * (1.0 + g.rim * 0.7), vec3(1.0)), halo * 0.7)
                : mix(c, c * g.tint, halo * g.depth * 0.5);
  return mix(c, c * g.tint * 0.55, max(core, br * 0.6) * g.depth);
}
vec3 fissuresA(vec3 c, vec2 wp, float dens, GP g) {
  float zone = smoothstep(0.58 - dens * 0.1, 0.7 - dens * 0.1, fbm(wp / 28.0, 171.0, 3));
  if (zone <= 0.0) return c;
  vec2 wq = wp / 4.5 + (vec2(vnoise(wp / 7.0, 13.0), vnoise(wp / 7.0, 14.0)) - 0.5) * 1.0;
  vec3 vr = voro(wq);
  float e = vr.y - vr.x;
  float cr = 1.0 - smoothstep(0.0, 0.035 * (1.0 + g.soft * 3.0) + fwidth(e), e);
  cr *= smoothstep(0.3, 0.7, zone + (vnoise(wp / 3.0, 15.0) - 0.5) * 0.8);
  c = mix(c, min(c * (1.0 + g.rim * 0.5), vec3(1.0)), (1.0 - smoothstep(0.0, 0.15, e)) * zone * 0.5);
  return mix(c, c * g.tint * 0.6, cr * g.depth * 0.8);
}

// ---- Marks that follow the stroke (ADR-0014 §5): drawn in stroke coordinates. Their periods divide 64. ----
// t: stroke coordinates of this pixel; lim: half length of the trail (1e6 along a painted stroke).

// Travellers' steps: one to three walkers depending on the wear (dens), a step every 64/6 units.
vec3 stepsAt(vec3 c, vec2 wp, float dens, float aa, GP g, TR t, float lim, float walkers) {
	vec2 T = t.T;
	vec2 N = vec2(-T.y, T.x);
	float sp = 64.0 / 6.0;
	for (int w = 0; w < 3; w++) {
		float fw = float(w);
		if (fw >= walkers) break;
		// Walkers side by side, each with its own phase: 64 is 6 steps, so the left/right parity survives the wrap.
		float lat = fw == 0.0 ? (hash12(vec2(fw, 1641.0)) - 0.5) * 2.0
			: (fw == 1.0 ? -1.0 : 1.0) * (5.0 + hash12(vec2(fw, 1642.0)) * 4.0);
		float ph = hash12(vec2(fw, 1643.0)) * 64.0;
		float u = t.along - ph;
		float v = t.across - lat;
		float s = floor(u / sp + 0.5);
		if (abs(s * sp) > lim) continue;
		float side = mod(s, 2.0) < 0.5 ? -1.0 : 1.0;
		// Each step a little off: along, across, and the foot turned out (same jitter every 6 steps, as the trace).
		vec2 sk = vec2(mod(s, 6.0), fw * 7.0 + 1651.0);
		vec2 off = vec2((hash12(sk) - 0.5) * 1.8, (hash12(sk + 3.0) - 0.5) * 1.4 + side * 3.2);
		vec2 q = rot(vec2(u - s * sp, v) - off, side * (0.12 + 0.18 * hash12(sk + 5.0))) / 2.4;
		if (abs(q.x) > 4.0 || abs(q.y) > 3.0) continue;
		float d = min(ell(q - vec2(0.8, 0.0), vec2(1.5, 0.9)), ell(q + vec2(1.3, 0.0), vec2(0.85, 0.75)));
		vec2 ctr = wp - (q.x * T + q.y * N) * 2.4;
		float wet = hash12(floor(ctr / 3.0) + 1617.0) < g.water ? 1.0 : 0.0;
		c = markHollow(c, d, aa / 2.4 + 0.03, q.x * T + q.y * N, g, wp, wet);
	}
	return c;
}

// Horse hooves: alternating left and right of the stroke, every 8 units; the shoe shows as a ring open at the back.
vec3 hoovesAt(vec3 c, vec2 wp, float dens, float aa, GP g, TR t, float lim) {
	vec2 T = t.T;
	vec2 N = vec2(-T.y, T.x);
	float sp = 8.0;
	float k = floor(t.along / sp + 0.5);
	if (abs(k * sp) > lim) return c;
	vec2 kk = vec2(mod(k, 8.0), 17.0);
	float lat = (mod(k, 2.0) < 0.5 ? -4.5 : 4.5) + (hash12(kk + 2.0) - 0.5) * 1.0;
	vec2 q = vec2(t.along - k * sp, t.across - lat) / vec2(2.2, 1.9);
	float r = length(q);
	if (r > 1.8) return c;
	float a2 = aa / 1.9;
	float open = step(q.x, -0.3) * (1.0 - smoothstep(0.3, 0.45, abs(q.y)));
	float shoe = (1.0 - smoothstep(1.0 - a2, 1.0 + a2, r)) * smoothstep(0.55 - a2, 0.62 + a2, r) * (1.0 - open);
	float fade = clamp(0.55 + 0.45 * hash12(kk + 3.0) + dens * 0.3, 0.0, 1.0);
	vec2 ctr = wp - (q.x * 2.2 * T + q.y * 1.9 * N);
	float wet = hash12(floor(ctr / 3.0) + 1619.0) < g.water ? 1.0 : 0.0;
	vec3 h = markHollow(c, (r - 1.0) * 1.9, a2 + 0.03, q.x * T + q.y * N, g, wp, wet);
	c = mix(c, h, fade);
	return c * (1.0 - shoe * fade * 0.25 * g.depth);
}

// Cart ruts: two wheel tracks 19 units apart, up to three passes depending on the wear (dens).
vec3 rutsAt(vec3 c, vec2 wp, float dens, float aa, GP g, TR t) {
	vec2 T = t.T;
	vec2 N = vec2(-T.y, T.x);
	for (int p = 0; p < 3; p++) {
		float fp = float(p);
		float pres = p == 0 ? 1.0 : smoothstep(0.45, 0.65, vnoise(wp / 40.0, 61.0 + fp * 7.0));
		pres *= min(dens * 1.5, 1.5);
		if (pres <= 0.0) continue;
		float off = (hash12(vec2(fp, 3.0)) - 0.5) * 3.0 + (vnoise(wp / 35.0, 70.0 + fp) - 0.5) * 2.0;
		for (int side = 0; side < 2; side++) {
			float sgn = side == 0 ? -1.0 : 1.0;
			float d = t.across - (sgn * 9.5 + off);
			float ad = abs(d);
			if (ad > 5.0) continue;
			float w = 1.1 + 0.35 * vnoise(wp / 6.0, 67.0 + fp + float(side) * 3.0);
			float s = g.soft * 2.0;
			float m = (1.0 - smoothstep(w - aa - s, w + aa + s, ad)) * min(pres, 1.0);
			float berm = (smoothstep(w, w + 0.3 + s, ad) - smoothstep(w + 0.4 + s, w + 1.3 + 2.0 * s, ad)) * min(pres, 1.0);
			float e = smoothstep(0.2, 0.9, ad / w);
			float lit = sign(d) * dot(N, LIGHT_DIR) * e;
			c = mix(c, min(c * (1.0 + g.rim), vec3(1.0)), berm * 0.7);
			vec3 dark = c * g.tint * 0.92;
			vec3 lt = min(c * 1.05, vec3(1.0));
			c = mix(c, mix(dark, lt, clamp(lit * 0.5 + 0.35, 0.0, 1.0)), m * g.depth * 0.85);
			float wetS = g.water > 0.0 ? smoothstep(0.5, 0.62, vnoise(wp / 12.0, 191.0 + fp * 5.0 + float(side))) : 0.0;
			float inner = (1.0 - smoothstep(w * 0.6 - aa, w * 0.6 + aa, ad)) * min(pres, 1.0);
			c = mix(c, mix(c * 0.7, skyCol(wp), 0.5), inner * wetS * 0.9);
		}
	}
	return c;
}

// Without a painted stroke: short trails in random directions (kind 0 steps, 1 hooves), as in the mockups.
vec3 trailsScattered(int kind, vec3 c, vec2 wp, float dens, float aa, GP g) {
	float cell = 34.0;
	vec2 n0 = floor(wp / cell);
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 cc = n0 + vec2(float(i), float(j));
			if (hash12(cc + 1611.0 + float(kind) * 50.0) > dens * 0.5) continue;
			vec2 o = (cc + vec2(hash12(cc + 1612.0), hash12(cc + 1613.0)) * 0.6 + 0.2) * cell;
			float ang = hash12(cc + 1614.0) * 6.2832;
			vec2 T = vec2(cos(ang), sin(ang));
			vec2 N = vec2(-T.y, T.x);
			vec2 p = wp - o;
			float u = dot(p, T);
			float half_ = 22.0 + hash12(cc + 1615.0) * 8.0;
			if (abs(u) > half_ + 6.0) continue;
			float v = dot(p, N) - sin(u / 17.0 + cc.x) * 2.0;
			TR t = TR(true, v, u, T);
			c = kind == 0 ? stepsAt(c, wp, dens, aa, g, t, half_, 1.0) : hoovesAt(c, wp, dens, aa, g, t, half_);
		}
	}
	return c;
}
