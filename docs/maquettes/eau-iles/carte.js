// Natural default map: relief -> drainage -> moisture -> grounds and vegetation. Deterministic. node carte.js out.png
const fs=require('fs'),zlib=require('zlib');
const W=1600,G=400,SEED=+(process.argv[3]||7);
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
const TH=+(process.argv[4]||2700),riv=[],isR=i=>E[i]>0&&acc[i]>TH,mark=new Uint8Array(N);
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
for(const p of road)stamp(PD,p,()=>4.2,16);for(const p of tr)stamp(PD,p,()=>1.9,14);
// paint
const C=h=>[1,3,5].map(k=>parseInt(h.slice(k,k+2),16)),K={herbe:C('#5f7040'),grasse:C('#4f6338'),seche:C('#7d7c4a'),terre:C('#7c664a'),craq:C('#8a7252'),roche:C('#807c74'),sable:C('#c8b790'),ride:C('#beaa80'),boue:C('#624e38'),neige:C('#eceee9')};
const buf=new Float32Array(W*W*3),H=new Float32Array(W*W),LKp=new Float32Array(W*W),MO=new Float32Array(W*W),FO=new Float32Array(W*W),RO=new Float32Array(W*W),SN=new Float32Array(W*W),WE=new Float32Array(W*W);
for(let y=0;y<W;y++)for(let x=0;x<W;x++){const q=y*W+x,u=(x+.5)/W,v=(y+.5)/W;
  const n1=fbm(u*5,v*5,100),n2=fbm(u*19,v*19,110),n3=fbm(u*70,v*70,120,4),g=hash(x,y,130);
  let e=smp(E,u,v)+(n3-.5)*.012,lk=smp(LK,u,v)+(n3-.5)*.004;H[q]=e;LKp[q]=lk;const rd=RD[q]+(n3-.5)*3;
  const near=Math.max(Math.exp(-Math.max(0,rd)/34),Math.exp(Math.min(0,lk)*W/34));
  const exp=ss(.45,.95,u*.75+v*.45),m=cl(.52+(n1-.5)*1.5+near*.45-exp*.1-ss(.25,.6,e)*.15+.1);MO[q]=m;
  let c=[...K.herbe];const to=(k,t)=>{t=cl(t);for(let a=0;a<3;a++)c[a]+=(k[a]-c[a])*t};
  to(K.grasse,ss(.5,.85,m+(n2-.5)*.5)*.9);to(K.seche,ss(.46,.12,m+(n2-.5)*.45)*.85);
  const dry=ss(.2,-.02,m+(n2-.5)*.6+(n3-.5)*.25);to(K.craq,dry*.75);
  to(K.terre,ss(.66,.84,n2*.7+n3*.45+(.5-m)*.3)*.5);
  const mz=Math.exp(-Math.pow(Math.hypot((u-.6)/1.1,v-.745)/.085,2)),wv=mz*.85+(n2-.5)*1.1+near*.12,wet=ss(.4,.68,wv);WE[q]=wet;to([86,88,52],wet*.8);to(K.boue,ss(.55,.85,wv+(n3-.5)*.6)*.6);const pool=ss(.35,.8,wet)*ss(.55,.61,fbm(u*38,v*38,170,3));
  const fo=ss(.47,.66,m*.62+fbm(u*8,v*8,140)*.75-.17)*ss(.03,.075,e)*ss(.52,.34,e)*(1-wet)*(1-dry);FO[q]=fo;to([66,78,44],fo*.45);
  const ro=ss(.34,.5,e+(n2-.5)*.5+(n3-.5)*.2);RO[q]=ro;to(K.roche,ro*.92);to([104,102,82],ro*ss(.5,.72,n1*.5+n3*.6)*.6);
  const sn=ss(.6,.78,e+(n2-.5)*.42+(n3-.5)*.3);SN[q]=sn;to([222,225,220],sn*.92);
  const bw=.018+.035*ss(.35,.7,fbm(u*6,v*6,150)),cliff=ss(.5,.66,fbm(u*7,v*7,160)+(n2-.5)*.35+(n3-.5)*.2);
  const be=ss(bw+.014,bw-.006,e+(n2-.5)*.02);to(K.sable,be);to(K.ride,be*ss(.5,.7,n2)*.6);to([122,117,107],be*cliff*.85);to([150,134,102],ss(.008,0,e)*.6);
  const pd=PD[q]+(n3-.5)*5;if(e>0){to(K.terre,ss(5,-1,pd)*.55);to([146,124,92],ss(1.5,-2,pd)*.8)}
  const L=(n2-.5)*16+(n3-.5)*22+(g-.5)*9;for(let a=0;a<3;a++)c[a]+=L*(1-.4*sn);
  const wat=(dep,cs,cd,t)=>{const k=ss(0,1,dep);for(let a=0;a<3;a++)c[a]=mix(c[a],mix(cs[a],cd[a],k)+(n2-.5)*7,t)};
  if(e>0&&pool>0)wat(.35,[88,104,78],[58,74,62],pool*.9);if(e<0){const d=-e;wat(d/(d+.09)*1.3,[70,112,116],[22,42,57],ss(0,.03,d)*.93+.07);const fm=ss(.007,.001,Math.abs(d-.004))*ss(.4,.6,n2)*.5;for(let a=0;a<3;a++)c[a]+=(215-c[a])*fm}
  else{if(rd<2.5){const t=ss(2.2,-.8,rd);to([84,78,54],ss(2.5,1,rd)*.5);wat(cl(-rd/7),[84,112,104],[46,78,84],t)}
    if(lk>-.004){to([70,72,48],ss(-.004,0,lk)*.6);wat(lk/.03,[80,110,104],[36,62,70],ss(0,.004,lk))}}
  buf.set(c,q*3)}
// decor: shadows then crowns, north to south
const dab=(x,y,r,c,a,soft=1.2)=>{for(let Y=Math.max(0,y-r-1|0);Y<=Math.min(W-1,y+r+1);Y++)for(let X=Math.max(0,x-r-1|0);X<=Math.min(W-1,x+r+1);X++){const d=Math.hypot(X-x,Y-y),t=ss(r+soft*.5,r-soft*.5,d)*a;if(t>0){const q=(Y*W+X)*3;for(let k=0;k<3;k++)buf[q+k]+=(c[k]-buf[q+k])*t}}};
const items=[],st=7;for(let y=st;y<W-st;y+=st)for(let x=st;x<W-st;x+=st){const i=x/st|0,j=y/st|0,X=x+(hash(i,j,200)-.5)*st*1.5,Y=y+(hash(i,j,201)-.5)*st*1.5;if(X<4||Y<4||X>W-5||Y>W-5)continue;const q=(Y|0)*W+(X|0),r=hash(i,j,202),s=hash(i,j,203),e=H[q];
  if(e<.02||LKp[q]>-.006||RD[q]<6||PD[q]<8||Math.hypot(X-A0[0]*W,Y-A0[1]*W)<26)continue;
  const near=Math.max(Math.exp(-RD[q]/18),Math.exp(Math.min(0,LKp[q])*W/18)),f=FO[q];
  if(WE[q]>.35){if(r<.16)items.push([X,Y,'bui',s*.5]);else if(r>.97)items.push([X,Y,'sau',s]);continue}if(r<f*.62){const pine=s<ss(.13,.27,e+(hash(i>>2,j>>2,9)-.5)*.1);items.push([X,Y,pine?'pin':s>.9?'bou':'che',s])}
  else if(r<f*.62+near*.07)items.push([X,Y,'sau',s]);
  else if(r>.994&&RO[q]<.3)items.push([X,Y,'che',s]);
  else if(r>.955&&RO[q]>.25)items.push([X,Y,'roc',s]);
  else if(r>.93&&r<.955&&SN[q]<.2&&(f>.1||MO[q]>.55))items.push([X,Y,'bui',s]);
  else if(r>.985&&RO[q]>.15&&SN[q]<.7)items.push([X,Y,'pin',s])}
items.sort((a,b)=>a[1]-b[1]);
for(const[x,y,t,s]of items){const q=(y|0)*W+(x|0);
  if(t==='roc'){const r=1.6+s*2.6;dab(x+1.2,y+1.4,r,[38,38,34],.4);dab(x,y,r,[124,120,111],1);dab(x-r*.3,y-r*.35,r*.5,[156,152,142],.8);continue}
  if(t==='bui'){const r=1.8+s*1.2;dab(x+1,y+1.2,r,[30,36,22],.35);dab(x,y,r,[78,92,50],1);continue}
  const r=t==='pin'?4+s*2.2:5+s*3.6,b=t==='pin'?[48,66,46]:t==='sau'?[104,120,70]:t==='bou'?[112,122,66]:[70+s*16,88+s*12,44+s*8];
  dab(x+2.2,y+3,r,[24,30,20],.38,3);
  if(t==='pin'){dab(x,y,r,b,1);dab(x-.6,y-.8,r*.62,b.map(c=>c*1.18),.9);dab(x-.9,y-1.2,r*.28,SN[q]>.15?[225,230,226]:b.map(c=>c*1.4),.9)}
  else for(let k=0;k<6;k++){const a=k*1.05+s*6,R=k?r*.5:0,sh=1.08-.2*Math.sin(a-.6);dab(x+Math.cos(a)*R,y+Math.sin(a)*R,r*(k?.56:.8),b.map(c=>c*(k?sh:.95)),.92)}}
// bridges where the paths cross a river
const cross=(P,w,col)=>{let on=-9;for(let k=2;k<P.length-2;k++){const x=P[k][0]*W,y=P[k][1]*W;if(RD[(y|0)*W+(x|0)]<0&&k-on>5){on=k;const dx=P[k+2][0]-P[k-2][0],dy=P[k+2][1]-P[k-2][1],l=Math.hypot(dx,dy),c=dx/l,s=dy/l;for(let a=-17;a<=17;a+=.5)for(let b=-w;b<=w;b+=.5){const X=x+c*a-s*b|0,Y=y+s*a+c*b|0,q=(Y*W+X)*3,ed=Math.abs(b)>w-1.4,ln=((a+40)%4)<.8;for(let k2=0;k2<3;k2++)buf[q+k2]=col[k2]*(ed?.62:ln?.85:1)}}}};
for(const p of tr)cross(p,3.6,[138,112,76]);for(const p of road)cross(p,6,[158,152,138]);
for(let k=0;k<64;k++){const a=k/64*6.283;dab(A0[0]*W+Math.cos(a)*11,A0[1]*W+Math.sin(a)*11,.9,[236,230,212],.9)}dab(A0[0]*W,A0[1]*W,2.4,[236,230,212],1);
const raw=Buffer.alloc((W*3+1)*W);for(let y=0;y<W;y++)for(let x=0;x<W*3;x++)raw[y*(W*3+1)+1+x]=cl(buf[y*W*3+x],0,255);
const T=[...Array(256)].map((_,n)=>{for(let k=0;k<8;k++)n=n&1?0xedb88320^n>>>1:n>>>1;return n>>>0}),crc=b=>{let c=~0;for(const x of b)c=T[(c^x)&255]^c>>>8;return~c>>>0},ch=(t,d)=>{const l=Buffer.alloc(4);l.writeUInt32BE(d.length);const b=Buffer.concat([Buffer.from(t),d]),e=Buffer.alloc(4);e.writeUInt32BE(crc(b));return Buffer.concat([l,b,e])};
const ih=Buffer.alloc(13);ih.writeUInt32BE(W,0);ih.writeUInt32BE(W,4);ih[8]=8;ih[9]=2;
fs.writeFileSync(process.argv[2],Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),ch('IHDR',ih),ch('IDAT',zlib.deflateSync(raw)),ch('IEND',Buffer.alloc(0))]));
console.log('rivers',riv.map(r=>r.length),'items',items.length);
