const P=require('./png.js'),R=Math.PI/180,D='C:/Users/Isaac Nunez/City-Of-Devils-LA-/docs/art/';
const T=P.read(D+'diablo-thorn.png'),M=P.read(D+'production-machines-v1.png'),C=P.read(D+'redline-containers.png');
const view=(m,ox,oy,s)=>(x,y)=>P.at(m,ox+x/s-.5,oy+y/s-.5);
const lerp=(pts,y)=>{for(let i=1;i<pts.length;i++)if(y<=pts[i][0]){const a=pts[i-1],b=pts[i];return a[1]+(b[1]-a[1])*(y-a[0])/(b[0]-a[0]||1)}return pts[pts.length-1][1]};
const h=(x,y)=>{let n=Math.sin(x*127.1+y*311.7)*43758.5453;return n-Math.floor(n)};
const noise=(x,y)=>{const X=Math.floor(x),Y=Math.floor(y),a=x-X,b=y-Y,s=t=>t*t*(3-2*t);return(h(X,Y)*(1-s(a))+h(X+1,Y)*s(a))*(1-s(b))+(h(X,Y+1)*(1-s(a))+h(X+1,Y+1)*s(a))*s(b)};
const fb=(x,y)=>noise(x,y)*.5+noise(x*2.1,y*2.1)*.3+noise(x*4.3,y*4.3)*.2;
const mix=(a,b,t)=>a.map((v,i)=>v+(b[i]-v)*Math.max(0,Math.min(1,t)));
const bgc=c=>c[0]>118&&Math.abs(c[0]-c[1])<16&&Math.abs(c[1]-c[2])<16;const inside=f=>{let c;for(const k of[1,.96,.91,.85,.78,.7,.6,.5,.4,.25,0]){c=f(k);if(!bgc(c))return c}return[70,28,28]};
{// grow set
const o=P.make(1024,1024),pot=view(T,100,740,1000/235),bed=view(T,350,740,1400/475),cr=view(M,280,795,1500/580);
const pp=[[0,356],[132,356],[134,320],[508,240],[512,236],[545,232]];
const hz=view(C,890,90,1);
for(let y=0;y<1024;y++)for(let x=0;x<1024;x++){let c;
 if(y<256){const py=(y+.5)/256*542,u=x<512?(x+.5)/512:(1024-x-.5)/512,a=(u*2-1)*82,r=lerp(pp,py);c=inside(k=>pot(404+k*r*.985*Math.sin(a*R),370+py+(34+16*py/542)*Math.cos(a*R)))}
 else if(y<516)c=bed(30+(x+.5)/1024*1336,312+(y-256)/260*336);
 else if(y<860)c=x<700?cr(52+(x+.5)/700*870,68+(y-516)/344*405):x<704?[60,44,30]:cr(1067+(x-704)/320*418,68+(y-516)/344*405);
 else if(x<128){c=P.at(T,909+(x/128)*13,735+((y-860)/164)*190);const k=.8+.5*fb(x/9,y/9);c=c.map(v=>v*k)}
 else if(x<640){const u=(x-128)/512,v=(y-860)/164;const k=.75+.5*fb(x/7,y/7);c=[70*k,66*k,62*k];const st=((x+y*.6)/26)%2<1;if((u<.16||u>.84)&&v>.2&&v<.8&&fb(x/5,y/5)>.28)c=st?[196*k+20,140*k+10,28]:[30,28,26];
  const lu=(u-.24)/.52,lv=(v-.14)/.72;if(lu>0&&lu<1&&lv>0&&lv<1){const e=Math.min(lu*3,(1-lu)*3,lv,1-lv);if(e>.03+.05*noise(x/4,y/4)){c=[206-30*fb(x/12,y/12),200-30*fb(x/12,y/12),190-30*fb(x/12,y/12)];
   const q=P.at(C,60+(.03+lu*.94)*706,8+(lv*1.1-.05)*196),d=Math.max(Math.abs(q[0]-190),Math.abs(q[1]-190),Math.abs(q[2]-190));if(d>50)c=q}}
  if((u<.03||u>.97)&&Math.hypot((u<.5?u-.018:u-.982)*512,(v-.1)*164)<5)c=[120,116,110]}
 else c=bed(140+((x-640)/384)*1120,330+((y-860)/164)*80);
 P.put(o,x,y,[c[0],c[1],c[2],255])}
P.write('serve/grow.png',o)}
{// the plant: leaf on the left, pod top right, stalk under it
const o=P.make(1024,1024),e=P.make(1024,1024),pod=view(T,1030,385,1000/280);
const pr=[[25,5],[100,34],[180,62],[215,110],[250,172],[300,232],[350,275],[450,314],[560,322],[650,308],[750,245],[830,168],[880,118],[930,90],[985,90]];
for(let y=0;y<1024;y++)for(let x=0;x<1024;x++){let c,g=0;
 if(x<512){const u=Math.abs(x-255.5)/255.5,t=1-y/1023; // t = 0 at the foot, 1 at the tip
  const s=fb(x/26,y/90),f=fb(x/6,y/34);
  c=mix([38,20,24],[92,22,30],.15+.9*(s-.35)+.35*t);c=c.map(v=>v*(.72+.6*f));
  c=mix(c,[150,32,36],Math.max(0,u-.72)*2.4);                       // red rims
  c=mix(c,[190,36,30],Math.exp(-u*u*26)*(.5-.35*t)); // warm around the middle
  const bend=(noise(y/60,3)-.5)*.05,w=.058*(1-t*.8)+.008,m=Math.abs((x-255.5)/255.5-bend);
  g=Math.max(0,1-m/w)**.7*(1-t*.55)*(.75+.4*noise(y/18,9));
  const side=x<255?-1:1,q=(y+u*150+side*31)/96,k=Math.abs(q-Math.round(q))*96; // little veins running up and out
  g=Math.max(g,Math.max(0,1-k/4.5)*Math.max(0,1-u*1.35)*.75*(1-t*.8));
  g*=t<.02?0:1;c=mix(c,[255,120,36],g)}
 else if(y<700){const py=25+(y+.5)/700*960,u=(x-512)<256?(x-512)/256:(1024-x)/256,a=(u*2-1)*66,r=lerp(pr,py);c=inside(k=>pod(380+k*r*.97*Math.sin(a*R),py+(1-k)*30));
  if(py>300&&py<860)g=Math.max(0,Math.min(1,(c[0]-195)/50))*Math.max(0,Math.min(1,(c[0]-c[2]-120)/60))*Math.max(0,Math.min(1,(c[1]-45)/40))}
 else{const f=fb(x/40,y/9),s=fb(x/9,y/60);c=mix([60,24,28],[128,30,36],s).map(v=>v*(.7+.6*f))}
 P.put(o,x,y,[c[0],c[1],c[2],255]);const q=Math.round(Math.min(1,g)*255);P.put(e,x,y,[q,q,q,255])}
P.write('serve/thorn.png',o);P.write('serve/thorn_e.png',e)}
{// a REDLINE sticker for machines
const W=768,H=288,o=P.make(W,H);for(let y=0;y<H;y++)for(let x=0;x<W;x++){const u=x/W,v=y/H,e=Math.min(x,W-x,y,H-y),ragged=5+12*noise(x/14,y/14);let c=[214,208,198].map(k=>k*(.8+.25*fb(x/30,y/30)));
 const q=P.at(C,56+u*716,v*204+2),d=Math.max(Math.abs(q[0]-190),Math.abs(q[1]-190),Math.abs(q[2]-190));if(d>45&&y>12&&y<H-8)c=q;if(noise(x/3,y/3)*fb(x/40,y/22)>.56)c=[120,104,92];
 P.put(o,x,y,[c[0],c[1],c[2],e<ragged?0:255])}P.write('serve/sticker.png',o)}
{// what the jugs say
const J=[[934,668,990,740],[1001,668,1057,740],[1070,668,1131,740]];J.forEach((b,i)=>P.write('serve/jug'+(i+1)+'.png',P.crop(M,b[0],b[1],b[2],b[3],256,256)))}
