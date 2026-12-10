/* Palier eau et îles : dessin des maquettes (hauteur du sol, océan, plages, types et couleurs d'eau). */
(function () {
  function rng(seed) { return function () { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296; }; }
  const S = t => t * t * (3 - 2 * t);
  const sm = (a, b, x) => { const t = Math.max(0, Math.min(1, (x - a) / (b - a))); return t * t * (3 - 2 * t); };
  /* Tileable value noise on a W×H grid. */
  function tnoise(seed, cell, W, H) {
    const R = rng(seed), gw = Math.max(1, Math.round(W / cell)), gh = Math.max(1, Math.round(H / cell)), g = new Float32Array(gw * gh);
    for (let i = 0; i < g.length; i++) g[i] = R();
    const cx = W / gw, cy = H / gh, out = new Float32Array(W * H);
    for (let y = 0; y < H; y++) {
      const gy = y / cy, y0 = Math.floor(gy), v = S(gy - y0), r0 = (y0 % gh) * gw, r1 = ((y0 + 1) % gh) * gw;
      for (let x = 0; x < W; x++) {
        const gx = x / cx, x0 = Math.floor(gx), u = S(gx - x0), a0 = x0 % gw, a1 = (x0 + 1) % gw;
        const a = g[r0 + a0], b = g[r0 + a1], c = g[r1 + a0], d = g[r1 + a1];
        out[y * W + x] = a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v;
      }
    }
    return out;
  }
  const SEA = .5;
  const COLOURS = {
    mer: { name: 'Eau de mer', deep: [16, 36, 50], shallow: [52, 96, 104] },
    claire: { name: 'Eau claire', deep: [28, 64, 74], shallow: [86, 134, 126] },
    calme: { name: 'Eau calme', deep: [36, 60, 70], shallow: [68, 94, 94] },
    sale: { name: 'Eau sale', deep: [48, 52, 42], shallow: [100, 98, 74] },
    marais: { name: 'Eau marécageuse', deep: [34, 46, 34], shallow: [78, 88, 58] }
  };
  const TYPES = {
    mer: { name: 'Mer', colour: 'mer', swell: 1, ripple: .2, flow: 0, reeds: 0 },
    lac: { name: 'Lac', colour: 'calme', swell: 0, ripple: .6, flow: 0, reeds: 0 },
    marais: { name: 'Marais', colour: 'marais', swell: 0, ripple: .12, flow: 0, reeds: 1 },
    riviere: { name: 'Rivière', colour: 'claire', swell: 0, ripple: .35, flow: 1, reeds: 0 }
  };
  const SOILS = [
    { name: 'Herbe', swatch: '#5f6f3f', c: (a, b, g) => [80 + a * 34 + g, 98 + a * 28 + g, 56 + a * 14 + g] },
    { name: 'Terre battue', swatch: '#7c6a4f', c: (a, b, g) => [110 + a * 26 + b * 8 + g, 94 + a * 20 + b * 6 + g, 68 + a * 12 + g] },
    { name: 'Roche', swatch: '#7d7a72', c: (a, b, g) => { const k = 104 + a * 30 + b * 22 + g; return [k, k - 2, k - 9]; } },
    { name: 'Sable fin', swatch: '#b9a77f', c: (a, b, g) => [182 + a * 14 + g * .6, 166 + a * 12 + g * .6, 126 + a * 10 + g * .6] }
  ];
  const SAND = [174, 158, 118], WET = [124, 114, 86], BED = [132, 126, 96], REED = [62, 76, 42];

  function World(o) {
    Object.assign(this, { gw: o.gw, gh: o.gh, rw: o.rw, rh: o.rh, bw: o.bw, bh: o.bh });
    const N = o.gw * o.gh, M = o.rw * o.rh, seed = o.seed || 7;
    this.h = new Float32Array(N); this.soil = new Uint8Array(N); this.own = new Uint8Array(N); this.sel = new Uint8Array(N);
    this.tagT = new Array(N).fill('mer'); this.tagC = new Array(N).fill('mer');
    this.dp = new Float32Array(N * 3); this.sh = new Float32Array(N * 3); this.an = new Float32Array(N * 4); this.flow = new Float32Array(N * 2); for (let i = 0; i < N; i++) this.flow[i * 2] = 1;
    this.n1 = tnoise(seed, o.rw / 6, o.rw, o.rh); this.n2 = tnoise(seed + 1, 22, o.rw, o.rh); this.n3 = tnoise(seed + 2, 5, o.rw, o.rh);
    this.w1 = tnoise(seed + 3, 14, o.rw, o.rh); this.w2 = tnoise(seed + 4, 34, o.rw, o.rh);
    const R = rng(seed + 5); this.grain = new Float32Array(M); for (let i = 0; i < M; i++) this.grain[i] = (R() - .5) * 10;
    this.gn = tnoise(seed + 6, 9, o.gw, o.gh);
    const gn2 = tnoise(seed + 7, 30, o.gw, o.gh);
    for (let i = 0; i < N; i++) this.h[i] = o.land ? .62 : .09 + (gn2[i] - .5) * .1;
    this.setAll('mer', 'mer');
    this.cv = document.createElement('canvas'); this.cv.width = o.rw; this.cv.height = o.rh;
    this.cx = this.cv.getContext('2d'); this.img = this.cx.createImageData(o.rw, o.rh);
  }
  World.params = function (type, colour) {
    const T = TYPES[type], C = COLOURS[colour || T.colour];
    return { deep: C.deep, shallow: C.shallow, a: [T.swell, T.ripple, T.flow, T.reeds] };
  };
  World.prototype.setCell = function (i, p, w) {
    const dp = this.dp, sh = this.sh, an = this.an; this.decoDirty = true;
    for (let k = 0; k < 3; k++) { dp[i * 3 + k] += (p.deep[k] - dp[i * 3 + k]) * w; sh[i * 3 + k] += (p.shallow[k] - sh[i * 3 + k]) * w; }
    for (let k = 0; k < 4; k++) an[i * 4 + k] += (p.a[k] - an[i * 4 + k]) * w;
  };
  World.prototype.setAll = function (type, colour) {
    const p = World.params(type, colour);
    for (let i = 0; i < this.gw * this.gh; i++) { this.setCell(i, p, 1); this.tagT[i] = type; this.tagC[i] = colour; }
  };
  World.prototype.cells = function (x, y, r, fn) {
    const s = this.bw / this.gw, cx = x / s, cy = y / s, cr = r / s;
    for (let gy = Math.max(0, Math.floor(cy - cr)); gy <= Math.min(this.gh - 1, Math.ceil(cy + cr)); gy++)
      for (let gx = Math.max(0, Math.floor(cx - cr)); gx <= Math.min(this.gw - 1, Math.ceil(cx + cr)); gx++) {
        const d = Math.hypot(gx + .5 - cx, gy + .5 - cy) / cr;
        if (d < 1) fn(gy * this.gw + gx, S(1 - d));
      }
  };
  /* The ground brush: holding it raises the ground out of the water. */
  World.prototype.raise = function (x, y, r, amt, soil) {
    this.cells(x, y, r, (i, f) => {
      const h = this.h, before = h[i];
      h[i] = Math.max(.08, Math.min(.62, h[i] + amt * f * (.85 + .3 * this.gn[i])));
      if (amt > 0 && f > .2 && h[i] > SEA - .06) this.soil[i] = soil;
      if ((before < SEA) !== (h[i] < SEA)) this.changed = this.decoDirty = true;
    });
  };
  /* The water brush: holding it digs, deeper the longer it is held. */
  World.prototype.dig = function (x, y, r, amt) {
    this.cells(x, y, r, (i, f) => {
      const h = this.h, before = h[i];
      h[i] = Math.max(Math.min(before, .26), h[i] - amt * f * (.85 + .3 * this.gn[i]));
      if ((before < SEA) !== (h[i] < SEA)) this.changed = this.decoDirty = true;
    });
  };
  World.prototype.island = function (cx, cy, r, top, soil, wob) {
    const s = this.bw / this.gw;
    for (let gy = 0; gy < this.gh; gy++) for (let gx = 0; gx < this.gw; gx++) {
      const i = gy * this.gw + gx, x = (gx + .5) * s, y = (gy + .5) * s;
      const a = Math.atan2(y - cy, x - cx), rr = r * (1 + (wob || .22) * (Math.sin(a * 3 + cx) * .5 + Math.sin(a * 5 + cy) * .3 + (this.gn[i] - .5)));
      const d = Math.hypot(x - cx, y - cy) / rr;
      const v = .08 + (top - .08) * S(Math.max(0, Math.min(1, (1.2 - d) / .7)));
      if (v > this.h[i]) { this.h[i] = v; if (v > SEA - .06 && soil != null) this.soil[i] = soil; }
    }
  };
  World.prototype.pond = function (cx, cy, rx, ry, depth) {
    const s = this.bw / this.gw;
    for (let gy = 0; gy < this.gh; gy++) for (let gx = 0; gx < this.gw; gx++) {
      const i = gy * this.gw + gx, x = (gx + .5) * s, y = (gy + .5) * s;
      const d = Math.hypot((x - cx) / rx, (y - cy) / ry) * (1 + (this.gn[i] - .5) * .35);
      const v = .62 - (.62 - SEA + depth) * S(Math.max(0, Math.min(1, (1.1 - d) / .65)));
      if (v < this.h[i]) this.h[i] = v;
    }
  };
  World.prototype.band = function (pts, w, depth) {
    const s = this.bw / this.gw;
    for (let gy = 0; gy < this.gh; gy++) for (let gx = 0; gx < this.gw; gx++) {
      const i = gy * this.gw + gx, x = (gx + .5) * s, y = (gy + .5) * s;
      let best = 1e9, tx = 0, ty = 0;
      for (let k = 0; k < pts.length - 1; k++) {
        const [ax, ay] = pts[k], [bx, by] = pts[k + 1], dx = bx - ax, dy = by - ay;
        const t = Math.max(0, Math.min(1, ((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy)));
        const dd = Math.hypot(x - ax - dx * t, y - ay - dy * t), l = Math.hypot(dx, dy) || 1, wt = 1 / Math.pow(dd + 8, 3); tx += dx / l * wt; ty += dy / l * wt; if (dd < best) best = dd;
      }
      const d = best / (w / 2) * (1 + (this.gn[i] - .5) * .3); if (best < w) { const tl = Math.hypot(tx, ty) || 1; this.flow[i * 2] = tx / tl; this.flow[i * 2 + 1] = ty / tl; }
      const v = .62 - (.62 - SEA + depth) * S(Math.max(0, Math.min(1, (1.1 - d) / .7)));
      if (v < this.h[i]) this.h[i] = v;
    }
  };
  /* Connected water bodies (4-neighbourhood). */
  World.prototype.bodies = function () {
    const W = this.gw, H = this.gh, N = W * H, lab = new Int32Array(N).fill(-1), edge = [], q = new Int32Array(N);
    let n = 0;
    for (let i = 0; i < N; i++) {
      if (lab[i] >= 0 || this.h[i] >= SEA) continue;
      let qs = 0, qe = 0, touches = false; q[qe++] = i; lab[i] = n;
      while (qs < qe) {
        const c = q[qs++], x = c % W, y = (c / W) | 0;
        if (x === 0 || y === 0 || x === W - 1 || y === H - 1) touches = true;
        if (x > 0 && lab[c - 1] < 0 && this.h[c - 1] < SEA) { lab[c - 1] = n; q[qe++] = c - 1; }
        if (x < W - 1 && lab[c + 1] < 0 && this.h[c + 1] < SEA) { lab[c + 1] = n; q[qe++] = c + 1; }
        if (y > 0 && lab[c - W] < 0 && this.h[c - W] < SEA) { lab[c - W] = n; q[qe++] = c - W; }
        if (y < H - 1 && lab[c + W] < 0 && this.h[c + W] < SEA) { lab[c + W] = n; q[qe++] = c + W; }
      }
      edge.push(touches); n++;
    }
    return { lab, edge };
  };
  /* Water nobody chose a type for: linked to the map edge, it is the sea; enclosed, it is a lake. */
  World.prototype.autoType = function () {
    const { lab, edge } = this.bodies(), sea = World.params('mer'), lake = World.params('lac');
    for (let i = 0; i < lab.length; i++) {
      if (lab[i] < 0 || this.own[i]) continue;
      const t = edge[lab[i]] ? 'mer' : 'lac';
      if (this.tagT[i] !== t) { this.setCell(i, t === 'mer' ? sea : lake, 1); this.tagT[i] = t; this.tagC[i] = TYPES[t].colour; }
    }
    this.changed = false;
  };
  World.prototype.cellOf = function (x, y) {
    const s = this.bw / this.gw, gx = Math.floor(x / s), gy = Math.floor(y / s);
    if (gx < 0 || gy < 0 || gx >= this.gw || gy >= this.gh) return -1;
    return gy * this.gw + gx;
  };
  World.prototype.selectAt = function (x, y) {
    this.sel.fill(0);
    const c = this.cellOf(x, y);
    if (c < 0 || this.h[c] >= SEA) return null;
    const { lab } = this.bodies(), L = lab[c];
    let n = 0;
    for (let i = 0; i < lab.length; i++) if (lab[i] === L) { this.sel[i] = 1; n++; }
    return { type: this.tagT[c], colour: this.tagC[c], cells: n };
  };
  World.prototype.clearSel = function () { this.sel.fill(0); };
  World.prototype.setSelected = function (type, colour) {
    const p = World.params(type, colour);
    for (let i = 0; i < this.sel.length; i++) if (this.sel[i]) { this.setCell(i, p, 1); this.own[i] = 1; this.tagT[i] = type; this.tagC[i] = colour; }
  };
  World.prototype.paintWater = function (x, y, r, type, colour, strength) {
    const p = World.params(type, colour);
    this.cells(x, y, r, (i, f) => {
      if (this.h[i] >= SEA + .03) return;
      this.setCell(i, p, Math.min(1, f * strength)); this.own[i] = 1;
      if (f > .4) { this.tagT[i] = type; this.tagC[i] = colour; }
    });
  };
  World.prototype.render = function (ctx, t) {
    const { gw, gh, rw, rh, h, dp, sh, an, sel, soil } = this, d = this.img.data;
    const fx = gw / rw, fy = gh / rh, ts = t * .001;
    const o1 = ((ts * 9) | 0) % rw, o2 = ((ts * 5) | 0) % rh, o3 = ((ts * 4) | 0) % rw, of = ((ts * 26) | 0) % rw;
    const pulse = .07 + .06 * Math.sin(ts * 3);
    for (let y = 0; y < rh; y++) {
      const gy = Math.min(gh - 1.001, Math.max(0, (y + .5) * fy - .5)), y0 = gy | 0, v = gy - y0, cyN = Math.min(gh - 1, Math.round((y + .5) * fy - .5));
      const yo2 = ((y + o2) % rh) * rw, yr = y * rw;
      for (let x = 0; x < rw; x++) {
        const gx = Math.min(gw - 1.001, Math.max(0, (x + .5) * fx - .5)), x0 = gx | 0, u = gx - x0, i0 = y0 * gw + x0;
        const a = h[i0], b = h[i0 + 1], c = h[i0 + gw], e4 = h[i0 + gw + 1];
        const p = yr + x, n1 = this.n1[p], n2 = this.n2[p], n3 = this.n3[p], g = this.grain[p];
        let hh = a + (b - a) * u + (c - a) * v + (a - b - c + e4) * u * v + (n2 - .5) * .028 + (n3 - .5) * .01;
        const ci = cyN * gw + Math.min(gw - 1, Math.round((x + .5) * fx - .5));
        let r, gg, bb;
        if (hh < SEA) {
          const dep = SEA - hh, k = sm(0, .3, dep), j = ci * 3;
          r = sh[j] + (dp[j] - sh[j]) * k; gg = sh[j + 1] + (dp[j + 1] - sh[j + 1]) * k; bb = sh[j + 2] + (dp[j + 2] - sh[j + 2]) * k;
          const bed = (1 - sm(0, .085, dep)) * .6, bn = .85 + .25 * n1;
          r += (BED[0] * bn - r) * bed; gg += (BED[1] * bn - gg) * bed; bb += (BED[2] * bn - bb) * bed;
          const q = ci * 4, sw = an[q], rp = an[q + 1], fl = an[q + 2], rd = an[q + 3];
          let L = (n1 - .5) * .06, F = 0;
          if (sw > .01) {
            /* Sea: swell in broad bands, wave crests running parallel to the coast towards the beach, broken foam, glints. */
            L += sw * (Math.sin(x * .035 + y * .022 - ts * .9 + n1 * 5) * .06 * (.3 + .7 * k) + (this.w1[yr + (x + o1) % rw] - .5) * .1 * k);
            if (dep < .16) {
              const ph = dep * 70 + ts * 1.7 + n1 * 1.5, crest = Math.pow(.5 + .5 * Math.sin(ph), 10) * (1 - dep / .16);
              F += sw * crest * (.25 + .5 * (this.w2[yo2 + (x + o3) % rw] > .45 ? 1 : .3));
            }
            if (dep < .03) { const f = 1 - dep / .03, br = this.n3[yr + (x + o1) % rw]; F += sw * f * f * (.35 + .45 * Math.max(0, Math.sin(ts * 1.7 - dep * 70))) * (br > .35 ? 1 : .35); }

          }
          const lk = Math.min(1, Math.max(0, (rp - .3) / .3)) * (1 - sw) * (1 - fl);
          if (lk > .01) {
            /* Lake: the banks reflected as a dark green band, wind patches drifting slowly, fine ripple lines catching the light. */
            if (dep < .08) { const m = (1 - dep / .08) * .42 * lk; r += (40 - r) * m; gg += (56 - gg) * m; bb += (40 - bb) * m; }
            const pw = this.n1[yr + (((x + ts * 7) | 0) % rw)] * .6 + this.w2[yo2 + (x + o3) % rw] * .4;
            L += lk * ((pw - .5) * .16 + (.5 - y / rh) * .07);
            const line = Math.sin(x * .55 + y * .3 + n2 * 9 - ts * 1.3);
            if (line > .93 && pw > .52 && n3 > .45) F += lk * (line - .93) * 14 * .22 * (.4 + .6 * k);
          }
          if (fl > .01) {
            /* River: streaks stretched along the current and scrolled downstream, a darker channel, white water at the banks. */
            const fx2 = this.flow[ci * 2], fy2 = this.flow[ci * 2 + 1], ua = x * fx2 + y * fy2, va = y * fx2 - x * fy2;
            const wx = v1 => ((v1 % rw) + rw) % rw, wy = v1 => ((v1 % rh) + rh) % rh;
            const s1 = this.w1[wy((va * 1.1) | 0) * rw + wx((ua * .22 - ts * 34) | 0)], s2 = this.w2[wy((va * .8 + 41) | 0) * rw + wx((ua * .14 - ts * 22) | 0)];
            const st = s1 * s2;
            L += fl * ((st - .3) * .8 - k * .1);
            if (st > .46) F += fl * Math.min(.5, (st - .46) * 3);
            if (dep < .05) F += fl * (1 - dep / .05) * (s1 > .45 ? .6 : .15);
          }
          if (rd > .15) {
            /* Marsh: murky and still, floating algae drifting very slowly, reeds and grass in the shallows. */
            const al = this.n1[(yr + ((x + (ts * 1.5 | 0)) % rw))];
            const am = Math.min(1, Math.max(0, (al * .6 + n2 * .4 - .56) * 6)) * rd * .7;
            r += (96 - r) * am; gg += (104 - gg) * am; bb += (56 - bb) * am;
            if (dep < .13) {
              const m = Math.min(1, Math.max(0, (n3 - (.62 - .1 * rd)) * 6)) * rd * (1 - dep / .13);
              const vn = .8 + .35 * n2;
              r += (REED[0] * vn - r) * m; gg += (REED[1] * vn - gg) * m; bb += (REED[2] * vn - bb) * m;
            }
            L -= rd * .04;
          }
          if (F > 0) { F = Math.min(.85, F); r += (226 - r) * F; gg += (232 - gg) * F; bb += (228 - bb) * F; }
          if (sel[ci] && dep < .06) L += pulse * (1 - dep / .06) * 1.6;
          r *= 1 + L; gg *= 1 + L; bb *= 1 + L * .9;
        } else {
          const e = hh - SEA, s = SOILS[soil[ci]].c(n1, n2, g), m = sm(.03, .07, e + (n1 - .5) * .03), wet = 1 - sm(0, .014, e);
          const sr = SAND[0] + g * .5 + (WET[0] - SAND[0]) * wet, sg = SAND[1] + g * .5 + (WET[1] - SAND[1]) * wet, sb = SAND[2] + g * .5 + (WET[2] - SAND[2]) * wet;
          r = sr + (s[0] - sr) * m; gg = sg + (s[1] - sg) * m; bb = sb + (s[2] - sb) * m;
        }
        const o = p * 4; d[o] = r; d[o + 1] = gg; d[o + 2] = bb; d[o + 3] = 255;
      }
    }
    this.cx.putImageData(this.img, 0, 0);
    ctx.imageSmoothingEnabled = true; ctx.imageSmoothingQuality = 'high';
    ctx.drawImage(this.cv, 0, 0, ctx.canvas.width, ctx.canvas.height);
    this.decorate(ctx, ts);
  };
  /* Things drawn over the water: lily pads and reed tufts on marshes, rings where a fish rises on lakes. */
  World.prototype.decorate = function (ctx, ts) {
    const { gw, gh, h, an } = this, cs = this.bw / gw, k = ctx.canvas.width / this.bw;
    const hash = i => { let x = (i * 2654435761) >>> 0; x ^= x >>> 15; x = Math.imul(x, 2246822519) >>> 0; x ^= x >>> 13; return (x >>> 0) / 4294967296; };
    if (this.decoDirty !== false) {
      this.pads = []; this.reeds = []; this.lakeCells = []; this.seaCells = []; this.riverCells = [];
      for (let i = 0; i < gw * gh; i++) {
        const dep = SEA - h[i]; if (dep <= 0) continue;
        const rd = an[i * 4 + 3], sw = an[i * 4], fl = an[i * 4 + 2], u = hash(i), x = (i % gw + hash(i + 7)) * cs, y = ((i / gw | 0) + hash(i + 13)) * cs;
        if (rd > .5 && dep > .015 && dep < .1 && u < .04) this.pads.push({ x, y, r: 1.8 + hash(i + 3) * 2.6, a: hash(i + 5) * 6.28, c: hash(i + 9) });
        if (rd > .5 && dep < .05 && u > .93) this.reeds.push({ x, y, n: 4 + (hash(i + 11) * 5 | 0), s: hash(i + 17) });
        if (sw < .3 && rd < .3 && fl < .3 && dep > .05) this.lakeCells.push(i);
        if (sw > .5 && dep > .1) this.seaCells.push(i);
        if (fl > .5 && dep > .03) this.riverCells.push(i);
      }
      this.drops = []; this.glints = []; this.bits = []; this.decoDirty = false;
    }
    ctx.save(); ctx.scale(k, k);
    for (const p of this.pads) {
      ctx.fillStyle = p.c < .3 ? 'rgb(92,108,58)' : 'rgb(70,90,48)';
      ctx.beginPath(); ctx.moveTo(p.x, p.y); ctx.arc(p.x, p.y, p.r, p.a + .5, p.a + 6.28); ctx.closePath(); ctx.fill();
      ctx.strokeStyle = 'rgba(30,40,24,.45)'; ctx.lineWidth = .6; ctx.stroke();
      if (p.c > .85) { ctx.fillStyle = 'rgba(226,214,206,.9)'; ctx.beginPath(); ctx.arc(p.x + p.r * .2, p.y - p.r * .2, p.r * .35, 0, 7); ctx.fill(); }
    }
    ctx.lineCap = 'round';
    for (const rd of this.reeds) {
      for (let j = 0; j < rd.n; j++) {
        const a = -1.57 + (j / rd.n - .5) * 1.1 + Math.sin(ts * .8 + rd.s * 9 + j) * .05, len = 5 + ((rd.s * 31 + j * 7) % 5);
        ctx.strokeStyle = j % 3 ? 'rgba(74,86,44,.95)' : 'rgba(120,112,64,.95)'; ctx.lineWidth = 1;
        ctx.beginPath(); ctx.moveTo(rd.x, rd.y); ctx.lineTo(rd.x + Math.cos(a) * len, rd.y + Math.sin(a) * len); ctx.stroke();
      }
      ctx.fillStyle = 'rgba(92,64,40,.95)'; ctx.fillRect(rd.x - 1, rd.y - 9, 2, 3.5);
    }
    if (this.seaCells.length) {
      /* Sun glints: short, sparse flecks that flicker on the open sea. */
      const want = Math.min(70, Math.ceil(this.seaCells.length / 160));
      this.glints = this.glints.filter(g => ts - g.t0 < g.life);
      while (this.glints.length < want) {
        const i = this.seaCells[(Math.random() * this.seaCells.length) | 0];
        this.glints.push({ x: (i % gw + Math.random()) * cs, y: ((i / gw | 0) + Math.random()) * cs, t0: ts + Math.random() * .8, life: .5 + Math.random() * .7, l: 1.5 + Math.random() * 2.5 });
      }
      for (const g of this.glints) {
        const a = (ts - g.t0) / g.life; if (a < 0) continue;
        ctx.strokeStyle = 'rgba(226,234,230,' + (.55 * Math.sin(a * Math.PI)).toFixed(3) + ')'; ctx.lineWidth = .8;
        ctx.beginPath(); ctx.moveTo(g.x - g.l, g.y); ctx.lineTo(g.x + g.l, g.y); ctx.stroke();
      }
    }
    const dt = this.lastTs ? Math.min(.1, ts - this.lastTs) : 0; this.lastTs = ts;
    if (this.riverCells.length) {
      /* Bits of foam and the odd leaf carried downstream. */
      const want = Math.min(40, Math.ceil(this.riverCells.length / 25));
      this.bits = this.bits.filter(b => {
        const c = this.cellOf(b.x, b.y);
        if (c < 0 || h[c] >= SEA - .02 || ts - b.t0 > b.life) return false;
        const sp = 16 * (.6 + .8 * Math.min(1, (SEA - h[c]) / .12));
        b.r = Math.atan2(this.flow[c * 2 + 1], this.flow[c * 2]); b.x += this.flow[c * 2] * sp * dt; b.y += this.flow[c * 2 + 1] * sp * dt; return true;
      });
      while (this.bits.length < want) {
        const i = this.riverCells[(Math.random() * this.riverCells.length) | 0];
        this.bits.push({ x: (i % gw + Math.random()) * cs, y: ((i / gw | 0) + Math.random()) * cs, t0: ts, life: 3 + Math.random() * 5, leaf: Math.random() < .15, a: Math.random() * 6.28 });
      }
      for (const b of this.bits) {
        const f = Math.min(1, (ts - b.t0) / .6, (b.t0 + b.life - ts) / .6);
        if (b.leaf) { ctx.fillStyle = 'rgba(124,98,52,' + (.9 * f).toFixed(3) + ')'; ctx.beginPath(); ctx.ellipse(b.x, b.y, 2.4, 1.2, b.a + ts * .4, 0, 7); ctx.fill(); }
        else { ctx.fillStyle = 'rgba(224,232,228,' + (.5 * f).toFixed(3) + ')'; ctx.beginPath(); ctx.ellipse(b.x, b.y, 1.8, .8, b.r || 0, 0, 7); ctx.fill(); }
      }
    }
    if (this.lakeCells.length) {
      const want = Math.min(6, Math.ceil(this.lakeCells.length / 900));
      this.drops = this.drops.filter(d => ts - d.t0 < 3.2);
      while (this.drops.length < want) {
        const i = this.lakeCells[(Math.random() * this.lakeCells.length) | 0];
        this.drops.push({ x: (i % gw + .5) * cs, y: ((i / gw | 0) + .5) * cs, t0: ts + Math.random() * 2.5 });
      }
      for (const d of this.drops) {
        const a = ts - d.t0; if (a < 0) continue;
        for (let j = 0; j < 2; j++) {
          const b = a - j * .45; if (b <= 0) continue;
          const r = b * 9, al = Math.max(0, .32 * (1 - b / 2.8));
          ctx.strokeStyle = 'rgba(220,232,230,' + al.toFixed(3) + ')'; ctx.lineWidth = .9;
          ctx.beginPath(); ctx.ellipse(d.x, d.y, r, r * .8, 0, 0, 7); ctx.stroke();
        }
      }
    }
    ctx.restore();
  };
  /* Runs one or more worlds at about 30 frames a second until stop() is called. */
  function loop(step) {
    let alive = true, last = 0;
    function f(t) { if (!alive) return; if (t - last > 30) { const dt = last ? Math.min(.1, (t - last) / 1000) : 0; last = t; step(t, dt); } requestAnimationFrame(f); }
    requestAnimationFrame(f);
    return () => { alive = false; };
  }
  window.Ile = { World, COLOURS, TYPES, SOILS, SEA, loop };
})();
