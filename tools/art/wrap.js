const P=require('./png.js'),S=Math.sin,R=Math.PI/180;
const sheet=P.read('C:/Users/Isaac Nunez/City-Of-Devils-LA-/docs/art/redline-containers.png');
const lerp=(pts,y)=>{for(let i=1;i<pts.length;i++)if(y<=pts[i][0]){const a=pts[i-1],b=pts[i];return a[1]+(b[1]-a[1])*(y-a[0])/(b[0]-a[0]||1)}return pts[pts.length-1][1]};
// coordinates below are in zoomed crops: x = ox + px/s
function view(ox,oy,s){return(px,py)=>P.at(sheet,ox+px/s-.5,oy+py/s-.5)}
const glow=c=>Math.max(0,Math.min(1,(c[0]-150)/70))*Math.max(0,Math.min(1,(c[0]-c[2]-110)/60));
{// street can
const v=view(50,460,1200/475),W=1024,H=1024,o=P.make(W,H),e=P.make(W,H);
const prof=[[40,86],[52,92],[130,94],[136,98],[168,98],[174,92],[186,96],[205,148],[245,150],[1100,150],[1146,153],[1170,148]];
const y0=42,y1=1168;
for(let y=0;y<H;y++)for(let x=0;x<W;x++){const py=y0+(y+.5)/H*(y1-y0),r=lerp(prof,py);let f=-85+(x+.5)/W*360,c,g=0;
 const front=a=>v(193+r*.985*S(a*R),py+4*Math.cos(a*R)-4),side=a=>v(548+r*.84*S(a*R),py);
 if(py<240){c=front(((f+85)%170+170)%170-85); if(f>85)c=side((f-85)%150-75)}
 else if(py>1106){c=front(Math.abs(((f+85)%320)-160)-80)}
 else if(f<71){c=front(f);const px=193+r*S(f*R);if(px>281&&px<330&&py>318&&py<938)g=glow(c)}
 else if(f<139)c=side(f-95); else if(f<250)c=front(f-220); else c=side(-12+(f-250));
 P.put(o,x,y,[c[0],c[1],c[2],255]);const q=Math.round(g*255);P.put(e,x,y,[q,q,q,255])}
P.write('serve/can.png',o);P.write('serve/can_e.png',e)}
{// drum
const v=view(890,310,1300/620),W=1024,H=1024,o=P.make(W,H),e=P.make(W,H),B=840;
const prof=[[62,348],[96,348],[104,338],[440,338],[455,348],[475,348],[490,338],[775,338],[790,348],[808,348],[825,338],[1205,338],[1218,348],[1262,348]];
for(let y=0;y<H;y++)for(let x=0;x<W;x++){let c,g=0;
 if(y<B){const py=64+(y+.5)/B*1196,r=lerp(prof,py),f=(x+.5)/W*360;
  if(f<180){const a=(f-90)*.9,px=387+r*.985*S(a*R);const yy=py+16*Math.cos(a*R);c=v(px,yy);if(yy<300&&px>425&&px<605)g=glow(c)}
  else{const a=(f-270)*.88;c=v(1000+r*.638*S(a*R),py+8*Math.cos(a*R))}
 }else if(x<184){const u=(x+.5)/184,w=(y-B)/184;c=v(800+u*130,500+w*130);c=c.map(k=>k*.75)} // plain painted steel for the lid
 else if(x<368){const u=(x-184)/184,w=(y-B)/184;c=v(455+u*80,26+w*16)} // the cap
 else if(x<552){const u=(x-368)/184,w=(y-B)/184;c=v(440+u*110,52+w*16);c=[255,110+60*Math.sin(u*9+w*7)**2,20,255];g=.9}
 else c=[40,30,28];
 P.put(o,x,y,[c[0],c[1],c[2],255]);const q=Math.round(g*255);P.put(e,x,y,[q,q,q,255])}
P.write('serve/drum.png',o);P.write('serve/drum_e.png',e)}
{// jerry can: front on the left, side on the right
const v=view(395,410,1200/520),o=P.make(1024,1024);
for(let y=0;y<1024;y++)for(let x=0;x<1024;x++){const py=26+(y+.5)/1024*1158;const px=x<720?20+(x+.5)/720*718:770+(x-720)/304*246;
 let c=v(px,py); // where the sheet is grey background, carry red across so no grey edge shows
 if(x<720&&py>300&&(px<26||px>730))c=v(Math.max(28,Math.min(728,px)),py);
 P.put(o,x,y,[c[0],c[1],c[2],255])}
P.write('serve/jerry.png',o)}
{// the logo on its own, background taken out; dark letters and a white-letter version for dark things
const x1=68,y1=12,x2=760,y2=200,W=1024,H=278;for(const light of[0,1]){const o=P.make(W,H);
for(let y=0;y<H;y++)for(let x=0;x<W;x++){const c=P.at(sheet,x1+x/W*(x2-x1),y1+y/H*(y2-y1));const bg=190,m=Math.max(Math.abs(c[0]-bg),Math.abs(c[1]-bg),Math.abs(c[2]-bg));const a=Math.max(0,Math.min(1,(m-22)/60));
 let red=c[0]-Math.max(c[1],c[2]);let q=red>75?[205,28,30]:light?[226,222,214]:[34,14,18];P.put(o,x,y,[...q,Math.round(a*255)])}
P.write('serve/logo'+(light?'_w':'')+'.png',o)}}
