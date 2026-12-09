/* Palier 2 · eau et chemins : dessin des maquettes (terrain, eau, chemins, ponts, décor). */
(function () {
  function rng(seed) { return function () { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296; }; }
  function vnoise(seed, cell, W, H) {
    const R = rng(seed), gw = Math.ceil(W / cell) + 2, gh = Math.ceil(H / cell) + 2, g = new Float32Array(gw * gh);
    for (let i = 0; i < g.length; i++) g[i] = R();
    const s = t => t * t * (3 - 2 * t);
    return (x, y) => {
      const gx = x / cell, gy = y / cell, x0 = gx | 0, y0 = gy | 0, u = s(gx - x0), v = s(gy - y0);
      const a = g[y0 * gw + x0], b = g[y0 * gw + x0 + 1], c = g[(y0 + 1) * gw + x0], d = g[(y0 + 1) * gw + x0 + 1];
      return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v;
    };
  }
  function canvas(W, H) { const c = document.createElement('canvas'); c.width = W; c.height = H; return c; }

  /* Painted grass ground, earthy and muted, with worn patches. */
  function terrain(W, H, seed) {
    const cv = canvas(W, H), ctx = cv.getContext('2d'), img = ctx.createImageData(W, H), d = img.data;
    const n1 = vnoise(seed, 110, W, H), n2 = vnoise(seed + 1, 34, W, H), n3 = vnoise(seed + 2, 9, W, H), R = rng(seed + 3);
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
      const f = n1(x, y) * .6 + n2(x, y) * .3 + n3(x, y) * .1, grain = (R() - .5) * 12;
      let c = [80 + f * 34, 96 + f * 30, 56 + f * 16];
      if (f > .6) { const t = Math.min(1, (f - .6) * 4); c = c.map((v, i) => v + ([112, 100, 70][i] - v) * t * .7); }
      const i = (y * W + x) * 4; d[i] = c[0] + grain; d[i + 1] = c[1] + grain; d[i + 2] = c[2] + grain; d[i + 3] = 255;
    }
    ctx.putImageData(img, 0, 0);
    ctx.lineWidth = 1; ctx.strokeStyle = 'rgba(46,62,28,.55)';
    for (let k = 0; k < W * H / 260; k++) {
      const x = R() * W, y = R() * H;
      ctx.beginPath(); ctx.moveTo(x, y); ctx.lineTo(x - 2, y - 4); ctx.moveTo(x + 1, y); ctx.lineTo(x + 1, y - 5); ctx.moveTo(x + 2, y); ctx.lineTo(x + 4, y - 3); ctx.stroke();
    }
    return cv;
  }

  /* A trace: points {x, y, tx, ty, w}; tangent (tx, ty) is the curvature handle. */
  function sample(points, step) {
    const out = [];
    if (points.length === 1) { const p = points[0]; return [{ x: p.x, y: p.y, w: p.w, nx: 0, ny: 0 }]; }
    for (let i = 0; i < points.length - 1; i++) {
      const a = points[i], b = points[i + 1];
      const p0 = [a.x, a.y], p1 = [a.x + a.tx, a.y + a.ty], p2 = [b.x - b.tx, b.y - b.ty], p3 = [b.x, b.y];
      const len = Math.hypot(b.x - a.x, b.y - a.y) + Math.hypot(a.tx, a.ty) + Math.hypot(b.tx, b.ty);
      const n = Math.max(6, Math.ceil(len / (step || 5)));
      for (let k = (i ? 1 : 0); k <= n; k++) {
        const t = k / n, u = 1 - t;
        const x = u * u * u * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t * t * t * p3[0];
        const y = u * u * u * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t * t * t * p3[1];
        const s = t * t * (3 - 2 * t);
        out.push({ x, y, w: a.w + (b.w - a.w) * s });
      }
    }
    for (let i = 0; i < out.length; i++) {
      const p = out[Math.max(0, i - 1)], q = out[Math.min(out.length - 1, i + 1)];
      const dx = q.x - p.x, dy = q.y - p.y, l = Math.hypot(dx, dy) || 1;
      out[i].nx = -dy / l; out[i].ny = dx / l;
    }
    return out;
  }
  function strokeVar(ctx, S, widthOf, color, off) {
    ctx.strokeStyle = color; ctx.lineCap = 'round'; ctx.lineJoin = 'round';
    if (S.length === 1) { ctx.fillStyle = color; ctx.beginPath(); ctx.arc(S[0].x, S[0].y, widthOf(S[0].w) / 2, 0, 7); ctx.fill(); return; }
    for (let i = 0; i < S.length - 1; i++) {
      const a = S[i], b = S[i + 1], o = off ? off((a.w + b.w) / 2) : 0;
      ctx.lineWidth = Math.max(.5, widthOf((a.w + b.w) / 2));
      ctx.beginPath(); ctx.moveTo(a.x + a.nx * o, a.y + a.ny * o); ctx.lineTo(b.x + b.nx * o, b.y + b.ny * o); ctx.stroke();
    }
  }
  function layer(ctx, blur, fn) {
    const L = canvas(ctx.canvas.width, ctx.canvas.height), g = L.getContext('2d');
    fn(g);
    ctx.save(); ctx.filter = blur ? 'blur(' + blur + 'px)' : 'none'; ctx.drawImage(L, 0, 0); ctx.restore();
  }
  const mix = (a, b, t) => 'rgb(' + a.map((v, i) => Math.round(v + (b[i] - v) * t)).join(',') + ')';

  /* Rivers and lakes share one pass, so a river flows into a lake's shore. */
  /* Chamfer distance (in cells) from every cell to the nearest cell where inside[i] is false. */
  function distance(inside, W, H) {
    const D = new Float32Array(W * H), BIG = 1e6, a = 1, b = 1.414;
    for (let i = 0; i < D.length; i++) D[i] = inside[i] ? BIG : 0;
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
      const i = y * W + x; if (!D[i]) continue; let v = D[i];
      if (x > 0) v = Math.min(v, D[i - 1] + a);
      if (y > 0) { v = Math.min(v, D[i - W] + a); if (x > 0) v = Math.min(v, D[i - W - 1] + b); if (x < W - 1) v = Math.min(v, D[i - W + 1] + b); }
      D[i] = v;
    }
    for (let y = H - 1; y >= 0; y--) for (let x = W - 1; x >= 0; x--) {
      const i = y * W + x; if (!D[i]) continue; let v = D[i];
      if (x < W - 1) v = Math.min(v, D[i + 1] + a);
      if (y < H - 1) { v = Math.min(v, D[i + W] + a); if (x < W - 1) v = Math.min(v, D[i + W + 1] + b); if (x > 0) v = Math.min(v, D[i + W - 1] + b); }
      D[i] = v;
    }
    return D;
  }

  function water(ctx, rivers, lakes, fast) {
    const RS = rivers.map(r => sample(r.points));
    const Wf = ctx.canvas.width, Hf = ctx.canvas.height, K = fast ? 3 : 2, W = Math.ceil(Wf / K), H = Math.ceil(Hf / K);
    const M = canvas(W, H), m = M.getContext('2d');
    m.scale(1 / K, 1 / K);
    RS.forEach(S => strokeVar(m, S, w => w, '#fff'));
    lakes.forEach(L => L.forEach(c => { m.fillStyle = '#fff'; m.beginPath(); m.arc(c.x, c.y, c.r, 0, 7); m.fill(); }));
    const A = m.getImageData(0, 0, W, H).data, n = W * H, ins = new Uint8Array(n), out = new Uint8Array(n);
    for (let i = 0; i < n; i++) { ins[i] = A[i * 4 + 3] > 127 ? 1 : 0; out[i] = 1 - ins[i]; }
    const Din = distance(ins, W, H), Dout = distance(out, W, H);
    const img = m.createImageData(W, H), d = img.data, nz = vnoise(9, 14, W, H), nz2 = vnoise(10, 5, W, H), R = rng(12);
    const edge = [96, 120, 110], mid = [58, 88, 92], deep = [28, 48, 62], mud = [84, 72, 52], wet = [62, 54, 40];
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
      const i = y * W + x, o = i * 4, wob = (nz(x, y) - .5) * 3;
      let c, al = 255;
      if (ins[i]) {
        const t = Math.min(1, Math.max(0, (Din[i] * K + wob * 2) / 34));
        c = t < .35 ? edge.map((v, j) => v + (mid[j] - v) * (t / .35)) : mid.map((v, j) => v + (deep[j] - v) * Math.pow((t - .35) / .65, .9));
        c = c.map(v => v + (nz2(x, y) - .5) * 8);
      } else {
        const dd = Dout[i] * K + wob * 2.5;
        if (dd > 13) { al = 0; c = [0, 0, 0]; }
        else { const t = dd / 13; c = wet.map((v, j) => v + (mud[j] - v) * Math.min(1, t * 1.6)); al = 255 * (1 - Math.pow(t, 2.2)); }
        c = c.map(v => v + (R() - .5) * 10);
      }
      d[o] = c[0]; d[o + 1] = c[1]; d[o + 2] = c[2]; d[o + 3] = al;
    }
    m.setTransform(1, 0, 0, 1, 0, 0); m.putImageData(img, 0, 0);
    ctx.save(); ctx.imageSmoothingEnabled = true; ctx.filter = 'blur(1.2px)'; ctx.drawImage(M, 0, 0, W * K, H * K); ctx.restore();
    layer(ctx, 1, g => { // soft sky reflections
      const R = rng(7);
      g.lineCap = 'round';
      RS.forEach(S => {
        for (let i = 4; i < S.length - 4; i += 9) {
          if (R() < .45) continue;
          const a = S[i], b = S[i + 3], o = (R() - .5) * a.w * .55;
          g.strokeStyle = 'rgba(214,226,224,' + (.10 + R() * .10) + ')'; g.lineWidth = 1.4;
          g.beginPath(); g.moveTo(a.x + a.nx * o, a.y + a.ny * o); g.lineTo(b.x + b.nx * o, b.y + b.ny * o); g.stroke();
        }
      });
      lakes.forEach(L => L.forEach((c, j) => {
        if (j % 3) return;
        g.strokeStyle = 'rgba(214,226,224,.12)'; g.lineWidth = 1.4;
        const x = c.x + (R() - .5) * c.r * .6, y = c.y + (R() - .5) * c.r * .6, l = c.r * (.18 + R() * .2); g.beginPath(); g.moveTo(x - l, y + l * .12); g.lineTo(x + l, y - l * .12); g.stroke();
      }));
    });
  }

  /* Roads and paths: all edges first, then all cores, so crossings melt together. */
  function roads(ctx, list) {
    const S = list.map(r => ({ r, S: sample(r.points) }));
    layer(ctx, 6, g => S.forEach(({ r, S }) => strokeVar(g, S, w => w + (r.kind === 'route' ? 14 : 10), r.kind === 'route' ? '#6c6440' : '#73704a')));
    layer(ctx, 2.2, g => S.forEach(({ r, S }) => strokeVar(g, S, w => r.kind === 'route' ? w : w * .8, r.kind === 'route' ? '#7d6a51' : '#8a7a5a')));
    layer(ctx, 1.4, g => S.forEach(({ r, S }) => { // worn centre
      strokeVar(g, S, w => w * (r.kind === 'route' ? .55 : .4), r.kind === 'route' ? '#87735a' : '#958563');
    }));
    layer(ctx, .7, g => S.forEach(({ r, S }) => {
      if (r.kind !== 'route') return;
      [-1, 1].forEach(sd => strokeVar(g, S, () => 2.6, '#5e4f3b', w => sd * w * .26));
    }));
    layer(ctx, 0, g => { // gravel and stones
      const R = rng(5);
      S.forEach(({ r, S }) => S.forEach((p, i) => {
        if (i % 2) return;
        const o = (R() - .5) * p.w * .9;
        g.fillStyle = R() < .5 ? 'rgba(160,146,116,.55)' : 'rgba(60,50,38,.45)';
        g.beginPath(); g.arc(p.x + p.nx * o, p.y + p.ny * o, .7 + R() * (r.kind === 'route' ? 1.3 : .9), 0, 7); g.fill();
      }));
    });
  }

  function crossings(roadList, riverList) {
    const out = [];
    roadList.forEach(rd => {
      const A = sample(rd.points, 4);
      riverList.forEach(rv => {
        const B = sample(rv.points, 4);
        for (let i = 0; i < A.length - 1; i++) for (let j = 0; j < B.length - 1; j++) {
          const p = A[i], p2 = A[i + 1], q = B[j], q2 = B[j + 1];
          const r = [p2.x - p.x, p2.y - p.y], s = [q2.x - q.x, q2.y - q.y], den = r[0] * s[1] - r[1] * s[0];
          if (!den) continue;
          const t = ((q.x - p.x) * s[1] - (q.y - p.y) * s[0]) / den, u = ((q.x - p.x) * r[1] - (q.y - p.y) * r[0]) / den;
          if (t < 0 || t > 1 || u < 0 || u > 1) continue;
          const l = Math.hypot(r[0], r[1]), dx = r[0] / l, dy = r[1] / l;
          const cross = Math.abs(dx * s[1] / Math.hypot(s[0], s[1]) - dy * s[0] / Math.hypot(s[0], s[1])) || 1;
          out.push({ x: p.x + r[0] * t, y: p.y + r[1] * t, a: Math.atan2(dy, dx), len: (q.w + 30) / Math.max(.5, cross), road: rd });
        }
      });
    });
    return out;
  }

  function bridges(ctx, list) {
    const R = rng(3);
    list.forEach(b => {
      const stone = b.road.kind === 'route', w = stone ? b.road.points[0].w + 10 : 15, L = b.len;
      ctx.save(); ctx.translate(b.x, b.y); ctx.rotate(b.a);
      ctx.fillStyle = 'rgba(8,14,18,.38)'; ctx.filter = 'blur(3px)'; ctx.fillRect(-L / 2 + 3, -w / 2 + 6, L, w); ctx.filter = 'none';
      if (stone) {
        const P = 6; // parapet thickness
        ctx.fillStyle = '#5e594f'; ctx.fillRect(-L / 2, -w / 2, L, w);
        let row = 0;
        for (let yy = -w / 2 + P + 1; yy < w / 2 - P - 1; yy += 7, row++) for (let xx = -L / 2 + 1 - (row & 1) * 5; xx < L / 2 - 1; xx += 10) {
          const x0 = Math.max(-L / 2 + 1, xx), x1 = Math.min(L / 2 - 1, xx + 9), v = .88 + R() * .22;
          ctx.fillStyle = 'rgb(' + [146, 136, 118].map(c => Math.round(c * v)).join(',') + ')';
          ctx.beginPath(); ctx.roundRect(x0, yy, x1 - x0, 6, 1.5); ctx.fill();
        }
        [-w / 2, w / 2 - P].forEach(y => {
          for (let xx = -L / 2; xx < L / 2; xx += 12) {
            const v = .9 + R() * .18; ctx.fillStyle = 'rgb(' + [118, 111, 98].map(c => Math.round(c * v)).join(',') + ')';
            ctx.fillRect(xx + .5, y + .5, Math.min(11, L / 2 - xx - .5), P - 1);
          }
          ctx.fillStyle = 'rgba(230,222,204,.22)'; ctx.fillRect(-L / 2, y + .5, L, 1.2);
        });
        ctx.fillStyle = '#6b6457'; [-L / 2 - 2, L / 2 - 7].forEach(x => { ctx.fillRect(x, -w / 2 - 3, 9, P + 5); ctx.fillRect(x, w / 2 - P - 2, 9, P + 5); });
        ctx.strokeStyle = '#191714'; ctx.lineWidth = 1.4; ctx.strokeRect(-L / 2, -w / 2, L, w);
        [-w / 2 - 3, w / 2 - P - 2].forEach(y => { ctx.strokeRect(-L / 2 - 2, y, 9, P + 5); ctx.strokeRect(L / 2 - 7, y, 9, P + 5); });
      } else {
        ctx.fillStyle = '#4a3624'; ctx.fillRect(-L / 2, -w / 2, L, w);
        for (let x = -L / 2 + 1; x < L / 2 - 1; x += 4.2) {
          const v = .82 + R() * .3; ctx.fillStyle = 'rgb(' + [128, 96, 64].map(c => Math.round(c * v)).join(',') + ')';
          ctx.fillRect(x, -w / 2 + 1, 3.4, w - 2 - R() * 1.5);
        }
        ctx.strokeStyle = '#2a1e14'; ctx.lineWidth = 1.6;
        ctx.beginPath(); ctx.moveTo(-L / 2, -w / 2 - .5); ctx.lineTo(L / 2, -w / 2 - .5); ctx.moveTo(-L / 2, w / 2 + .5); ctx.lineTo(L / 2, w / 2 + .5); ctx.stroke();
        ctx.fillStyle = '#2a1e14'; for (let x = -L / 2; x <= L / 2; x += L / 4) { ctx.fillRect(x - 1.5, -w / 2 - 2, 3, 3); ctx.fillRect(x - 1.5, w / 2 - 1, 3, 3); }
      }
      ctx.restore();
    });
  }

  /* Decor elements; clearing removes those under water or a road. */
  function forest(seed, rect, count, spacing) {
    const R = rng(seed), out = [];
    for (let i = 0; i < count * 8 && out.length < count; i++) {
      const x = rect[0] + R() * rect[2], y = rect[1] + R() * rect[3];
      if (out.some(t => Math.hypot(t.x - x, t.y - y) < spacing)) continue;
      out.push({ x, y, s: 13 + R() * 8, kind: R() < .18 ? 'bush' : (R() < .08 ? 'rock' : 'tree'), v: R() });
    }
    return out;
  }
  function blocked(t, rivers, roadList, lakes) {
    const hit = (pts, pad) => sample(pts, 8).some(p => Math.hypot(p.x - t.x, p.y - t.y) < p.w / 2 + pad);
    return rivers.some(r => hit(r.points, 14)) || roadList.some(r => hit(r.points, 10)) || lakes.some(L => L.some(c => Math.hypot(c.x - t.x, c.y - t.y) < c.r + 14));
  }
  function decor(ctx, items) {
    items.forEach(t => { ctx.fillStyle = 'rgba(10,14,8,.36)'; ctx.beginPath(); ctx.ellipse(t.x + 8, t.y + 9, t.s * 1.05, t.s * .85, 0, 0, 7); ctx.fill(); });
    items.forEach(t => {
      const R = rng(Math.floor(t.v * 1e6));
      if (t.kind === 'rock') {
        ctx.fillStyle = '#77736a'; ctx.strokeStyle = '#1e1c18'; ctx.lineWidth = 1.4; ctx.beginPath();
        for (let k = 0; k < 7; k++) { const a = k / 7 * 6.283, rr = t.s * .55 * (.75 + R() * .35); k ? ctx.lineTo(t.x + Math.cos(a) * rr, t.y + Math.sin(a) * rr * .8) : ctx.moveTo(t.x + rr, t.y); }
        ctx.closePath(); ctx.fill(); ctx.stroke();
        ctx.fillStyle = 'rgba(220,214,200,.25)'; ctx.beginPath(); ctx.arc(t.x - t.s * .15, t.y - t.s * .15, t.s * .2, 0, 7); ctx.fill();
        return;
      }
      const s = t.kind === 'bush' ? t.s * .55 : t.s, n = t.kind === 'bush' ? 3 : 5, blobs = [];
      for (let k = 0; k < n; k++) { const a = R() * 6.283, d = R() * s * .45; blobs.push([t.x + Math.cos(a) * d, t.y + Math.sin(a) * d, s * (.5 + R() * .3)]); }
      ctx.fillStyle = '#161d11'; blobs.forEach(([x, y, r]) => { ctx.beginPath(); ctx.arc(x, y, r + 1.6, 0, 7); ctx.fill(); });
      const pal = t.kind === 'bush' ? ['#4a5a30', '#53653a', '#44552c'] : ['#34472a', '#3d5230', '#2f4026'];
      blobs.forEach(([x, y, r], k) => { ctx.fillStyle = pal[k % 3]; ctx.beginPath(); ctx.arc(x, y, r, 0, 7); ctx.fill(); });
      blobs.forEach(([x, y, r]) => { ctx.fillStyle = 'rgba(128,146,84,.22)'; ctx.beginPath(); ctx.arc(x - r * .3, y - r * .35, r * .45, 0, 7); ctx.fill(); });
    });
  }

  /* Whole scene, in paint order. */
  function scene(ctx, ground, s) {
    ctx.drawImage(ground, 0, 0);
    roads(ctx, s.roads);
    water(ctx, s.rivers, s.lakes, s.fast);
    bridges(ctx, crossings(s.roads, s.rivers));
    decor(ctx, s.clear ? s.decor.filter(t => !blocked(t, s.rivers, s.roads, s.lakes)) : s.decor);
  }

  window.Eau = { rng, terrain, sample, scene, forest };
})();
