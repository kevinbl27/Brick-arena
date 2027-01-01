/* Brick Arena – Ladebildschirm (1.26) */
/* 1.48: Test-Schalter aus dem Link merken (?gl=1 WebGL-Spielfeld, ?fps=1 Bildrate) */
try{const q=new URLSearchParams(location.search);if(q.has('gl'))localStorage.setItem('bb_gl',q.get('gl')==='1'?'1':'0');if(q.has('fps'))localStorage.setItem('bb_fps',q.get('fps')==='1'?'1':'0')}catch(e){}

(()=>{
const OFF=navigator.webdriver||/noboot/.test(location.search);
function run(BO,again){
if(OFF){BO.remove();return}const cv=BO.querySelector('canvas'),x=cv.getContext('2d');
let W,H,S;
function fit(){const d=Math.min(2,devicePixelRatio||1);W=BO.clientWidth||innerWidth;H=BO.clientHeight||innerHeight;cv.width=W*d;cv.height=H*d;x.setTransform(d,0,0,d,0,0);S=Math.min(W/390,H/760)}
addEventListener('resize',fit);fit();
const IM={};['bk_vulkan','bk_neon','bk_wasser','bk_dschungel','bk_gold','bk_winter','ball_gold','cannon','boot_bg'].forEach(n=>{const i=new Image();i.src='img/'+n+'.webp';IM[n]=i});IM.bg0=IM.boot_bg;
const SK=['bk_vulkan','bk_neon','bk_wasser','bk_dschungel','bk_gold','bk_winter'];
const COL=['#ff6a2a','#d24bff','#2fb6ff','#4be07a','#ffc531','#9fe6ff'];
// seeded rnd
function R(s){s=Math.sin(s*127.1+311.7)*43758.5453;return s-Math.floor(s)}
const COLS=6,ROWS=4,L=1e9; // loop length s
const bricks=[];for(let r=0;r<ROWS;r++)for(let c=0;c<COLS;c++){const i=r*COLS+c;bricks.push({r,c,sk:(c+r*2)%6,n:[12,7,25,3,18,9,4,31,6,15,22,8,11,5,27,13,2,19,16,10,6,24,3,14][i],d:.08+((r*COLS+(c%2?COLS-c:c))*.035)})}
// shots: which bricks get destroyed and when
const shots=[[13,1.75],[14,1.9],[7,2.05],[16,2.2],[8,2.35],[10,2.5],[19,2.62],[2,2.74]];
const hitAt={};shots.forEach(([b,t])=>hitAt[b]=t);
const TIPS=['Lade Arena …','Steine werden gestapelt …','Tipp: Combos bringen mehr Punkte!','Bereit!'];
function ease(t){t=Math.max(0,Math.min(1,t));return 1-Math.pow(1-t,3)}
function bounce(t){t=Math.max(0,Math.min(1,t));const n=7.5625,d=2.75;if(t<1/d)return n*t*t;if(t<2/d)return n*(t-=1.5/d)*t+.75;if(t<2.5/d)return n*(t-=2.25/d)*t+.9375;return n*(t-=2.625/d)*t+.984375}
let hex=null,OC=null;
function hexPat(){const c=document.createElement('canvas');c.width=60;c.height=104;const g=c.getContext('2d');g.strokeStyle='rgba(140,160,255,.07)';g.lineWidth=1.2;const r=30;
 function h(cx,cy){g.beginPath();for(let k=0;k<6;k++){const a=Math.PI/3*k+Math.PI/6;g.lineTo(cx+r*Math.cos(a)*.98,cy+r*Math.sin(a)*.98)}g.closePath();g.stroke()}
 h(30,0);h(0,52);h(60,52);h(30,104);return x.createPattern(c,'repeat')}
function draw(t){
 const tt=t%L;
 // bg: Higgsfield-Bild, langsam atmend + Wirbel per Code
 const bi=IM.bg0;
 if(bi.complete&&bi.naturalWidth){const sc=Math.max(W/bi.naturalWidth,H/bi.naturalHeight)*(1.04+.025*Math.sin(t*.5));const iw=bi.naturalWidth*sc,ih=bi.naturalHeight*sc;
  x.drawImage(bi,(W-iw)/2+Math.sin(t*.3)*4*S,(H-ih)/2+Math.cos(t*.25)*5*S,iw,ih)}else{x.fillStyle='#15164a';x.fillRect(0,0,W,H)}
 // Wirbel in der Mitte (dreht sich)
 const vx=W/2,vy=H*.5;x.save();x.globalCompositeOperation='lighter';
 for(let a=0;a<3;a++){x.beginPath();for(let k=0;k<70;k++){const q=k/70,ang=t*.9+a*2.094+q*5.2,rad=(8+q*150)*S;const px=vx+Math.cos(ang)*rad,py=vy+Math.sin(ang)*rad*.62;k?x.lineTo(px,py):x.moveTo(px,py)}
  x.strokeStyle='rgba(255,200,90,'+(.16+.06*Math.sin(t*2+a))+')';x.lineWidth=7*S;x.stroke()}
 const pg=x.createRadialGradient(vx,vy,0,vx,vy,120*S);pg.addColorStop(0,'rgba(255,225,140,'+(.35+.12*Math.sin(t*2.4))+')');pg.addColorStop(1,'rgba(255,200,90,0)');x.fillStyle=pg;x.fillRect(0,0,W,H);
 x.restore();
 // abdunkeln oben/unten, damit Steine, Logo und Balken lesbar bleiben
 const dk=x.createLinearGradient(0,0,0,H);dk.addColorStop(0,'rgba(8,10,35,.72)');dk.addColorStop(.36,'rgba(8,10,35,.45)');dk.addColorStop(.62,'rgba(8,10,35,.2)');dk.addColorStop(1,'rgba(8,10,35,.7)');x.fillStyle=dk;x.fillRect(0,0,W,H);
 // golden glow behind logo
 const lg=ease((tt-2.55)/.5);
 if(lg>0){const gg=x.createRadialGradient(W/2,H*.555,0,W/2,H*.555,190*S);gg.addColorStop(0,'rgba(255,190,70,'+(.42*lg)+')');gg.addColorStop(1,'rgba(255,190,70,0)');x.fillStyle=gg;x.fillRect(0,0,W,H)}
 // floating lights
 for(let i=0;i<34;i++){const px=R(i)*W,sp=10+R(i+50)*22,py=(H+20)-((t*sp+R(i+9)*H)%(H+40)),a=.25+.5*Math.abs(Math.sin(t*1.3+i));x.fillStyle=i%3?'rgba(160,200,255,'+a*.6+')':'rgba(255,210,120,'+a*.7+')';x.beginPath();x.arc(px+Math.sin(t+i)*6,py,(1+R(i+3)*1.8)*S,0,7);x.fill()}
 // wall of bricks
 const bw=Math.min(54*S,(W-40)/COLS-6),gap=6*S,wallW=COLS*bw+(COLS-1)*gap,x0=(W-wallW)/2,y0=H*.075;
 for(let i=0;i<bricks.length;i++){const b=bricks[i];const bx=x0+b.c*(bw+gap),by=y0+b.r*(bw+gap);
  const fall=bounce((tt-b.d)/.55);if(fall<=0)continue;const yy=by-(1-fall)*(by+bw+40);
  const ht=hitAt[i];let n=b.n;
  if(ht!==undefined&&tt>=ht){shards(bx+bw/2,by+bw/2,tt-ht,b.sk,i);continue}
  // hit flash from nearby impacts -> shake
  let sh=0;for(const [bi,st] of shots){if(tt>st&&tt<st+.18){const o=bricks[bi];const dd=Math.hypot(o.c-b.c,o.r-b.r);if(dd<1.6)sh=Math.max(sh,(1-(tt-st)/.18)*3*S)}}
  const ox=sh?Math.sin(tt*90+i)*sh:0;
  x.save();x.translate(bx+ox,yy);
  x.shadowColor=COL[b.sk];x.shadowBlur=10*S*(.6+.4*Math.sin(t*3+i));
  if(IM[SK[b.sk]].complete&&IM[SK[b.sk]].naturalWidth)x.drawImage(IM[SK[b.sk]],0,0,bw,bw);else{x.fillStyle=COL[b.sk];x.fillRect(0,0,bw,bw)}
  x.shadowBlur=0;
  // shimmer sweep
  const sw=((t*0.8+i*.13)%2.2)-.6;if(sw>0&&sw<1){x.save();x.beginPath();x.rect(0,0,bw,bw);x.clip();const sg=x.createLinearGradient(sw*bw*2-bw,0,sw*bw*2,bw);sg.addColorStop(0,'rgba(255,255,255,0)');sg.addColorStop(.5,'rgba(255,255,255,.35)');sg.addColorStop(1,'rgba(255,255,255,0)');x.fillStyle=sg;x.fillRect(0,0,bw,bw);x.restore()}
  x.font='700 '+(bw*.42)+'px Fredoka,"Trebuchet MS",system-ui,sans-serif';x.textAlign='center';x.textBaseline='middle';x.lineWidth=4*S;x.strokeStyle='rgba(0,0,0,.65)';x.strokeText(n,bw/2,bw/2+1);x.fillStyle='#fff';x.fillText(n,bw/2,bw/2+1);
  x.restore()}
 // cannon
 const cy0=H*.80,cr=ease((tt-.9)/.5);
 if(cr>0){const cs=92*S,cxp=W/2,cyp=cy0+(1-cr)*120;
  const cg=x.createRadialGradient(cxp,cyp,0,cxp,cyp,cs*.9);cg.addColorStop(0,'rgba(90,220,255,.45)');cg.addColorStop(1,'rgba(90,220,255,0)');x.fillStyle=cg;x.beginPath();x.arc(cxp,cyp,cs*.9,0,7);x.fill();
  if(IM.cannon.complete)x.drawImage(IM.cannon,cxp-cs/2,cyp-cs/2,cs,cs);
  // balls flying
  for(const [bi,st] of shots){const fl=.32;const p=(tt-(st-fl))/fl;if(p<0||p>1)continue;const o=bricks[bi];const tx=x0+o.c*(bw+gap)+bw/2,ty=y0+o.r*(bw+gap)+bw/2;
   for(let k=5;k>=0;k--){const q=Math.max(0,p-k*.05);const bx=cxp+(tx-cxp)*q,by=cyp-cs*.25+(ty-cyp+cs*.25)*q;const rr=(9-k*1.2)*S;x.globalAlpha=k?.18*(6-k)/6:1;if(!k&&IM.ball_gold.complete&&IM.ball_gold.naturalWidth)x.drawImage(IM.ball_gold,bx-rr,by-rr,rr*2,rr*2);else{x.fillStyle='#ffd35a';x.beginPath();x.arc(bx,by,rr,0,7);x.fill()}}x.globalAlpha=1}
 }
 // logo
 const lp=(tt-2.55)/.6;
 if(lp>0){const k=lp<1?(1+Math.sin(lp*Math.PI)*.25)*ease(lp):1+Math.sin(t*2.2)*.015;const ly=H*.555;x.save();x.translate(W/2,ly);x.scale(k,k);
  const fs=62*S;x.font='700 '+fs+'px Fredoka,"Trebuchet MS",system-ui,sans-serif';x.textAlign='center';x.textBaseline='middle';
  const tg=x.createLinearGradient(0,-fs*1.1,0,fs*1.1);tg.addColorStop(0,'#fff7d1');tg.addColorStop(.3,'#ffe08a');tg.addColorStop(.62,'#f3b33a');tg.addColorStop(1,'#c97d12');
  const oc=OC||(OC=document.createElement('canvas'));const ow=Math.ceil(fs*4.4),oh=Math.ceil(fs*2.6);oc.width=ow;oc.height=oh;const o=oc.getContext('2d');
  o.font=x.font;o.textAlign='center';o.textBaseline='middle';const og=o.createLinearGradient(0,oh/2-fs*1.1,0,oh/2+fs*1.1);og.addColorStop(0,'#fff7d1');og.addColorStop(.3,'#ffe08a');og.addColorStop(.62,'#f3b33a');og.addColorStop(1,'#c97d12');
  for(const [s,yy] of [['BRICK',-fs*.52],['ARENA',fs*.48]]){o.fillStyle='#7a460c';o.fillText(s,ow/2,oh/2+yy+4*S);o.fillStyle=og;o.fillText(s,ow/2,oh/2+yy)}
  const sp=((t-2.6)*.55)%1.6;if(sp>=0&&sp<1){o.globalCompositeOperation='source-atop';const sx=-ow*.4+sp*ow*1.6;const sg=o.createLinearGradient(sx,0,sx+ow*.25,oh);sg.addColorStop(0,'rgba(255,255,255,0)');sg.addColorStop(.5,'rgba(255,255,255,.8)');sg.addColorStop(1,'rgba(255,255,255,0)');o.fillStyle=sg;o.fillRect(0,0,ow,oh)}
  x.shadowColor='rgba(255,180,60,.7)';x.shadowBlur=24*S;x.drawImage(oc,-ow/2,-oh/2);x.shadowBlur=0;
  // BETA tag
  const bx=fs*1.55,by=fs*1.06;x.font='700 '+(13*S)+'px Fredoka,"Trebuchet MS",system-ui,sans-serif';const bwid=x.measureText('BETA').width+22*S;
  x.shadowColor='rgba(64,200,240,.75)';x.shadowBlur=14*S;const bg2=x.createLinearGradient(0,by-11*S,0,by+11*S);bg2.addColorStop(0,'#b5fbff');bg2.addColorStop(1,'#40c8f0');x.fillStyle=bg2;rr(bx-bwid,by-11*S,bwid,22*S,11*S);x.fill();x.shadowBlur=0;x.fillStyle='#062b3c';x.fillText('BETA',bx-bwid/2,by+1);
  x.restore();
  // burst rays on logo arrival
  if(lp<1.4){const a=1-lp/1.4;for(let i=0;i<14;i++){const an=i/14*Math.PI*2+lp;x.strokeStyle='rgba(255,220,130,'+a*.5+')';x.lineWidth=3*S;x.beginPath();x.moveTo(W/2+Math.cos(an)*60*S,ly+Math.sin(an)*60*S);x.lineTo(W/2+Math.cos(an)*(90+lp*160)*S,ly+Math.sin(an)*(90+lp*160)*S);x.stroke()}}
 }
 // loading bar
 const pr=Math.min(ready?1:.92,ease(Math.max(0,tt-.2)/(ready?2.9:4.3)));PR=pr;const bwB=Math.min(300*S,W*.74),bh=14*S,bx0=(W-bwB)/2,by0=H*.905;
 x.fillStyle='rgba(255,255,255,.08)';rr(bx0,by0,bwB,bh,bh/2);x.fill();x.strokeStyle='rgba(255,210,120,.35)';x.lineWidth=1.2;x.stroke();
 if(pr>0){const fg=x.createLinearGradient(bx0,0,bx0+bwB,0);fg.addColorStop(0,'#ff9a1f');fg.addColorStop(1,'#ffe08a');x.save();rr(bx0,by0,bwB,bh,bh/2);x.clip();x.fillStyle=fg;x.fillRect(bx0,by0,bwB*pr,bh);
  // stripes
  x.globalAlpha=.18;x.fillStyle='#fff';for(let s=-2;s<bwB/12;s++){const sx=bx0+s*12+(t*30)%12;x.beginPath();x.moveTo(sx,by0+bh);x.lineTo(sx+6,by0+bh);x.lineTo(sx+12,by0);x.lineTo(sx+6,by0);x.fill()}x.globalAlpha=1;x.restore();
  x.shadowColor='#ffd35a';x.shadowBlur=14*S;x.fillStyle='#fff3c4';x.beginPath();x.arc(bx0+bwB*pr,by0+bh/2,bh*.42,0,7);x.fill();x.shadowBlur=0}
 x.font='600 '+(14*S)+'px Fredoka,"Trebuchet MS",system-ui,sans-serif';x.textAlign='center';x.textBaseline='alphabetic';
 if(pr<1){const ti=TIPS[Math.min(2,Math.floor(tt/1.6))];x.fillStyle='rgba(220,230,255,.85)';x.fillText(ti,W/2,by0-10*S);x.fillStyle='rgba(255,224,138,.9)';x.fillText(Math.round(pr*100)+' %',W/2,by0+bh+20*S)}
 else{const a=.55+.45*Math.sin(t*5);x.font='700 '+(19*S)+'px Fredoka,"Trebuchet MS",system-ui,sans-serif';x.fillStyle='rgba(255,236,170,'+a+')';x.shadowColor='rgba(255,190,70,.8)';x.shadowBlur=12*S;x.fillText('Tippen zum Starten',W/2,by0-10*S);x.shadowBlur=0}
 if(tt<.25){x.fillStyle='rgba(10,15,44,'+(1-tt/.25)+')';x.fillRect(0,0,W,H)}
}
function rr(a,b,w,h,r){x.beginPath();x.moveTo(a+r,b);x.arcTo(a+w,b,a+w,b+h,r);x.arcTo(a+w,b+h,a,b+h,r);x.arcTo(a,b+h,a,b,r);x.arcTo(a,b,a+w,b,r);x.closePath()}
function shards(cx,cy,d,sk,id){if(d>1.1)return;const c=COL[sk];
 // ring
 if(d<.3){x.strokeStyle='rgba(255,240,200,'+(1-d/.3)+')';x.lineWidth=3*S;x.beginPath();x.arc(cx,cy,(10+d*140)*S,0,7);x.stroke();x.fillStyle='rgba(255,255,255,'+(.8-d/.3*.8)+')';x.beginPath();x.arc(cx,cy,(26-d*60)*S,0,7);x.fill()}
 for(let k=0;k<14;k++){const an=R(id*31+k)*7,sp=(80+R(id*7+k)*170)*S,px=cx+Math.cos(an)*sp*d,py=cy+Math.sin(an)*sp*d+260*S*d*d,sz=(4+R(k+id)*6)*S*(1-d/1.1);
  x.save();x.translate(px,py);x.rotate(d*8+k);x.globalAlpha=1-d/1.1;x.fillStyle=k%3?c:'#fff6d0';x.fillRect(-sz/2,-sz/2,sz,sz*.7);x.restore()}
 x.globalAlpha=1;
 // +points
 if(d<.9){x.font='700 '+(16*S)+'px Fredoka,"Trebuchet MS",system-ui,sans-serif';x.textAlign='center';x.fillStyle='rgba(255,230,140,'+(1-d/.9)+')';x.fillText('+'+(10+id%5*5),cx,cy-d*50*S)}
}
let ready=false,PR=0,done=false,raf=0;const t0=performance.now();
if(again||document.readyState==='complete')ready=true;else{addEventListener('load',()=>{ready=true});setTimeout(()=>{ready=true},9000)}
function loop(){if(done)return;draw((performance.now()-t0)/1000);raf=requestAnimationFrame(loop)}loop();
function go(){if(done||PR<1)return;done=true;cancelAnimationFrame(raf);removeEventListener('resize',fit);try{window.__bootDone&&window.__bootDone(again)}catch(e){}BO.style.transition='opacity .45s';BO.style.opacity='0';setTimeout(()=>{BO.remove()},480)}
// 1.27.2: iPhone gibt Ton nur bei „click“/„touchend“ frei – deshalb darauf starten
// 1.27.3: Ton so früh wie möglich – sofort, wenn der Browser es erlaubt; sonst beim ersten Tipp schon während des Ladens
const SB=document.createElement('button');SB.type='button';SB.setAttribute('aria-label','Ton an');SB.textContent='\ud83d\udd07';SB.style.cssText='position:absolute;top:max(14px,env(safe-area-inset-top));right:14px;width:44px;height:44px;border-radius:50%;border:1.5px solid rgba(255,220,140,.55);background:rgba(10,14,50,.6);color:#fff;font-size:20px;line-height:40px;padding:0;cursor:pointer;z-index:2;animation:bsnd 1.6s ease-in-out infinite';BO.appendChild(SB);
if(!document.getElementById('bsndk')){const st=document.createElement('style');st.id='bsndk';st.textContent='@keyframes bsnd{50%{box-shadow:0 0 0 6px rgba(255,210,90,.25)}}';document.head.appendChild(st)}
let sndOn=false;function sndChk(){try{if(window.__bootAudioOn&&window.__bootAudioOn()){sndOn=true;SB.style.display='none'}}catch(e){}}
function sndTap(){try{window.__bootSound&&window.__bootSound()}catch(e){}setTimeout(sndChk,120)}
function tryAuto(){try{window.__bootSound&&window.__bootSound(true)}catch(e){}setTimeout(sndChk,300)}
if(document.readyState==='complete')setTimeout(tryAuto,50);else addEventListener('load',()=>setTimeout(tryAuto,50));
const sChk=setInterval(()=>{if(done||sndOn){clearInterval(sChk);return}sndChk()},700);
BO.addEventListener('click',e=>{if(PR<1||e.target===SB){sndTap();return}go()});BO.addEventListener('touchend',e=>{e.preventDefault();if(PR<1||e.target===SB){sndTap();return}if(!done)go()},{passive:false});window.__bootT=()=>{ready=true;PR=1;go()};
}
const first=document.getElementById('boot');if(first)run(first,false);
/* Ladebildschirm erneut zeigen: nach langer Pause im Startmenü oder Rückkehr nach langer Abwesenheit */
function show(){if(OFF||document.getElementById('boot'))return;const d=document.createElement('div');d.id='boot';d.style.cssText='position:fixed;inset:0;z-index:99999;background:#0a0f2c;touch-action:none;cursor:pointer';d.innerHTML='<canvas style="display:block;width:100%;height:100%"></canvas>';document.body.appendChild(d);run(d,true)}
window.__bootShow=show;
function inMenu(){const st=document.getElementById('start');if(!st||!st.classList.contains('on'))return false;return document.querySelectorAll('.ov.on').length<=1}
let last=Date.now(),hidAt=0;const IDLE=180000,AWAY=300000;
['pointerdown','keydown','wheel','touchstart'].forEach(e=>addEventListener(e,()=>{last=Date.now()},{passive:true,capture:true}));
setInterval(()=>{if(!document.hidden&&Date.now()-last>IDLE&&inMenu()){last=Date.now();show()}},10000);
document.addEventListener('visibilitychange',()=>{if(document.hidden)hidAt=Date.now();else{if(hidAt&&Date.now()-hidAt>AWAY&&inMenu())show();hidAt=0;last=Date.now()}});
addEventListener('pageshow',e=>{if(e.persisted&&inMenu())show()});
})();