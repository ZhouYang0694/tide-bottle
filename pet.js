// Shape coordinates and 33-frame turns use the Mac app's original design space.
const clamp=(v,a=0,b=1)=>Math.min(b,Math.max(a,v));
const ease=v=>(v=clamp(v),v*v*(3-2*v));
const reduce=matchMedia('(prefers-reduced-motion: reduce)');
const art={}, shapePaths={};
const choices={T001:'圆肩瓶',T006:'方肩瓶',T010:'圆底瓶',F01:'云朵河豚',F02:'猫爪花金',F08:'布丁小鳐'};
const bottles=Object.keys(GLASS),fishes=['F01','F02','F08'];
const canDraw=i=>i?.complete&&i.naturalWidth>0;
const embedded=JSON.parse(document.getElementById('pet-previews').textContent);
function fullImage(key){return 'assets/'+key+'.webp'}
function imageReady(img){
  if(img.decode)return img.decode().catch(error=>{if(!canDraw(img))throw error});
  return new Promise((resolve,reject)=>{if(canDraw(img))resolve();else{img.onload=resolve;img.onerror=reject}})
}
// Keep the current drawable frame until its higher-resolution replacement is decoded.
// The three fish and all glass layers are part of the HTML, even on a cold, slow connection.
const imagesReady=Promise.all(Object.entries(embedded).map(async ([key,src])=>{
  const img=art[key]=new Image();img.src=src;
  try{await imageReady(img)}catch{img.src=fullImage(key);await imageReady(img)}
}));
const requested=new Set();
function upgrade(key){
  if(requested.has(key)||key==='custom'||key==='custom-turn')return;
  requested.add(key);
  const img=new Image();
  img.fetchPriority=key==='luojia'?'high':key==='match'?'auto':'low';
  img.src=fullImage(key);
  imageReady(img).then(()=>{
    if(key==='luojia'||key==='match'){
      document.documentElement.style.setProperty('--scene-'+key,'url("'+img.src+'")')
    }else art[key]=img;
  }).catch(()=>{
    // A failed enhancement must never replace the embedded layers or stop the story.
    if(!navigator.onLine)window.addEventListener('online',()=>{requested.delete(key);upgrade(key)},{once:true})
  })
}
function upgradeLook(glass,fish){
  upgrade(glass+'-back');upgrade(glass+'-front');upgrade(fish);
  if(!reduce.matches)upgrade(fish+'-turn')
}

for(const [key,d] of Object.entries(GLASS)){
  const p=new Path2D();d.cavity.forEach(([x,y],i)=>i?p.lineTo(x,y):p.moveTo(x,y));p.closePath();
  shapePaths[key]=p;
}
const petMotion={last:1,jump:-100,overflow:-100,mark:-1,flash:-100,drops:[],landed:true};
function resetMotion(height){
  Object.assign(petMotion,{last:height,jump:-100,overflow:-100,mark:-1,flash:-100,drops:[],landed:true});
}
function ellipse(c,x,y,w,h,fill,stroke,lw=1.3){
  c.beginPath();c.ellipse(x,y,w,h,0,0,Math.PI*2);
  if(fill){c.fillStyle=fill;c.fill()} if(stroke){c.lineWidth=lw;c.strokeStyle=stroke;c.stroke()}
}
function bubble(c,x,y,r){
  if(r<=0)return;
  ellipse(c,x,y,r,r,'rgba(205,249,255,.35)','#e8fffc',1.4);
  ellipse(c,x-r*.34,y-r*.42,r*.22,r*.16,'#fff');
}
function star(c,x,y,r,fill){
  c.save();c.translate(x,y);c.beginPath();for(let j=0;j<8;j++){
    let a=Math.PI*j/4,rx=j%2?r*.31:r;c.lineTo(Math.cos(a)*rx,Math.sin(a)*rx)
  }c.closePath();c.fillStyle=fill;c.fill();c.restore();
}
function splash(m,now,big,sgn){
  const drops=big?[[sgn*17,sgn*69,196,10,0],[-sgn*14,-sgn*56,154,7,.045],[sgn*26,sgn*73,118,3.8,.056],[-sgn*21,-sgn*32,192,3.3,.096],[3,-sgn*9,134,2.8,.046]]:[[sgn*24,sgn*17,125,6.9,0]];
  for(let [x,vx,up,r,delay] of drops){
    const life=2*up/655,landing=clamp(x+vx*life,-43,43);
    m.drops.push({start:now+delay,x:160+x,v:(landing-x)/life,up,r,life});
  }
}
function paintSplash(c,m,t,y){
  m.drops=m.drops.filter(d=>t-d.start<=d.life+.44);
  for(const d of m.drops){
    let a=t-d.start;if(a<0)continue;
    let x=d.x+d.v*Math.min(a,d.life),h=30-d.up*a+327.5*a*a;
    c.save();
    if(a<d.life){
      let r=d.r*(.68+.32*ease(a/.11)),pinch=ease((a-.04)/.09);
      if(pinch<1){
        let base=d.r*1.72*(1-pinch);c.fillStyle='#7cd8cb';c.beginPath();c.moveTo(d.x-base,32);
        c.quadraticCurveTo(d.x,30,x-r*.55,h);c.lineTo(x+r*.55,h);c.quadraticCurveTo(d.x+base*.5,29,d.x+base,31);c.fill();
      }
      let g=c.createRadialGradient(x-r*.31,h-r*.38,0,x,h,r*1.3);
      g.addColorStop(0,'#e1fff2');g.addColorStop(.35,'#8aebdd');g.addColorStop(1,'#277f90');
      ellipse(c,x,h,r*.92,r*(1.13-.12*Math.sin(Math.PI*a/d.life)),g,'#cefffc',1);
      ellipse(c,x-.26*r,h-.45*r,r*.28,r*.19,'white');
    }else{
      const f=(a-d.life)/.44;c.globalAlpha=1-f;
      ellipse(c,x,Math.max(30,y),2+f*14,.7+f*2,null,'#edfffa',1.8);
    }c.restore()
  }
}
function drawFish(c,key,x,y,w,h,flip,turn,tilt){
  let img=art[key];if(!canDraw(img))return;
  c.save();c.translate(x,y);c.rotate(tilt);c.scale(flip?-1:1,1);
  const strip=art[key+'-turn'];
  if(turn>.001&&turn<.999&&canDraw(strip)){
    let n=Math.round(32*turn),sw=strip.naturalWidth/11,sh=strip.naturalHeight/3;
    c.rotate(.073*Math.sin(2*Math.PI*turn));c.drawImage(strip,n%11*sw,Math.floor(n/11)*sh,sw,sh,-w/2,-h/2,w,h);
  }else{if(turn>.5)c.scale(-1,1);c.drawImage(img,-w/2,-h/2,w,h)}
  c.restore()
}
function petFrame(canvas,look,height,now,play=false,m=null){
  const key=look.glass,fish=look.fish,back=art[key+'-back'],front=art[key+'-front'],img=art[fish];
  if(!canDraw(back)||!canDraw(front)||!canDraw(img))return;
  upgradeLook(key,fish);
  const ctx=canvas.getContext('2d'),c=ctx,still=reduce.matches,t=still?2:now;
  c.setTransform(canvas.width/320,0,0,canvas.height/395,0,0);
  c.clearRect(0,0,320,395);c.translate(0,78);c.lineCap='round';
  const ticks=GLASS[key].ticks,levels=[217,...ticks.map(p=>p[1]),29.6];
  const dh=clamp(height,0,4),a=Math.min(3,Math.floor(dh)),y=levels[a]+(levels[a+1]-levels[a])*(dh-a);
  const full=dh>=3.99999;
  if(m&&!play){
    for(let i=1;i<=3;i++){
      if((m.last<i&&dh>=i)||(m.last>i&&dh<=i)){
        m.flash=now;m.mark=i;
        if(i===3&&dh>=3&&dh>m.last&&look.jump&&!still){m.jump=now;m.landed=false}
      }
    }
    if(full&&!still){
      if(look.jump&&now-m.jump>=2.25){m.jump=now;m.landed=false}
      if(now-m.overflow>1.53){m.overflow=now;splash(m,now,false,Math.sin(now*2)>0?1:-1)}
      if(!m.landed&&now-m.jump>1.3){m.landed=true;splash(m,now,true,Math.sin(now)>.1?1:-1)}
    }
    m.last=dh;
  }
  c.drawImage(back,0,0,320,328);
  c.save();c.clip(shapePaths[key]);
  const wave=(x,phase)=>y+2.6*Math.sin(x*.034+phase)+1.4*Math.sin(x*.055-phase*.8);
  function fillWave(offset,phase,col){
    c.beginPath();c.moveTo(0,330);for(let x=0;x<=320;x+=3)c.lineTo(x,wave(x,phase)+offset);
    c.lineTo(320,330);c.closePath();c.fillStyle=col;c.fill();c.strokeStyle='#e4fff7';c.lineWidth=1.9;c.stroke()
  }
  const g=c.createLinearGradient(0,y,0,298);
  g.addColorStop(0,'rgba(136,234,216,.94)');g.addColorStop(1,'rgba(68,181,177,.98)');
  fillWave(-4,t*1.3+.86,'rgba(188,242,224,.85)');fillWave(0,t*1.3,g);
  for(let i=0;i<6;i++){
    const q=(t*.13+i*.45)%1;
    c.globalAlpha=Math.sin(Math.PI*q)*.7;bubble(c,108+i*20+5*Math.cos(q*8+i),273-(265-y)*q,i%3+1.7)
  }
  c.restore();
  if(y<46){c.fillStyle='#86ded1';c.fillRect(116,Math.max(y,30),88,46-Math.max(y,30));ellipse(c,160,Math.max(y,30),46,5,'#90e7d7','#e2fff9',1.5)}
  const depth=283-y,ratio=img.naturalWidth/img.naturalHeight;
  const h=Math.min(67,depth*.8,94/ratio),w=h*ratio;
  let p=t*.783,flip=Math.sin(p)>=0,turn=clamp(.5+(flip?-1:1)*Math.cos(p)/.87),
    fx=160+Math.sin(p)*(12+dh*5.5),fy=y+depth*.51+Math.cos(p*2)*Math.min(5,Math.max(1,(depth-h)/3)),tilt=.065*Math.sin(p*3);
  let leap=0;
  if(play){
    let q=still?.43:(t/6.8)%1,s=Math.floor(t/6.8)%2===0?1:-1;
    const base=y+depth*.57,lift=Math.max(0,Math.min(21,depth*.19,base-y-h/2-6)),u=ease((q-.16)/.46),recoil=Math.sin(Math.PI*ease((q-.62)/.24));
    flip=s>0;turn=ease((q-.70)/.30);fx=160+s*(-20+40*u-9*recoil+3.6*Math.sin(Math.PI*turn));
    fy=base-lift*(u-ease((q-.62)/.36))+3*recoil;tilt=s*(-.13*Math.sin(Math.PI*u)+.17*recoil);
    const bx=160+s*(20+w*.4),by=base-lift-4+(1-ease(q/.61))*Math.min(27,depth*.27);
    c.save();c.clip(shapePaths[key]);
    if(q<.62)bubble(c,bx,by,9*ease(q/.2));
    else if(q<.9){let f=(q-.62)/.28;c.globalAlpha=1-f;for(let i=0;i<5;i++){
      let angle=i*1.257,r=10+Math.sin(f*1.57)*23;star(c,bx+r*Math.cos(angle),by+r*Math.sin(angle),i%2?5:7,i%2?'white':'#fff0a6')
    }}c.restore();
  }else if(!still){
    const mix=clamp(dh-3);fy+=(81-fy)*mix;fx+=(160-fx)*mix*.84;
    if(m&&now-m.jump<1.8&&look.jump){
      const f=clamp((now-m.jump)/1.8);
      leap=4*f*(1-f);fy+=(-33-fy)*leap;fx+=(160-fx)*Math.min(1,leap*1.6);
      tilt+=.29*Math.sin(2*Math.PI*f)*(flip?-1:1)
    }
  }
  c.save();if(leap>0){c.beginPath();c.rect(0,0,320,30);c.clip();c.drawImage(front,0,0,320,328)}
  c.restore();c.save();if(!leap)c.clip(shapePaths[key]);
  drawFish(c,fish,fx,fy,w,h,flip,turn,tilt);c.restore();
  c.save();if(leap){c.beginPath();c.rect(0,30,320,300);c.clip()}
  c.drawImage(front,0,0,320,328);c.restore();
  ticks.forEach(([x,hy],i)=>{
    c.save();let lit=m&&m.mark===i+1&&!play&&now-m.flash<2.1;
    c.beginPath();c.moveTo(x-10.5,hy);c.lineTo(x,hy);
    c.strokeStyle='#effff2';c.lineWidth=5.2;c.stroke();c.strokeStyle='#376c66';c.lineWidth=3.2;c.stroke();
    if(lit){c.globalAlpha=still?1:Math.sin(Math.PI*3*(now-m.flash)/2.1)**2;c.strokeStyle='#ffb33e';c.lineWidth=7;c.shadowColor='#ffcd54';c.shadowBlur=15;c.stroke()}c.restore()
  });
  if(m&&!play&&!still)paintSplash(c,m,t,y);
  if(still&&full&&!play){ellipse(c,142,13,6,7,'#76d9cc','#dcfffa');ellipse(c,180,8,4,5,'#76d9cc','#dcfffa')}
}
