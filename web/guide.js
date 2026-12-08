// Product tour. Its clocks and previews are independent from the interactive story.
(() => {
  const root=$('#about'), nav=$('.guideNav'), chapters=$$('.guideSection');
  const tabs=$$('.guideTabs button');
  let pending=false;
  function locate(){
    pending=false;
    const edge=nav.offsetHeight + Math.min(innerHeight*.35,290);
    let current=chapters.findLast(section=>section.getBoundingClientRect().top<=edge)||chapters[0];
    for(const button of tabs){
      if(button.dataset.guide===current.id)button.setAttribute('aria-current','location');
      else button.removeAttribute('aria-current')
    }
  }
  function schedule(){
    if(!pending){pending=true;requestAnimationFrame(locate)}
  }
  addEventListener('scroll',schedule,{passive:true});
  addEventListener('resize',schedule);
  locate();
  const visible=new Set();
  const observer=new IntersectionObserver(entries=>{
    for(const e of entries){
      if(e.isIntersecting)visible.add(e.target.id);else visible.delete(e.target.id)
    }
  });
  for(const id of ['showcase','sampleBottle','chosenPet'])observer.observe($('#'+id));

  let rising=true, sampleHeight=.55, sampleTime=0, playTime=0, bubbles=false;
  const motion={last:sampleHeight,jump:-100,overflow:-100,mark:-1,flash:-100,drops:[],landed:true};
  const sample=$('#sampleBottle'), status=$('#sampleText');
  const outfit={glass:'T006',fish:'F08',jump:false};
  const tank=$('#chosenPet'), group=$$('#showcase canvas');
  for(const button of $$('[data-sample]')){
    button.insertAdjacentHTML('afterbegin',appIcon(button.dataset.sample));
  }
  function switchSample(up,reset=false){
    rising=up;
    if(reset){
      sampleHeight=.1;sampleTime=0;
      Object.assign(motion,{last:.1,jump:-100,overflow:-100,mark:-1,flash:-100,drops:[],landed:true});
    }
    for(const b of $$('[data-sample]'))b.setAttribute('aria-pressed',(b.dataset.sample==='match')===up)
  }
  function sampleFrame(dt){
    sampleTime+=dt;
    // The three marks are at 1/4, 5/8 and 1 of the time to the third mark.
    if(rising){
      const delta=sampleHeight<1||sampleHeight>=3?1.55:2.325;
      sampleHeight=Math.min(4,sampleHeight+dt/delta);
    }else sampleHeight=Math.max(0,sampleHeight-dt/1.4);
    petFrame(sample,firstLook,sampleHeight,sampleTime,false,motion);
    let msg=!rising?(sampleHeight===0?'已到低潮 · 小鱼在休息':'切回工作 · 水位回落'):
      sampleHeight===4?'满瓶了 · 瓶口溅起水花':sampleHeight>=3?(reduce.matches?'第三道刻度 · 提醒专注':'第三道刻度 · 小鱼跃起'):
      sampleHeight>=2?'第二道刻度 · 继续涨潮':sampleHeight>=1?'第一道刻度 · 水位上升':'水位正在上升';
    if(status.textContent!==msg)status.textContent=msg;
  }
  paintGuide=(now,dt)=>{
    if(visible.has('showcase'))group.forEach((el,i)=>petFrame(el,{glass:['T001','T010','T006'][i],fish:fishes[i]},[1.95,2.15,1.45][i],now+i*2.2,i===2));
    if(visible.has('sampleBottle'))sampleFrame(dt);
    if(visible.has('chosenPet')){
      playTime+=dt;petFrame(tank,outfit,2.1,playTime,bubbles)
    }
  };

  // Mirror TideTiming.swift, including rounding fractional seconds up.
  const rise=$('#risePreview'),ebb=$('#ebbPreview');
  function updateTimes(){
    const toThird=+rise.value*60;
    $('#riseValue').value=rise.value+' 分钟';
    $('#ebbValue').value=ebb.value+' 分钟';
    for(const el of [rise,ebb])el.setAttribute('aria-valuetext',el.value+' 分钟');
    [.25,.625,1,1.25].forEach((part,index)=>{
      const s=Math.ceil(toThird*part);
      const field=$('#time'+(index+1));
      field.textContent=s%60?(s>=60?Math.floor(s/60)+'分':'')+(s%60)+'秒':s/60+' 分钟';
      field.setAttribute('aria-label',Math.floor(s/60)+' 分 '+s%60+' 秒')
    });
    $('#drainTime').textContent=(+ebb.value*4)+' 分钟'
  }
  for(const input of [rise,ebb])input.addEventListener('input',updateTimes);
  $('#resetTimes').onclick=()=>{rise.value=8;ebb.value=2;updateTimes()};
  updateTimes();

  function selectPet(){
    for(const b of $$('[data-skin]'))b.setAttribute('aria-pressed',b.dataset.skin===outfit[b.dataset.kind]);
    tank.setAttribute('aria-label',choices[outfit.glass]+'里的'+choices[outfit.fish]);
  }
  for(const [kind,keys,box] of [['fish',fishes,'.petPicker'],['glass',bottles,'.glassPicker']]){
    for(const key of keys){
      const btn=document.createElement('button');
      btn.dataset.skin=key;btn.dataset.kind=kind;
      if(kind==='fish'){
        const thumb=new Image();thumb.src=art[key].src;thumb.alt='';btn.append(thumb)
      }
      btn.append(choices[key]);$(box).append(btn)
    }
  }
  selectPet();
  const modal=$('#screenDialog');
  modal.addEventListener('click',e=>{if(e.target===modal||e.target.closest('#closeScreen'))modal.close()});
  root.addEventListener('click',e=>{
    const btn=e.target.closest('button');if(!btn)return;
    const {guide,sample,settingsLink,skin,kind,zoom}=btn.dataset;
    if(guide){
      const section=$('#'+guide);
      section.scrollIntoView({behavior:reduce.matches?'instant':'smooth',block:'start'});
      return
    }
    if(sample){switchSample(sample==='match');return}
    if(btn.id==='replayTide'){switchSample(true,true);return}
    if(skin){outfit[kind]=skin;selectPet();return}
    if(btn.id==='bubbleToggle'){
      bubbles=!bubbles;playTime=0;btn.setAttribute('aria-pressed',bubbles);
      btn.querySelector('span').textContent=bubbles?'回到工作':'让小鱼追泡泡';
      return
    }
    if(settingsLink){
      freeMode();openPanel(settingsLink);return
    }
    if(btn.id==='usePet'){
      prefs.look.glass=outfit.glass;prefs.look.fish=outfit.fish;save();
      freeMode();resetPos();refreshUI();toast('已换上'+choices[outfit.glass]+'和'+choices[outfit.fish]);
      return
    }
    if(zoom){
      const src=$('#'+zoom),img=modal.querySelector('img');
      img.src=src.src;img.alt=src.alt;modal.showModal()
    }
  })
})();
