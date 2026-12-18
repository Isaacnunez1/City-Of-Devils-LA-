// Murals for the long blank walls (tools/build_murals.luau): hand-painted LA street murals, faded,
// peeling and tagged over at the bottom. Made up, no real people, brands or words.
// Run: node murals.js -> serve/mural-*.png (1024 x 512, a wall 20 x 10 studs), then upload_image via server.js.
const P=require('./png.js');
let seed=11;const rnd=()=>(seed=(seed*16807)%2147483647)/2147483647;
const W=1024,H=512,clamp=v=>Math.max(0,Math.min(255,v|0)),mix=(a,b,t)=>a.map((v,i)=>v+(b[i]-v)*t);
function noise(cell){const gw=Math.ceil(W/cell)+2,gh=Math.ceil(H/cell)+2,g=[];for(let i=0;i<gw*gh;i++)g.push(rnd());
 return(x,y)=>{x=Math.abs(x);y=Math.abs(y);const X=x/cell,Y=y/cell,x0=X|0,y0=Y|0,a=X-x0,b=Y-y0,s=t=>t*t*(3-2*t),v=(i,j)=>g[(j%gh)*gw+(i%gw)];
 return(v(x0,y0)*(1-s(a))+v(x0+1,y0)*s(a))*(1-s(b))+(v(x0,y0+1)*(1-s(a))+v(x0+1,y0+1)*s(a))*s(b)}}
function canvas(){const c=new Float32Array(W*H*3);return{c,
 set(x,y,col,a=1){if(x<0||y<0||x>=W||y>=H)return;x|=0;y|=0;const i=(y*W+x)*3;for(let k=0;k<3;k++)c[i+k]+=(col[k]-c[i+k])*a},
 get(x,y){const i=((y|0)*W+(x|0))*3;return[c[i],c[i+1],c[i+2]]}}}
// shapes, with a slightly wobbly hand-painted edge
const wob=noise(18);
function fill(cv,inside,col,x0=0,y0=0,x1=W,y1=H){for(let y=Math.max(0,y0|0);y<Math.min(H,y1);y++)for(let x=Math.max(0,x0|0);x<Math.min(W,x1);x++){const j=(wob(x,y)-0.5)*5;if(inside(x+j,y-j))cv.set(x,y,typeof col=='function'?col(x,y):col)}}
function poly(cv,pts,col){let a=1e9,b=-1e9,c=1e9,d=-1e9;for(const[x,y]of pts){a=Math.min(a,x);b=Math.max(b,x);c=Math.min(c,y);d=Math.max(d,y)}
 fill(cv,(x,y)=>{let s=false;for(let i=0,j=pts.length-1;i<pts.length;j=i++){const[xi,yi]=pts[i],[xj,yj]=pts[j];if((yi>y)!=(yj>y)&&x<(xj-xi)*(y-yi)/(yj-yi)+xi)s=!s}return s},col,a-4,c-4,b+5,d+5)}
function circle(cv,cx,cy,r,col){fill(cv,(x,y)=>(x-cx)**2+(y-cy)**2<r*r,col,cx-r-4,cy-r-4,cx+r+5,cy+r+5)}
function ellipse(cv,cx,cy,rx,ry,ang,col){const c=Math.cos(ang),s=Math.sin(ang),R=Math.max(rx,ry);fill(cv,(x,y)=>{const dx=x-cx,dy=y-cy,u=dx*c+dy*s,v=-dx*s+dy*c;return(u/rx)**2+(v/ry)**2<1},col,cx-R-4,cy-R-4,cx+R+5,cy+R+5)}
function line(cv,x0,y0,x1,y1,w,col){const n=Math.hypot(x1-x0,y1-y0)|0;for(let i=0;i<=n;i++){const t=i/n;circle(cv,x0+(x1-x0)*t,y0+(y1-y0)*t,w,col)}}
function sky(cv,stops){for(let y=0;y<H;y++){const t=y/H;let k=0;while(k<stops.length-2&&t>stops[k+1][0])k++;const[a,ca]=stops[k],[b,cb]=stops[k+1];const col=mix(ca,cb,Math.min(1,Math.max(0,(t-a)/(b-a))));for(let x=0;x<W;x++)cv.set(x,y,col)}}
function palm(cv,x,base,h,lean,col){const top=[x+lean,base-h];for(let i=0;i<=40;i++){const t=i/40;circle(cv,x+lean*t*t,base-h*t,9-t*4,col)}
 for(let k=0;k<9;k++){const a=-Math.PI*0.95+k*Math.PI*0.95/8+(rnd()-0.5)*0.2,L=70+rnd()*40;const pts=[];
  for(let i=0;i<=12;i++){const t=i/12,ax=top[0]+Math.cos(a)*L*t,ay=top[1]+Math.sin(a)*L*t+t*t*L*0.45;pts.push([ax,ay])}
  for(let i=0;i<pts.length-1;i++)line(cv,pts[i][0],pts[i][1],pts[i+1][0],pts[i+1][1],Math.max(1.5,6*(1-i/12)),col)}}
// 1. Sunset on the coast
function sunset(){const cv=canvas();sky(cv,[[0,[58,30,84]],[0.3,[176,52,98]],[0.5,[236,118,64]],[0.62,[250,196,96]],[1,[250,196,96]]]);
 for(let i=0;i<8;i++){const y0=150+i*24;fill(cv,(x,y)=>(x-512)**2+(y-300)**2<150*150&&y<y0&&y>y0-18+i*1.2,[252,214-i*10,92+i*4],350,150,680,310)}
 poly(cv,[[0,300],[120,230],[220,262],[330,206],[450,270],[560,236],[700,280],[820,214],[960,260],[1024,240],[1024,320],[0,320]],[96,40,88]);
 poly(cv,[[0,320],[160,270],[300,300],[420,280],[600,310],[760,284],[900,300],[1024,286],[1024,330],[0,330]],[62,30,70]);
 for(let y=328;y<H;y++)for(let x=0;x<W;x++)cv.set(x,y,mix([30,82,104],[18,44,64],(y-328)/(H-328)));
 for(let i=0;i<14;i++){const y=338+i*12,w=150-i*9;fill(cv,(x,yy)=>Math.abs(x-512)<w&&Math.abs(yy-y)<2.5,[250,190,100],350,y-5,680,y+5)}
 palm(cv,140,H,360,30,[24,14,30]);palm(cv,230,H,290,-20,[24,14,30]);palm(cv,880,H,380,-36,[24,14,30]);return cv}
// 2. Sun stone pattern: a sunburst in the middle, step frets along the band
function sunstone(){const cv=canvas();sky(cv,[[0,[170,74,46]],[1,[150,60,40]]]);const C=[[46,150,146],[224,170,64],[28,26,30],[232,220,190]];
 for(const y0 of[18,H-78])for(let x0=0;x0<W;x0+=80){const c=C[(x0/80)%2?0:1];poly(cv,[[x0,y0+60],[x0,y0],[x0+60,y0],[x0+60,y0+40],[x0+20,y0+40],[x0+20,y0+20],[x0+40,y0+20],[x0+40,y0+28],[x0+30,y0+28],[x0+30,y0+32],[x0+50,y0+32],[x0+50,y0+10],[x0+10,y0+10],[x0+10,y0+60]],c)}
 const cx=512,cy=256;for(let k=0;k<16;k++){const a=k*Math.PI/8;poly(cv,[[cx+Math.cos(a-0.12)*120,cy+Math.sin(a-0.12)*120],[cx+Math.cos(a)*170,cy+Math.sin(a)*170],[cx+Math.cos(a+0.12)*120,cy+Math.sin(a+0.12)*120]],k%2?C[0]:C[1])}
 circle(cv,cx,cy,124,C[2]);circle(cv,cx,cy,112,C[1]);circle(cv,cx,cy,86,C[0]);circle(cv,cx,cy,60,C[3]);circle(cv,cx,cy,36,[190,64,44]);
 for(let k=0;k<8;k++){const a=k*Math.PI/4+0.4;circle(cv,cx+Math.cos(a)*99,cy+Math.sin(a)*99,7,C[2])}
 for(const s of[-1,1])for(let i=0;i<3;i++){const x=cx+s*(250+i*90);poly(cv,[[x,150],[x+s*40,256],[x,362],[x-s*40,256]],C[i%2?0:1]);poly(cv,[[x,190],[x+s*20,256],[x,322],[x-s*20,256]],C[2])}
 return cv}
// 3. Roses on dark blue, the leaves curling round
function roses(){const cv=canvas();sky(cv,[[0,[24,36,70]],[1,[16,24,48]]]);
 for(let i=0;i<40;i++){const x=rnd()*W,y=rnd()*H;ellipse(cv,x,y,40+rnd()*30,14+rnd()*8,rnd()*Math.PI,[40+rnd()*30,104+rnd()*40,64+rnd()*20])}
 for(const[x,y,r]of[[230,250,110],[520,210,140],[800,280,115],[380,400,70],[680,90,60],[110,90,60],[940,110,55]]){
  circle(cv,x,y,r,[120,20,34]);for(let k=0;k<5;k++){const rr=r*(1-k*0.18);for(let j=0;j<6;j++){const a=j*Math.PI/3+k*0.5;ellipse(cv,x+Math.cos(a)*rr*0.35,y+Math.sin(a)*rr*0.35,rr*0.55,rr*0.32,a+Math.PI/2,[168+k*14,30+k*8,44+k*6])}}
  for(let t=0;t<12;t+=0.15){const rr=r*0.32*(1-t/12);circle(cv,x+Math.cos(t)*rr,y+Math.sin(t)*rr,2.5,[90,10,24])}}
 return cv}
// 4. The desert: mesas, agave and a big sky
function desert(){const cv=canvas();sky(cv,[[0,[64,126,170]],[0.45,[236,190,130]],[0.6,[228,150,96]],[1,[180,110,70]]]);
 circle(cv,800,140,56,[252,236,180]);
 poly(cv,[[0,300],[60,300],[80,190],[260,180],[280,300],[420,300],[440,240],[560,236],[580,300],[1024,300],[1024,340],[0,340]],[160,70,52]);
 poly(cv,[[600,300],[640,210],[760,206],[790,300]],[134,58,46]);
 for(let y=320;y<H;y++)for(let x=0;x<W;x++)cv.set(x,y,mix([200,140,90],[150,96,62],(y-320)/(H-320)));
 for(const[x,y,s]of[[150,470,1.4],[430,440,1],[700,480,1.6],[930,430,0.9],[300,500,0.7]])for(let k=0;k<13;k++){const a=-Math.PI+0.12+k*(Math.PI-0.24)/12,L=(80+(k%3)*20)*s;
  poly(cv,[[x-10*s,y],[x+Math.cos(a)*L,y+Math.sin(a)*L*(0.9+Math.abs(Math.cos(a))*-0.3)],[x+10*s,y]],k%2?[62,118,104]:[48,98,92])}
 return cv}
// 5. The city at night from the hills: the towers downtown, the stars
function skyline(){const cv=canvas();sky(cv,[[0,[14,16,40]],[0.6,[60,40,90]],[0.75,[150,70,90]],[1,[40,30,50]]]);
 for(let i=0;i<120;i++)circle(cv,rnd()*W,rnd()*H*0.5,1+rnd()*1.6,[240,236,210]);circle(cv,170,90,34,[236,230,200]);circle(cv,184,82,30,[20,20,46]);
 let x=0;while(x<W){const w=40+rnd()*60,h=90+rnd()*200;poly(cv,[[x,380],[x,380-h],[x+w,380-h],[x+w,380]],[22,20,36]);
  for(let yy=380-h+12;yy<370;yy+=16)for(let xx=x+8;xx<x+w-8;xx+=12)if(rnd()<0.35)fill(cv,(a,b)=>true,[240,190,90],xx,yy,xx+5,yy+7);x+=w+4}
 for(let y=380;y<H;y++)for(let xx=0;xx<W;xx++)cv.set(xx,y,[16,14,24]);
 for(let i=0;i<60;i++){const xx=rnd()*W,yy=400+rnd()*100;circle(cv,xx,yy,2,[250,170,80])}
 palm(cv,880,H,330,-20,[8,8,16]);palm(cv,960,H,270,20,[8,8,16]);return cv}
// Time on the wall: faded, painterly, peeling to the stucco, cracked, dirty and tagged at the bottom
function weather(cv,name){const n1=noise(60),n2=noise(11),n3=noise(4),n4=noise(170),stucco=[188,176,156];
 const tags=[];for(let i=0;i<4;i++)tags.push({x:rnd()*W,y:H-40-rnd()*70,c:[[20,20,22],[200,200,206],[30,40,120],[150,30,30]][i%4],len:120+rnd()*120});
 for(let y=0;y<H;y++)for(let x=0;x<W;x++){let c=cv.get(x,y);
  c=c.map(v=>v*(0.9+n3(x*1.7,y*0.6)*0.2)); // brush strokes
  c=mix(c,stucco,0.16+n1(x,y)*0.14); // sun-faded
  const peel=(n1(x+400,y)*0.5+n2(x,y)*0.5)*(0.55+n4(x,y)*0.6);if(peel>0.7)c=mix(stucco,[150,138,120],n3(x,y)*0.5);else if(peel>0.68)c=c.map(v=>v*0.7);
  const low=Math.max(0,(y-H*0.82)/(H*0.18));c=c.map(v=>v*(1-low*0.4*(0.6+n2(x,y))));
  cv.c.set(c,(y*W+x)*3)}
 for(let i=0;i<7;i++){let x=rnd()*W,y=rnd()*H,a=rnd()*Math.PI*2;for(let k=0;k<160;k++){a+=(rnd()-0.5)*0.6;x+=Math.cos(a)*1.4;y+=Math.sin(a)*1.4;cv.set(x,y,[60,54,48],0.8)}}
 for(const t of tags){let x=t.x,y=t.y,a=0;for(let k=0;k<t.len;k++){a+=(rnd()-0.5)*1.1+Math.sin(k*0.3)*0.4;x+=Math.cos(a)*2+0.6;y+=Math.sin(a)*2.4;for(let d=0;d<5;d++)for(let e=0;e<2;e++)cv.set(x+d,y+e,t.c,0.85)}
  for(let d=0;d<5;d++){const dx=t.x+rnd()*120,dy=t.y;for(let k=0;k<10+rnd()*30;k++)cv.set(dx,dy+k,t.c,0.7)}}
 const m=P.make(W,H);for(let y=0;y<H;y++)for(let x=0;x<W;x++){const c=cv.get(x,y);P.put(m,x,y,[clamp(c[0]),clamp(c[1]),clamp(c[2]),255])}
 P.write('serve/mural-'+name+'.png',m)}
require('fs').mkdirSync('serve',{recursive:true});
for(const[n,f]of Object.entries({sunset,sunstone,roses,desert,skyline}))weather(f(),n);
