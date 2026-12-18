// Port Diablo pictures (tools/build_port.luau): a container's long side and its doors, in grey so the
// game can tint each box (Texture.Color3). Run: node port.js -> serve/*.png, then upload_image through server.js.
const P=require('./png.js');
let seed=7;const rnd=()=>(seed=(seed*16807)%2147483647)/2147483647;
const clamp=v=>Math.max(0,Math.min(255,v|0));
function noise2(w,h,cell){const g=[];const gw=Math.ceil(w/cell)+2,gh=Math.ceil(h/cell)+2;for(let i=0;i<gw*gh;i++)g.push(rnd());
 return(x,y)=>{const X=x/cell,Y=y/cell,x0=X|0,y0=Y|0,a=X-x0,b=Y-y0,s=t=>t*t*(3-2*t);const v=(i,j)=>g[(j%gh)*gw+(i%gw)];
 return (v(x0,y0)*(1-s(a))+v(x0+1,y0)*s(a))*(1-s(b))+(v(x0,y0+1)*(1-s(a))+v(x0+1,y0+1)*s(a))*s(b)}}
function grime(m,base,opts){ // rust streaks running down from the top, dirt from the bottom, blotches
 const n1=noise2(m.w,m.h,40),n2=noise2(m.w,m.h,9);
 const streaks=[];for(let i=0;i<opts.streaks;i++)streaks.push({x:rnd()*m.w,w:2+rnd()*7,len:0.2+rnd()*0.8,a:0.3+rnd()*0.5});
 for(let y=0;y<m.h;y++)for(let x=0;x<m.w;x++){
  let [r,g,b]=base(x,y);
  const blot=n1(x,y)*0.6+n2(x,y)*0.4;
  let dark=(1-y/m.h<0.18?(0.18-(1-y/m.h))/0.18*0.35:0)+Math.max(0,blot-0.6)*0.45;
  let rust=0;for(const s of streaks){const d=Math.abs(x-s.x)/s.w;if(d<1&&y/m.h<s.len)rust=Math.max(rust,(1-d)*(1-y/m.h/s.len)*s.a*(0.6+n2(x,y*0.3)*0.6))}
  if(n1(x*1.3,y*1.3)>0.86)rust=Math.max(rust,(n1(x*1.3,y*1.3)-0.86)*2.5);
  r=r*(1-dark);g=g*(1-dark);b=b*(1-dark);
  // rust: brown-orange, darker than the paint
  r=r*(1-rust)+150*rust;g=g*(1-rust)+92*rust;b=b*(1-rust)+60*rust;
  P.put(m,x,y,[clamp(r),clamp(g),clamp(b),255]);
 }
}
// the long side: 39.6 x 8.5 studs, drawn 1024 x 220
{const W=1024,H=220,m=P.make(W,H),rib=W/39.6*1.1; // a rib every 1.1 studs
 grime(m,(x,y)=>{let v=214;const t=(x%rib)/rib;v+=Math.sin(t*Math.PI*2)*26; // light and shade of the ribs
  if(y<10||y>H-11)v=150+(y<10?y:H-y)*3; // top and bottom rails
  if(x<12||x>W-13)v=140; // the corner posts
  return [v,v,v]},{streaks:26});
 P.write('serve/container-side.png',m);}
// the doors: 7.7 x 8.5, drawn 256 x 282
{const W=256,H=282,m=P.make(W,H),mid=W/2;
 grime(m,(x,y)=>{let v=208;const t=(y%22)/22;v+=Math.sin(t*Math.PI*2)*12; // the door panels have sideways ribs
  if(y<10||y>H-11||x<10||x>W-11)v=140;
  if(Math.abs(x-mid)<2)v=90; // the gap between the two doors
  for(const rx of [mid-58,mid-26,mid+26,mid+58])if(Math.abs(x-rx)<3.5&&y>12&&y<H-12)v=120+(Math.abs(x-rx)<1.5?40:0); // locking bars
  for(const hy of [60,140,220])for(const hx of [mid-42,mid+42])if(Math.abs(y-hy)<7&&Math.abs(x-hx)<16)v=110; // handles
  for(const hy of [40,140,240])for(const hx of [14,W-15])if(Math.abs(y-hy)<8&&Math.abs(x-hx)<6)v=100; // hinges
  return [v,v,v]},{streaks:8});
 P.write('serve/container-doors.png',m);}
console.log('ok');
