/* Brick Arena – WebGL-Spielfeld (Test, 1.48)
   Kleiner Sprite-Batcher: zeichnet Hintergrund, Steine, Zahlen, Partikel und Bälle auf der Grafikkarte.
   Alles andere (Kanone, Zielhilfe, Einblendungen) bleibt auf der normalen 2D-Fläche darüber. */
(function(){
'use strict';
const MAXQ=4096;            // Sprites pro Stapel
let cv=null,gl=null,gl2=false,prog=null,buf=null,ibuf=null,uRes=null,uTex=null;
let data=null,nq=0,curTex=null,curAdd=false,W=1,H=1,DPR=1,offX=0,offY=0,dc=0;
const texMap=new WeakMap();
let white=null,circ=null,soft=null;
const colCache=new Map();let colCtx=null;

function sh(type,src){const s=gl.createShader(type);gl.shaderSource(s,src);gl.compileShader(s);if(!gl.getShaderParameter(s,gl.COMPILE_STATUS))throw new Error(gl.getShaderInfoLog(s));return s}
function init(canvas){
  cv=canvas;const opt={alpha:true,premultipliedAlpha:true,antialias:false,depth:false,stencil:false,preserveDrawingBuffer:false,powerPreference:'high-performance'};
  gl=cv.getContext('webgl2',opt);gl2=!!gl;if(!gl)gl=cv.getContext('webgl',opt)||cv.getContext('experimental-webgl',opt);if(!gl)return false;
  const vs='attribute vec2 p;attribute vec2 t;attribute vec4 c;uniform vec2 r;varying vec2 vt;varying vec4 vc;void main(){vt=t;vc=c;gl_Position=vec4(p.x/r.x*2.-1.,1.-p.y/r.y*2.,0.,1.);}';
  const fs='precision mediump float;varying vec2 vt;varying vec4 vc;uniform sampler2D s;void main(){gl_FragColor=texture2D(s,vt)*vc;}';
  prog=gl.createProgram();gl.attachShader(prog,sh(gl.VERTEX_SHADER,vs));gl.attachShader(prog,sh(gl.FRAGMENT_SHADER,fs));gl.linkProgram(prog);
  if(!gl.getProgramParameter(prog,gl.LINK_STATUS))return false;gl.useProgram(prog);
  uRes=gl.getUniformLocation(prog,'r');uTex=gl.getUniformLocation(prog,'s');gl.uniform1i(uTex,0);
  // 4 Ecken pro Sprite: x,y,u,v + Farbe (4 Bytes) = 5 Floats
  data=new ArrayBuffer(MAXQ*4*20);buf=gl.createBuffer();gl.bindBuffer(gl.ARRAY_BUFFER,buf);gl.bufferData(gl.ARRAY_BUFFER,data.byteLength,gl.DYNAMIC_DRAW);
  const idx=new Uint16Array(MAXQ*6);for(let i=0,v=0;i<idx.length;i+=6,v+=4){idx[i]=v;idx[i+1]=v+1;idx[i+2]=v+2;idx[i+3]=v;idx[i+4]=v+2;idx[i+5]=v+3}
  ibuf=gl.createBuffer();gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER,ibuf);gl.bufferData(gl.ELEMENT_ARRAY_BUFFER,idx,gl.STATIC_DRAW);
  const P=gl.getAttribLocation(prog,'p'),T=gl.getAttribLocation(prog,'t'),Cc=gl.getAttribLocation(prog,'c');
  gl.enableVertexAttribArray(P);gl.vertexAttribPointer(P,2,gl.FLOAT,false,20,0);
  gl.enableVertexAttribArray(T);gl.vertexAttribPointer(T,2,gl.FLOAT,false,20,8);
  gl.enableVertexAttribArray(Cc);gl.vertexAttribPointer(Cc,4,gl.UNSIGNED_BYTE,true,20,16);
  gl.enable(gl.BLEND);gl.disable(gl.DEPTH_TEST);gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL,true);
  F32=new Float32Array(data);U32=new Uint32Array(data);
  // Grund-Texturen
  const mk=(n,f)=>{const c=document.createElement('canvas');c.width=c.height=n;f(c.getContext('2d'),n);return c};
  white=mk(4,(g)=>{g.fillStyle='#fff';g.fillRect(0,0,4,4)});
  circ=mk(64,(g,n)=>{g.fillStyle='#fff';g.beginPath();g.arc(n/2,n/2,n/2-1,0,6.283);g.fill()});
  soft=mk(64,(g,n)=>{const r=g.createRadialGradient(n/2,n/2,0,n/2,n/2,n/2);r.addColorStop(0,'rgba(255,255,255,1)');r.addColorStop(1,'rgba(255,255,255,0)');g.fillStyle=r;g.fillRect(0,0,n,n)});
  cv.addEventListener('webglcontextlost',e=>{e.preventDefault();api.lost=true;try{cv.style.display='none'}catch(_){}},false);
  return true}
let F32=null,U32=null;
function pow2(n){return (n&(n-1))===0}
function tex(src,ver){
  let t=texMap.get(src);
  if(t&&(ver==null||t.ver===ver))return t.t;
  const w=src.naturalWidth||src.videoWidth||src.width,h=src.naturalHeight||src.videoHeight||src.height;if(!w||!h)return null;
  if(!t){t={t:gl.createTexture(),ver:-1};texMap.set(src,t)}
  flush();/* 1.51.1: erst die wartenden Bilder zeichnen, sonst landen sie auf der neuen Textur (Flackern/fehlender Hintergrund) */gl.bindTexture(gl.TEXTURE_2D,t.t);curTex=null;
  try{gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,gl.RGBA,gl.UNSIGNED_BYTE,src)}catch(e){return null}
  const mip=(gl2||(pow2(w)&&pow2(h)))&&src._nomip!==true;
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_S,gl.CLAMP_TO_EDGE);gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_WRAP_T,gl.CLAMP_TO_EDGE);
  gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,gl.LINEAR);
  if(mip){gl.generateMipmap(gl.TEXTURE_2D);gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR_MIPMAP_LINEAR)}else gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.LINEAR);
  t.ver=ver;return t.t}
function drop(src){const t=texMap.get(src);if(t){gl.deleteTexture(t.t);texMap.delete(src)}}
// Farbe "#rgb", "#rrggbb", "rgba(...)" -> [r,g,b,a] 0..1
function col(s){if(Array.isArray(s))return s;let c=colCache.get(s);if(c)return c;
  if(!colCtx)colCtx=document.createElement('canvas').getContext('2d');colCtx.fillStyle='#000';colCtx.fillStyle=s;const v=colCtx.fillStyle;
  if(v[0]==='#'){c=[parseInt(v.slice(1,3),16)/255,parseInt(v.slice(3,5),16)/255,parseInt(v.slice(5,7),16)/255,1]}
  else{const m=v.match(/[\d.]+/g)||[0,0,0,1];c=[m[0]/255,m[1]/255,m[2]/255,m[3]==null?1:+m[3]]}
  if(colCache.size>400)colCache.clear();colCache.set(s,c);return c}
function flush(){if(!nq)return;gl.bufferSubData(gl.ARRAY_BUFFER,0,new Float32Array(data,0,nq*20));gl.drawElements(gl.TRIANGLES,nq*6,gl.UNSIGNED_SHORT,0);nq=0;dc++}
function bindState(t,add){if(t!==curTex||add!==curAdd){flush();if(t!==curTex){gl.bindTexture(gl.TEXTURE_2D,t);curTex=t}if(add!==curAdd){curAdd=add;gl.blendFunc(gl.ONE,add?gl.ONE:gl.ONE_MINUS_SRC_ALPHA)}}}
/* Sprite zeichnen.  x,y,w,h in CSS-Pixeln (plus aktuellem Versatz), rot um die Mitte, a Deckkraft, c Tönung [r,g,b], add = aufhellend.
   sx,sy,sw,sh (optional) Ausschnitt 0..1 */
function spr(src,x,y,w,h,rot,a,c,add,ver,uv){if(a<=0)return;const t=tex(src,ver);if(!t)return;bindState(t,!!add);if(nq>=MAXQ)flush();
  a=a==null?1:a;const r=c?c[0]:1,g=c?c[1]:1,b=c?c[2]:1,ca=c&&c[3]!=null?c[3]*a:a;
  // vormultipliert; bei "aufhellend" zählt nur die Farbe
  const pr=Math.max(0,Math.min(255,r*ca*255))|0,pg=Math.max(0,Math.min(255,g*ca*255))|0,pb=Math.max(0,Math.min(255,b*ca*255))|0,pa=add?0:Math.max(0,Math.min(255,ca*255))|0;
  const pc=(pa<<24|pb<<16|pg<<8|pr)>>>0;
  x+=offX;y+=offY;let x0,y0,x1,y1,x2,y2,x3,y3;
  if(rot){const cx=x+w/2,cy=y+h/2,cs=Math.cos(rot),sn=Math.sin(rot),hw=w/2,hh=h/2;
    x0=cx+(-hw*cs+hh*sn);y0=cy+(-hw*sn-hh*cs);x1=cx+(hw*cs+hh*sn);y1=cy+(hw*sn-hh*cs);x2=cx+(hw*cs-hh*sn);y2=cy+(hw*sn+hh*cs);x3=cx+(-hw*cs-hh*sn);y3=cy+(-hw*sn+hh*cs)}
  else{x0=x;y0=y;x1=x+w;y1=y;x2=x+w;y2=y+h;x3=x;y3=y+h}
  const u0=uv?uv[0]:0,v0=uv?uv[1]:0,u1=uv?uv[2]:1,v1=uv?uv[3]:1,o=nq*20;F32[o]=x0*DPR;F32[o+1]=y0*DPR;F32[o+2]=u0;F32[o+3]=v0;U32[o+4]=pc;
  F32[o+5]=x1*DPR;F32[o+6]=y1*DPR;F32[o+7]=u1;F32[o+8]=v0;U32[o+9]=pc;
  F32[o+10]=x2*DPR;F32[o+11]=y2*DPR;F32[o+12]=u1;F32[o+13]=v1;U32[o+14]=pc;
  F32[o+15]=x3*DPR;F32[o+16]=y3*DPR;F32[o+17]=u0;F32[o+18]=v1;U32[o+19]=pc;nq++}
function resize(w,h,dpr){W=w;H=h;DPR=dpr;const pw=Math.round(w*dpr),ph=Math.round(h*dpr);if(cv.width!==pw||cv.height!==ph){cv.width=pw;cv.height=ph}}
function begin(){dc=0;gl.viewport(0,0,cv.width,cv.height);gl.uniform2f(uRes,cv.width,cv.height);gl.clearColor(0,0,0,0);gl.clear(gl.COLOR_BUFFER_BIT);curTex=null;curAdd=null;offX=0;offY=0}
function end(){flush();api.dc=dc}
const api={init,resize,begin,end,spr,tex,drop,col,flush,
  off(x,y){offX=x;offY=y},
  circle(x,y,r,c,a,add){spr(circ,x-r,y-r,r*2,r*2,0,a,col(c),add)},
  glow(x,y,r,c,a){spr(soft,x-r,y-r,r*2,r*2,0,a,col(c),true)},
  rect(x,y,w,h,c,a,rot){spr(white,x,y,w,h,rot||0,a,col(c),false)},
  get ok(){return !!gl&&!api.lost},lost:false,dc:0};
window.BAGL=api;
})();
