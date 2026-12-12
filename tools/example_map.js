// Bakes the default map « Exemple » (ADR-0022 §7) into data/example_map/: node tools/example_map.js
// The relief, the drainage and the paths are those of the approved picture (docs/maquettes/eau-iles/carte.js, seed 7);
// here they become heights, ground weights, details, rivers, paths and decor of the game. Positions are in world units
// from the corner of the starting area; images hold 4 x 4 chunks of 256 texels, each with its own palette (map.json).
const fs=require('fs'),zlib=require('zlib');
const W=1600,G=400,SEED=7;
const cl=(x,a=0,b=1)=>x<a?a:x>b?b:x,ss=(a,b,x)=>{x=cl((x-a)/(b-a));return x*x*(3-2*x)},mix=(a,b,t)=>a+(b-a)*t;
function hash(x,y,s){let h=Math.imul(x,374761393)+Math.imul(y,668265263)+Math.imul(s+SEED*131,1274126177)|0;h=Math.imul(h^h>>>13,1274126177);return((h^h>>>16)>>>0)/4294967296}
function vn(x,y,s){const i=Math.floor(x),j=Math.floor(y),f=x-i,g=y-j,u=f*f*(3-2*f),v=g*g*(3-2*g);return mix(mix(hash(i,j,s),hash(i+1,j,s),u),mix(hash(i,j+1,s),hash(i+1,j+1,s),u),v)}
function fbm(x,y,s,o=5){let a=.5,t=0,n=0;for(let k=0;k<o;k++){t+=a*vn(x,y,s+k*17);n+=a;a*=.5;const q=x*1.62-y*1.18;y=x*1.18+y*1.62;x=q}return t/n}
const segd=(x,y,P)=>{let m=9;for(let i=0;i+1<P.length;i++){const[a,b]=P[i],[c,d]=P[i+1],dx=c-a,dy=d-b,t=cl(((x-a)*dx+(y-b)*dy)/(dx*dx+dy*dy));m=Math.min(m,Math.hypot(x-a-dx*t,y-b-dy*t))}return m};
const LAND=[[.49,.5,.27],[.64,.33,.21],[.31,.4,.17],[.7,.66,.15],[.35,.68,.15],[.78,.77,.07],[.22,.27,.08],[.89,.86,.035],[.1,.5,.028],[.17,.87,.04],[.21,.9,.025],[.91,.2,.03]];
const BAY=[[.53,.87,.1],[.17,.57,.08],[.87,.5,.07],[.42,.15,.06]];
const RIDGE=[[.5,.22],[.6,.27],[.68,.34],[.71,.45]],HILLS=[[.29,.33],[.33,.4]];
function elev(u,v){
  const wu=u+(fbm(u*4,v*4,1)-.5)*.16+(fbm(u*13,v*13,3,5)-.5)*.085,wv=v+(fbm(u*4,v*4,2)-.5)*.16+(fbm(u*13,v*13,4,5)-.5)*.085;
  let s=0;for(const[a,b,r]of LAND){const d=Math.hypot(wu-a,wv-b)/r;s+=Math.exp(-d*d*1.1)}
  for(const[a,b,r]of BAY){const d=Math.hypot(wu-a,wv-b)/r;s-=.75*Math.exp(-d*d*1.2)}
  let e=(s-.37)*.42;e=e>0?.2*(1-Math.exp(-e*5)):e;
  if(e>0){const k=ss(0,.1,e),rn=1-Math.abs(2*fbm(u*7,v*7,9)-1);
    e+=k*(.55*Math.exp(-Math.pow(segd(wu,wv,RIDGE)/.085,2))*(.55+.6*rn)+.16*Math.exp(-Math.pow(segd(wu,wv,HILLS)/.07,2))+.09*(fbm(u*6,v*6,11)-.4))}
  return e}
const N=G*G,E=new Float32Array(N);for(let j=0;j<G;j++)for(let i=0;i<G;i++)E[j*G+i]=elev((i+.5)/G,(j+.5)/G);
// lake: an irregular hollow at the foot of the hills
const LK=new Float32Array(N).fill(-1);for(let j=0;j<G;j++)for(let i=0;i<G;i++){const u=(i+.5)/G,v=(j+.5)/G,n=(fbm(u*13,v*13,21)-.5)*.075;const d=Math.min(Math.hypot((u-.44)/1.35,v-.45)-.036,Math.hypot(u-.475,(v-.475)/1.1)-.026)+n;LK[j*G+i]=-d;if(d<0)E[j*G+i]=.06+d*.2}
// drainage: priority flood from the sea, then flow accumulation
const par=new Int32Array(N).fill(-1),F=new Float32Array(N),seen=new Uint8Array(N),ord=[],hp=[];
const push=(k,i)=>{hp.push([k,i]);let c=hp.length-1;while(c){const p=c-1>>1;if(hp[p][0]<=hp[c][0])break;[hp[p],hp[c]]=[hp[c],hp[p]];c=p}};
const pop=()=>{const r=hp[0],l=hp.pop();if(hp.length){hp[0]=l;let c=0;for(;;){let a=2*c+1;if(a>=hp.length)break;if(a+1<hp.length&&hp[a+1][0]<hp[a][0])a++;if(hp[c][0]<=hp[a][0])break;[hp[a],hp[c]]=[hp[c],hp[a]];c=a}}return r};
for(let i=0;i<N;i++)if(E[i]<=0){seen[i]=1;const x=i%G,y=i/G|0;if((x&&E[i-1]>0)||(x<G-1&&E[i+1]>0)||(y&&E[i-G]>0)||(y<G-1&&E[i+G]>0))push(0,i)}
while(hp.length){const[k,i]=pop();ord.push(i);const x=i%G,y=i/G|0;for(let b=-1;b<2;b++)for(let a=-1;a<2;a++){const X=x+a,Y=y+b;if(!(a||b)||X<0||Y<0||X>=G||Y>=G)continue;const q=Y*G+X;if(seen[q])continue;seen[q]=1;par[q]=i;const h=Math.max(k+1e-5,E[q]+hash(X,Y,40)*.012);F[q]=h;push(h,q)}}
const LO=(.45*G|0)*G+(.44*G|0),acc=new Float32Array(N);for(let k=ord.length-1;k>=0;k--){const i=ord[k];if(E[i]>0){acc[i]+=.5+2.2*ss(.15,.5,E[i])+(i===LO?3200:0);if(par[i]>=0)acc[par[i]]+=acc[i]}}
// rivers: longest stems of the accumulation, smoothed into curves
const TH=2700,riv=[],isR=i=>E[i]>0&&acc[i]>TH,mark=new Uint8Array(N);
const heads=[];for(const i of ord)if(isR(i)){let up=0;const x=i%G,y=i/G|0;for(let b=-1;b<2;b++)for(let a=-1;a<2;a++){const q=(y+b)*G+x+a;if(q>=0&&q<N&&par[q]===i&&isR(q))up++}if(!up)heads.push(i)}
const len=i=>{let n=0;while(i>=0&&E[i]>0){n++;i=par[i]}return n};heads.sort((a,b)=>len(b)-len(a));
for(const h of heads){const p=[];let i=h;while(i>=0){p.push([(i%G+.5)/G,((i/G|0)+.5)/G,acc[i]]);if(mark[i]||E[i]<=-.012)break;mark[i]=1;i=par[i]}if(p.length<22)continue;
  let q=p;for(let r=0;r<14;r++)q=q.map((c,k)=>k&&k<q.length-1?[(q[k-1][0]+2*c[0]+q[k+1][0])/4,(q[k-1][1]+2*c[1]+q[k+1][1])/4,(q[k-1][2]+2*c[2]+q[k+1][2])/4]:c);
  q=q.map((c,k)=>{const e=Math.min(1,k/10,(q.length-1-k)/10);return[c[0]+(vn(k*.13,h%97,61)-.5)*.02*e,c[1]+(vn(k*.13,h%89,62)-.5)*.02*e,c[2]]});riv.push(q)}
// distance fields at render size (px)
const RD=new Float32Array(W*W).fill(999),PD=new Float32Array(W*W).fill(999);
function stamp(D,P,w,R){for(let k=0;k+1<P.length;k++){const a=P[k],b=P[k+1],n=Math.ceil(Math.hypot(b[0]-a[0],b[1]-a[1])*W/1.5)||1;for(let m=0;m<n;m++){const t=m/n,x=mix(a[0],b[0],t)*W,y=mix(a[1],b[1],t)*W,r=w(mix(a[2]||0,b[2]||0,t),(k+t)/P.length);for(let Y=Math.max(0,y-R|0);Y<Math.min(W,y+R);Y++)for(let X=Math.max(0,x-R|0);X<Math.min(W,x+R);X++){const d=Math.hypot(X-x,Y-y)-r,q=Y*W+X;if(d<D[q])D[q]=d}}}}
for(const r of riv)stamp(RD,r,a=>2+Math.min(7,Math.sqrt(a)/26),70);
const smp=(A,u,v)=>{const x=cl(u*G-.5,0,G-1.001),y=cl(v*G-.5,0,G-1.001),i=x|0,j=y|0,f=x-i,g=y-j,k=j*G+i;return mix(mix(A[k],A[k+1],f),mix(A[k+G],A[k+G+1],f),g)};
// paths: cheapest walk over the relief, so they wind round hills and forests
const Q=200,cst=new Float32Array(Q*Q);for(let j=0;j<Q;j++)for(let i=0;i<Q;i++){const u=(i+.5)/Q,v=(j+.5)/Q,e=smp(E,u,v),r=RD[(v*W|0)*W+(u*W|0)];let c=1+e*9+2.6*fbm(u*9,v*9,70);if(e<.02||smp(LK,u,v)>-.012)c=400;else if(r<5)c+=22;else if(r<18)c+=3;cst[j*Q+i]=c}
function walk(a,b){const D=new Float32Array(Q*Q).fill(1e9),pr=new Int32Array(Q*Q).fill(-1),s=(a[1]*Q|0)*Q+(a[0]*Q|0),t=(b[1]*Q|0)*Q+(b[0]*Q|0);D[s]=0;hp.length=0;push(0,s);while(hp.length){const[k,i]=pop();if(i===t)break;if(k>D[i])continue;const x=i%Q,y=i/Q|0;for(let B=-1;B<2;B++)for(let A=-1;A<2;A++){const X=x+A,Y=y+B;if(!(A||B)||X<0||Y<0||X>=Q||Y>=Q)continue;const q=Y*Q+X,n=k+cst[q]*Math.hypot(A,B);if(n<D[q]){D[q]=n;pr[q]=i;push(n,q)}}}
  let p=[],i=t;while(i>=0){p.push([(i%Q+.5)/Q,((i/Q|0)+.5)/Q]);i=pr[i]}for(let r=0;r<10;r++)p=p.map((c,k)=>k&&k<p.length-1?[(p[k-1][0]+2*c[0]+p[k+1][0])/4,(p[k-1][1]+2*c[1]+p[k+1][1])/4]:c);
  for(let k=1;k<p.length;k++)for(const c of[p[k]]){const q=(c[1]*Q|0)*Q+(c[0]*Q|0);cst[q]=Math.min(cst[q],.8)}return p}
const A0=[.5,.6],road=[walk([.225,.5],A0),walk(A0,[.76,.68])],tr=[walk([.455,.59],[.425,.502]),walk([.592,.62],[.63,.4]),walk([.262,.545],[.29,.3]),walk(A0,[.36,.74])];
for(const p of road)stamp(PD,p,()=>4.2,30);for(const p of tr)stamp(PD,p,()=>1.9,30);

// ---------------------------------------------------------------- grounds, details and height, one value per texel
const S = 1024, CH = 256, BLOCKS = 4, AREA = 4096;
// A little more sea all around than on the picture: the mist of the border hides the last 200 units or so.
const ZOOM = 1.12, uv = f => .5 + (f - .5) * ZOOM, unit = f => (.5 + (f - .5) / ZOOM) * AREA;
const GROUNDS = ['transparent', 'herbe', 'terre_craquelee', 'terre_battue', 'roche', 'sable_ride', 'sable_fin', 'boue_retournee',
	'boue_argileuse', 'neige_poudreuse', 'neige_soufflee', 'neige_tassee'];
const DETAILS = ['petites_herbes', 'fleurs', 'herbes_seches', 'herbes_dunes', 'mousse', 'racines', 'algues', 'cailloux',
	'gravillons', 'galets', 'blocs', 'coquillages', 'bois_flotte', 'feuilles', 'traces_animaux', 'fractures', 'fissures',
	'flaques', 'glace'];
const field = () => new Float32Array(S * S);
const GW = GROUNDS.map(field), DW = DETAILS.map(field);
const HT = field(), MO = field(), FO = field(), RO = field(), SN = field(), WE = field(), EL = field(), LKF = field();
const MARSH = [.6, .745];
for (let y = 0; y < S; y++) for (let x = 0; x < S; x++) {
	const q = y * S + x, u = uv((x + .5) / S), v = uv((y + .5) / S), at = cl(v * W | 0, 0, W - 1) * W + cl(u * W | 0, 0, W - 1);
	const n1 = fbm(u * 5, v * 5, 100), n2 = fbm(u * 19, v * 19, 110), n3 = fbm(u * 70, v * 70, 120, 4);
	const e = smp(E, u, v) + (n3 - .5) * .012, lk = smp(LK, u, v) + (n3 - .5) * .004, rd = RD[at] + (n3 - .5) * 3;
	EL[q] = e; LKF[q] = lk;
	const w = {};
	for (const g of GROUNDS) w[g] = 0;
	w.herbe = 1;
	const to = (k, t) => { t = cl(t); for (const g of GROUNDS) w[g] *= 1 - t; w[k] += t; };
	const near = Math.max(Math.exp(-Math.max(0, rd) / 34), Math.exp(Math.min(0, lk) * W / 34));
	const east = ss(.45, .95, u * .75 + v * .45);
	const m = cl(.52 + (n1 - .5) * 1.5 + near * .45 - east * .1 - ss(.25, .6, e) * .15 + .1);
	const dry = ss(.2, -.02, m + (n2 - .5) * .6 + (n3 - .5) * .25);
	to('terre_craquelee', dry * .75);
	to('terre_battue', ss(.66, .84, n2 * .7 + n3 * .45 + (.5 - m) * .3) * .5);
	const mz = Math.exp(-Math.pow(Math.hypot((u - MARSH[0]) / 1.1, v - MARSH[1]) / .085, 2));
	const wv = mz * .85 + (n2 - .5) * 1.1 + near * .12, wet = ss(.4, .68, wv) * ss(.05, .2, mz);
	to('boue_argileuse', wet * .55);
	to('boue_retournee', ss(.55, .85, wv + (n3 - .5) * .6) * .6 * ss(.05, .2, mz));
	const pool = ss(.35, .7, wet) * ss(.5, .57, fbm(u * 30, v * 30, 170, 3)) * ss(2, 9, rd) * ss(.03, .05, e);
	const fo = ss(.47, .66, m * .62 + fbm(u * 8, v * 8, 140) * .75 - .17) * ss(.03, .075, e) * ss(.52, .34, e) * (1 - wet) * (1 - dry);
	const ro = ss(.34, .5, e + (n2 - .5) * .5 + (n3 - .5) * .2);
	to('roche', ro * .95);
	to('herbe', ro * ss(.5, .72, n1 * .5 + n3 * .6) * .6);
	const sn = ss(.6, .78, e + (n2 - .5) * .42 + (n3 - .5) * .3);
	to('neige_poudreuse', sn * .96);
	to('neige_soufflee', sn * ss(.52, .62, fbm(u * 10, v * 10, 320)) * .9);
	to('neige_tassee', sn * ss(.55, .64, fbm(u * 12, v * 12, 330)) * .9);
	const bw = .018 + .035 * ss(.35, .7, fbm(u * 6, v * 6, 150));
	const cliff = ss(.5, .66, fbm(u * 7, v * 7, 160) + (n2 - .5) * .35 + (n3 - .5) * .2);
	const be = ss(bw + .014, bw - .006, e + (n2 - .5) * .02);
	to('sable_fin', be);
	to('sable_ride', be * ss(.45, .62, n2) * .85);
	to('roche', be * cliff * .9);
	const road2 = PD[at] + (n3 - .5) * 8;
	if (e > 0) to('terre_battue', ss(9, 0, road2) * .5);
	MO[q] = m; FO[q] = fo; RO[q] = ro; SN[q] = sn; WE[q] = wet;

	// Height: 128 is the sea, 160 the firm ground (HeightMath).
	let h;
	if (e < 0) { const d = -e; h = 127 - cl(d / (d + .09) * 1.3) * 103; }
	else h = 128 + 32 * cl(e / mix(bw * .62, .006, cliff));
	if (lk > 0) h = Math.min(h, 124 - cl(lk / .034) * 82);
	else if (lk > -.005) h = Math.min(h, 124 + cl(-lk / .005) * 36);
	if (e > 0 && pool > 0) h = Math.min(h, mix(160, 122, ss(.3, .4, pool)) - 18 * ss(.4, 1, pool)); // steep: no sand around
	HT[q] = Math.round(cl(h, 0, 255));

	// Details: densities 0..1.
	const land = e > 0 && lk < -.002 ? 1 : 0;
	const p = (k, s, a, b) => ss(a, b, fbm(u * s, v * s, 400 + k));
	const green = w.herbe * (1 - wet), beach = be * (1 - cliff) * land, rock = ro * (1 - sn), along = Math.exp(-Math.max(0, rd) / 5);
	const d = {
		petites_herbes: green * (.35 + .65 * m) * .85, fleurs: green * (1 - fo) * p(1, 9, .52, .64) * .9,
		herbes_seches: green * ss(.5, .25, m) * .9 + w.terre_battue * .3, herbes_dunes: beach * ss(.45, .9, e / bw) * p(3, 14, .42, .56),
		mousse: (fo * .7 + rock * .5) * p(4, 12, .52, .64), racines: (fo * near + wet * .4) * p(5, 14, .5, .62),
		algues: beach * ss(.4, .12, e / bw) * p(6, 16, .5, .6) * .55, cailloux: (w.terre_battue * .6 + w.terre_craquelee * .3),
		gravillons: rock * p(8, 11, .48, .6) * .8, galets: (be * cliff * .8 + along * .5) * land, blocs: rock * p(10, 10, .54, .64) * .7,
		coquillages: beach * p(11, 15, .52, .62) * .7, bois_flotte: beach * p(12, 13, .56, .64) * .6, feuilles: fo * .65,
		traces_animaux: sn * p(14, 10, .5, .6) * .7, fractures: w.terre_craquelee * p(15, 12, .45, .58), fissures: rock * p(16, 9, .5, .6) * .7,
		flaques: wet * p(17, 18, .48, .58) * .8, glace: sn * p(18, 10, .56, .64) * .8 };
	DETAILS.forEach((k, i) => DW[i][q] = cl(d[k]) * land);

	const out = ss(134, 130, h); // nothing painted under the beaches' lower edge: the bare sand shows
	to('transparent', out);
	GROUNDS.forEach((g, i) => GW[i][q] = w[g]);
}

// Puddles too small to be a water body are filled in.
{
	const seen2 = new Uint8Array(S * S);
	for (let i = 0; i < S * S; i++) if (HT[i] < 128 && !seen2[i]) {
		const list = [i]; seen2[i] = 1;
		for (let k = 0; k < list.length; k++) for (const n of [list[k] - 1, list[k] + 1, list[k] - S, list[k] + S]) if (n >= 0 && n < S * S && !seen2[n] && HT[n] < 128) { seen2[n] = 1; list.push(n); }
		if (list.length < 150) for (const k of list) for (let b = -3; b < 4; b++) for (let a = -3; a < 4; a++) { const n = k + b * S + a; if (HT[n] < 160 && LKF[n] < -.01) { HT[n] = 160; GW[7][n] += GW[0][n]; GW[0][n] = 0; } }
	}
}

// ---------------------------------------------------------------- 8 slots per chunk, without a seam
// A type that does not fit in a chunk also fades out in the neighbours, towards that chunk.
const FADE = 40;
function palettes(fields, fixed, capOf, rest) {
	const dropped = [];
	const presence = (k, cx, cy) => { let s = 0; for (let y = Math.max(0, cy * CH - 1); y < Math.min(S, (cy + 1) * CH + 1); y++) for (let x = Math.max(0, cx * CH - 1); x < Math.min(S, (cx + 1) * CH + 1); x++) s += fields[k][y * S + x]; return s; };
	for (let cy = 0; cy < BLOCKS; cy++) for (let cx = 0; cx < BLOCKS; cx++) {
		const list = fields.map((_, k) => k).filter(k => k >= fixed).map(k => [presence(k, cx, cy), k]).filter(a => a[0] > 0).sort((a, b) => b[0] - a[0]);
		for (const [s, k] of list.slice(capOf(cx, cy))) dropped.push([k, cx, cy, Math.round(s)]);
		for (const [s, k] of list.slice(0, capOf(cx, cy))) if (s < 12) dropped.push([k, cx, cy, Math.round(s)]);
	}
	for (const [k, cx, cy] of dropped) for (let y = Math.max(0, cy * CH - FADE); y < Math.min(S, (cy + 1) * CH + FADE); y++) for (let x = Math.max(0, cx * CH - FADE); x < Math.min(S, (cx + 1) * CH + FADE); x++) {
		const dx = Math.max(cx * CH - x, 0, x - (cx + 1) * CH + 1), dy = Math.max(cy * CH - y, 0, y - (cy + 1) * CH + 1);
		const q = y * S + x, was = fields[k][q], now = was * ss(2, FADE, Math.hypot(dx, dy));
		fields[k][q] = now;
		if (rest >= 0) fields[rest][q] += was - now;
	}
	const pal = [];
	for (let cy = 0; cy < BLOCKS; cy++) for (let cx = 0; cx < BLOCKS; cx++)
		pal.push(fields.map((_, k) => k).filter(k => k < fixed || presence(k, cx, cy) > 0));
	return [pal, dropped];
}
const r1 = a => Math.round(a * 10) / 10;
// Details that follow a stroke, painted by the session: walkers from the road to the western beach, carts to the south.
const strokes = [['pas', 44, .6, [[.222, .498], [.19, .475], [.165, .44], [.15, .4], [.145, .36]]],
	['ornieres,sabots', 64, .7, [[.762, .682], [.79, .705], [.805, .745], [.8, .79], [.78, .83]]]]
	.map(s => ({ details: s[0].split(','), diameter: s[1], density: s[2], points: s[3].map(p => p.map(a => r1(unit(a)))) }));
// The blocks they cross keep room for them.
const STROKED = strokes.flatMap(s => s.points.flatMap((p, i) => [0, .5, 1].map(k => { const q = s.points[Math.min(i + 1, s.points.length - 1)]; return [Math.floor(mix(p[0], q[0], k) / 1024), Math.floor(mix(p[1], q[1], k) / 1024)]; })));
const [gp, gd] = palettes(GW, 1, () => 7, 1);
const [dp, dd] = palettes(DW, 0, (x, y) => STROKED.some(c => c[0] === x && c[1] === y) ? 5 : 8, -1);
console.log('grounds dropped', gd.map(d => GROUNDS[d[0]] + '@' + d.slice(1)).join(' '));
console.log('details dropped', dd.map(d => DETAILS[d[0]] + '@' + d.slice(1)).join(' '));
const g0 = Buffer.alloc(S * S * 4), g1 = Buffer.alloc(S * S * 4), d0 = Buffer.alloc(S * S * 4), d1 = Buffer.alloc(S * S * 4);
for (let y = 0; y < S; y++) for (let x = 0; x < S; x++) {
	const q = y * S + x, c = (y / CH | 0) * BLOCKS + (x / CH | 0);
	let sum = 0, best = 0, left = 255;
	const vals = gp[c].map(k => GW[k][q]);
	for (const a of vals) sum += a;
	const b = vals.map(a => Math.floor(a / sum * 255));
	b.forEach((a, i) => { left -= a; if (a > b[best]) best = i; });
	b[best] += left;
	b.forEach((a, i) => (i < 4 ? g0 : g1)[q * 4 + i % 4] = a);
	dp[c].forEach((k, i) => (i < 4 ? d0 : d1)[q * 4 + i % 4] = Math.round(cl(DW[k][q]) * 127) << 1);
}

// ---------------------------------------------------------------- rivers and paths: points with smooth handles
function trace(type, P, width, gap) {
	const n = Math.max(1, Math.round(P.length / gap)), K = [];
	for (let i = 0; i <= n; i++) K.push(Math.round(i * (P.length - 1) / n));
	const pos = K.map(k => [unit(P[k][0]), unit(P[k][1])]);
	return { type, points: K.map((k, i) => {
		const a = pos[Math.max(0, i - 1)], b = pos[Math.min(n, i + 1)], f = i && i < n ? 6 : 3;
		return [r1(pos[i][0]), r1(pos[i][1]), r1((b[0] - a[0]) / f), r1((b[1] - a[1]) / f), r1(width(P[k]))];
	}) };
}
const traces = riv.map(r => trace('riviere', r, p => Math.max(20, 2 * 2.56 * (2 + Math.min(7, Math.sqrt(p[2]) / 26))), 9))
	.concat(road.map(p => trace('route', p, () => 32, 8)), tr.map(p => trace('sentier', p, () => 13, 8)));

// ---------------------------------------------------------------- decor, as [type, x, y, shape, size, angle]
const items = [], st = 9.5;
const put = (t, x, y, size, j) => items.push([t, r1(unit(x / W)), r1(unit(y / W)), Math.floor(hash(x | 0, y | 0, 210 + j) * 3), Math.round(size * 100) / 100, Math.round(hash(x | 0, y | 0, 220 + j) * 628) / 100]);
const pick = (h, list) => { let s = 0; for (const a of list) s += a[1]; h *= s; for (const a of list) { if ((h -= a[1]) <= 0) return a[0]; } return list[0][0]; };
for (let j = 1; j * st < W - st; j++) for (let i = 1; i * st < W - st; i++) {
	const X = i * st + (hash(i, j, 200) - .5) * st * 1.5, Y = j * st + (hash(i, j, 201) - .5) * st * 1.5;
	const at = (Y | 0) * W + (X | 0), q = (unit(Y / W) / 4 | 0) * S + (unit(X / W) / 4 | 0), r = hash(i, j, 202), s = hash(i, j, 203), k = hash(i, j, 204), e = EL[q];
	if (HT[q] < 146 || LKF[q] > -.006 || RD[at] < 7 || PD[at] < 9 || Math.hypot(X - A0[0] * W, Y - A0[1] * W) < 34) {
		if (WE[q] > .3 && HT[q] < 146 && HT[q] > 121 && r < .5 && RD[at] > 5) put('roseaux', X, Y, .7 + s * .5, 0);
		continue;
	}
	const near = Math.max(Math.exp(-RD[at] / 18), Math.exp(Math.min(0, LKF[q]) * W / 18)), f = PD[at] < 14 ? 0 : FO[q];
	if (WE[q] > .35) { if (r < .2) put(pick(k, [['roseaux', 6], ['hautes_herbes', 2], ['buisson', 1]]), X, Y, .7 + s * .5, 0); else if (r > .975) put(k < .55 ? 'saule' : 'arbre_mort', X, Y, .7 + s * .3, 0); continue; }
	if (r < f * .56) {
		const pine = s < ss(.13, .27, e + (hash(i >> 2, j >> 2, 9) - .5) * .1);
		if (pine) put(SN[q] > .12 || e > .42 ? 'epicea_neige' : k < .75 ? 'sapin' : 'pin', X, Y, .6 + k * .35, 0);
		else put(k < .72 ? 'chene' : 'bouleau', X, Y, .62 + hash(i, j, 205) * .4, 0);
	} else if (r < f * .56 + near * .07) put('saule', X, Y, .6 + s * .3, 0);
	else if (f > .25 && r > .9) put(pick(k, [['fougeres', 6], ['champignons', 4], ['buisson_baies', 2], ['souche', 2], ['tronc', 2], ['ronces', 2]]), X, Y, .75 + s * .4, 0);
	else if (near > .35 && r > .9) put(pick(k, [['roseaux', 3], ['hautes_herbes', 4], ['buisson', 1]]), X, Y, .7 + s * .4, 0);
	else if (RO[q] > .25) { if (r > .95) put(pick(k, [['rocher', 6], ['eboulis', 2], ['rocher_moussu', SN[q] < .1 ? 1.5 : 0]]), X, Y, .6 + s * .9, 0); else if (r > .93 && SN[q] < .85) put(SN[q] > .05 ? 'epicea_neige' : 'pin', X, Y, .5 + s * .35, 0); }
	else if (r > .991) put(k < .7 ? 'chene' : 'bouleau', X, Y, .7 + s * .4, 0);
	else if (r > .962 && EL[q] > .05) put(pick(k, [['buisson', 5], ['buisson_baies', 2], ['hautes_herbes', 5], ['ronces', 2], ['rocher', 1]]), X, Y, .7 + s * .4, 0);
}
// Standing stones where the western trail ends.
for (let k = 0; k < 5; k++) { const a = k / 5 * 6.283 + .4; put('menhir', (tr[2][0][0] - .012) * W + Math.cos(a) * 15, (tr[2][0][1] - .006) * W + Math.sin(a) * 12, .9 + hash(k, 3, 230) * .4, 1); }
items.sort((a, b) => a[2] - b[2]);

// ---------------------------------------------------------------- files
const T = [...Array(256)].map((_, n) => { for (let k = 0; k < 8; k++) n = n & 1 ? 0xedb88320 ^ n >>> 1 : n >>> 1; return n >>> 0; });
const crc = b => { let c = ~0; for (const x of b) c = T[(c ^ x) & 255] ^ c >>> 8; return ~c >>> 0; };
const chunk = (t, d) => { const l = Buffer.alloc(4); l.writeUInt32BE(d.length); const b = Buffer.concat([Buffer.from(t), d]), e = Buffer.alloc(4); e.writeUInt32BE(crc(b)); return Buffer.concat([l, b, e]); };
function png(name, data, channels) {
	const row = S * channels, raw = Buffer.alloc((row + 1) * S);
	for (let y = 0; y < S; y++) data.copy(raw, y * (row + 1) + 1, y * row, (y + 1) * row);
	const ih = Buffer.alloc(13); ih.writeUInt32BE(S, 0); ih.writeUInt32BE(S, 4); ih[8] = 8; ih[9] = channels === 4 ? 6 : 0;
	fs.writeFileSync('data/example_map/' + name, Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ih), chunk('IDAT', zlib.deflateSync(raw, { level: 9 })), chunk('IEND', Buffer.alloc(0))]));
}
png('height.png', Buffer.from(HT), 1);
png('ground0.png', g0, 4); png('ground1.png', g1, 4); png('details0.png', d0, 4); png('details1.png', d1, 4);
const types = [...new Set(items.map(i => i[0]))].sort();
const map = { arrival: A0.map(a => r1(unit(a))), marsh: [...MARSH.map(a => r1(unit(a))), 620], strokes,
	grounds: gp.map(p => p.map(k => GROUNDS[k])), details: dp.map(p => p.map(k => DETAILS[k])), traces,
	decor_types: types, decor: items.map(i => [types.indexOf(i[0]), ...i.slice(1)]) };
fs.writeFileSync('data/example_map/map.json', JSON.stringify(map).replace(/\},\{"type"/g, '},\n{"type"').replace(/"(strokes|decor|decor_types|traces|details|grounds)"/g, '\n"$1"') + '\n');
const count = {}; for (const i of items) count[i[0]] = (count[i[0]] || 0) + 1;
console.log('traces', traces.map(t => t.type + ':' + t.points.length).join(' '), 'decor', items.length, JSON.stringify(count));
