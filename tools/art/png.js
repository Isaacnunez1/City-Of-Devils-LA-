const fs=require('fs'),z=require('zlib');
exports.read=f=>{const b=fs.readFileSync(f);let p=8,w,h,ct,id=[];while(p<b.length){const l=b.readUInt32BE(p),t=b.toString('latin1',p+4,p+8),d=b.subarray(p+8,p+8+l);if(t=='IHDR'){w=d.readUInt32BE(0);h=d.readUInt32BE(4);ct=d[9];if(d[8]!=8||d[12])throw 'fmt '+d[8]+' '+d[12]}if(t=='IDAT')id.push(d);p+=12+l}
const n={2:3,6:4,0:1}[ct],r=z.inflateSync(Buffer.concat(id)),s=w*n,o=Buffer.alloc(w*h*4);let prev=Buffer.alloc(s);
for(let y=0;y<h;y++){const ft=r[y*(s+1)],c=Buffer.from(r.subarray(y*(s+1)+1,(y+1)*(s+1)));for(let i=0;i<s;i++){const a=i>=n?c[i-n]:0,u=prev[i],q=i>=n?prev[i-n]:0;let v=0;if(ft==1)v=a;else if(ft==2)v=u;else if(ft==3)v=(a+u)>>1;else if(ft==4){const e=a+u-q,A=Math.abs(e-a),B=Math.abs(e-u),C=Math.abs(e-q);v=A<=B&&A<=C?a:B<=C?u:q}c[i]=c[i]+v}
for(let x=0;x<w;x++){const i=(y*w+x)*4;if(n==1){o[i]=o[i+1]=o[i+2]=c[x]}else{o[i]=c[x*n];o[i+1]=c[x*n+1];o[i+2]=c[x*n+2]}o[i+3]=n==4?c[x*n+3]:255}prev=c}return{w,h,d:o}};
const T=[];for(let i=0;i<256;i++){let c=i;for(let k=0;k<8;k++)c=c&1?0xedb88320^(c>>>1):c>>>1;T[i]=c>>>0}
const crc=b=>{let c=0xffffffff;for(const x of b)c=T[(c^x)&255]^(c>>>8);return(c^0xffffffff)>>>0};
exports.make=(w,h)=>({w,h,d:Buffer.alloc(w*h*4)});
exports.write=(f,m)=>{const r=Buffer.alloc(m.h*(m.w*4+1));for(let y=0;y<m.h;y++)m.d.copy(r,y*(m.w*4+1)+1,y*m.w*4,(y+1)*m.w*4);const ch=(t,d)=>{const b=Buffer.alloc(12+d.length);b.writeUInt32BE(d.length,0);b.write(t,4,'latin1');d.copy(b,8);b.writeUInt32BE(crc(b.subarray(4,8+d.length)),8+d.length);return b};const H=Buffer.alloc(13);H.writeUInt32BE(m.w,0);H.writeUInt32BE(m.h,4);H[8]=8;H[9]=6;fs.writeFileSync(f,Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),ch('IHDR',H),ch('IDAT',z.deflateSync(r)),ch('IEND',Buffer.alloc(0))]))};
// bilinear sample -> [r,g,b,a]
exports.at=(m,x,y)=>{x=Math.min(m.w-1.001,Math.max(0,x));y=Math.min(m.h-1.001,Math.max(0,y));const X=x|0,Y=y|0,a=x-X,b=y-Y,i=(Y*m.w+X)*4,j=i+m.w*4,o=[];for(let k=0;k<4;k++)o[k]=(m.d[i+k]*(1-a)+m.d[i+4+k]*a)*(1-b)+(m.d[j+k]*(1-a)+m.d[j+4+k]*a)*b;return o};
exports.put=(m,x,y,c)=>{const i=(y*m.w+x)*4;for(let k=0;k<4;k++)m.d[i+k]=c[k]===undefined?255:c[k]};
exports.crop=(m,x1,y1,x2,y2,W,H)=>{const o=exports.make(W,H);for(let y=0;y<H;y++)for(let x=0;x<W;x++)exports.put(o,x,y,exports.at(m,x1+(x+.5)/W*(x2-x1)-.5,y1+(y+.5)/H*(y2-y1)-.5));return o};
