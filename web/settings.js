'use strict';
let tab='rules',prevFocus;
const access=()=>!isStory();
function openPanel(t='rules'){
  if(layer.hidden)prevFocus=document.activeElement;
  $('#toast').hidden=true;
  tab=t;layer.hidden=false;$('#hint').hidden=true;renderPanel();
  for(const el of [...desk.children])if(el!==layer&&el.id!=='toast')el.inert=true;
  $('#about').inert=true;
  layer.querySelector('button').focus({preventScroll:true})
}
function closePanel(){
  if(layer.hidden)return;
  layer.hidden=true;layer.innerHTML='';for(let el of desk.children)el.inert=false;$('#about').inert=false;
  setHint();prevFocus?.focus({preventScroll:true});prevFocus=null
}
const tabs=[['rules','ListChecks','工作模式'],['look','Fish','瓶子与鱼'],['speed','Waves','潮汐与提醒']];
function renderPanel(keep=false){
  const scroll=keep?$('.setbody')?.scrollTop:0;
  layer.innerHTML=`<section class="panel" role="dialog" aria-modal="true" aria-label="桌角潮汐瓶设置">
    <div class="panelTop"><button class="panelClose" aria-label="关闭设置" data-ui="close">${icon('X',17)}</button>潮汐瓶设置</div>
    <div class="panelWrap"><aside><div class="petname"><img src="data:image/svg+xml;base64,PHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCA2NCA2NCI+PGRlZnM+PGxpbmVhckdyYWRpZW50IGlkPSJhIiB4Mj0iMCIgeTI9IjEiPjxzdG9wIHN0b3AtY29sb3I9IiNmY2ZmZmYiLz48c3RvcCBvZmZzZXQ9IjEiIHN0b3AtY29sb3I9IiNhY2ZmZTkiLz48L2xpbmVhckdyYWRpZW50PjxsaW5lYXJHcmFkaWVudCBpZD0iYiIgeDI9Ii4yIiB5Mj0iMSI+PHN0b3Agc3RvcC1jb2xvcj0iIzU3ZTVkNyIvPjxzdG9wIG9mZnNldD0iMSIgc3RvcC1jb2xvcj0iIzE1OWNhNSIvPjwvbGluZWFyR3JhZGllbnQ+PC9kZWZzPjxwYXRoIGQ9Ik0yMSAxMXY2Qy01IDMwIDggNjAgMzIgNjBzMzctMzAgMTEtNDN2LTYiIGZpbGw9InVybCgjYSkiIHN0cm9rZT0iI2VkZmVmYiIgc3Ryb2tlLXdpZHRoPSIzIi8+PHBhdGggZD0iTTEwLjUgMzNjOS02IDIzIDQgMzEgMHE3LTMgMTItMWM1IDMyLTQ2IDM2LTQzIDEiIGZpbGw9InVybCgjYikiLz48cmVjdCB4PSIxOCIgeT0iNSIgd2lkdGg9IjI4IiBoZWlnaHQ9IjgiIHJ4PSI0IiBmaWxsPSIjYmNlZmU1IiBzdHJva2U9IndoaXRlIiBzdHJva2Utd2lkdGg9IjMiLz48cGF0aCBkPSJNNDggMzZxLTIgNiAxIDEyLTctMS05LTVjLTQgOC0xNyA2LTIwIDAtMS02IDEwLTEyIDIwLTRaIiBmaWxsPSIjZmY5OTQ2IiBzdHJva2U9IiNmOWY1ZDEiIHN0cm9rZS13aWR0aD0iMiIvPjxjaXJjbGUgY3g9IjI2IiBjeT0iNDEiIHI9IjEuNyIgZmlsbD0iIzI2MzMzZCIvPjxwYXRoIGQ9Ik0xNiAzMXEwLTQgNi04IiBmaWxsPSJub25lIiBzdHJva2U9IndoaXRlIiBzdHJva2Utd2lkdGg9IjQiIHN0cm9rZS1saW5lY2FwPSJyb3VuZCIvPjxjaXJjbGUgY3g9IjE5IiBjeT0iMzUiIHI9IjEuOCIgZmlsbD0iI2ZmZiIvPjwvc3ZnPgo=" alt="">桌角潮汐瓶</div>
      ${tabs.map(([key,i,n])=>`<button data-tab="${key}" aria-pressed="${key===tab}">${icon(i,19)}${n}</button>`).join('')}
      <div class="spacer"></div>
      ${isStory()?'<button class="backstory" data-ui="close">'+icon('BookOpen')+'回到故事</button>':'<button class="backstory" data-ui="play">'+icon(S.play?'BookOpen':'Bubbles')+(S.play?'返回工作':'进入娱乐模式')+'</button>'}
    </aside><div class="setbody">
    ${isStory()?`<div class="readnote">故事使用固定的「论文冲刺」规则。<button data-ui="switch">到自由体验调整</button></div>`:''}
    ${tab==='rules'?ruleView():tab==='look'?looksView():speedView()}</div></div>
    <div id="dialog" hidden></div>
    </section>`;
  if(scroll)$('.setbody').scrollTop=scroll;
  if(tab==='look')renderChoices()
}
function groupRules(action){
  const p=profile();
  return `<section class="rulegroup ${action}"><h4>${icon(action==='ebb'?'BookOpen':'Gamepad2',17)}${listName[action]} · ${labels[action]}<span class="flex"></span>${!isStory()?`<button aria-label="添加到${listName[action]}" data-ui="add" data-val="${action}">${icon('Plus',18)}</button>`:''}</h4>
  ${p.rules.map((r,n)=>r.action!==action?'':`<div class="ruleitem">${appIcon(r.app)}
    <button class="rulename" data-ui="openapp" data-val="${r.app}" ${isStory()?'disabled':''} title="${isStory()?'':esc('打开模拟应用 '+APPS[r.app].name)}"><b>${APPS[r.app].name}</b><small>${fields[r.field]}${r.pattern?' · '+esc(r.pattern):''}</small></button>
    ${isStory()?'':`<button class="pencil" data-ui="edit" data-val="${n}" aria-label="修改${APPS[r.app].name}规则">${icon('Pencil',15)}</button>`}</div>`).join('')||'<p>尚未添加应用</p>'}</section>`
}
const options=(arr,picked)=>arr.map(([value,name])=>`<option value="${esc(value)}" ${String(picked)===String(value)?'selected':''}>${esc(name)}</option>`).join('');
function ruleView(){
  const p=profile();
  return `<div class="setHead"><h3>工作模式</h3>${isStory()?'<span>论文冲刺</span>':`<select id="profileSel" aria-label="切换工作模式">${options(prefs.profiles.map((p,i)=>[i,p.name]),prefs.index)}</select><button data-ui="new" title="新建或复制工作模式">${icon('Plus',16)}新建</button><button data-ui="rename" aria-label="编辑当前模式">${icon('Pencil',15)}</button>`}</div>
    <p class="caption">${isStory()?'同一份名单决定小鱼什么时候跃起。':'点应用名称打开模拟窗口，点铅笔修改规则。'}</p>
    <div class="groups">${groupRules('ebb')}${groupRules('rise')}</div>
    <div class="row"><span>没有命中的窗口</span><select aria-label="没有命中的窗口" id="otherRule" ${isStory()?'disabled':''}>${options([['hold','水位不动'],['rise','涨潮'],['ebb','退潮']],p.other)}</select></div>
    ${isStory()?'':`<div class="addrow"><button data-ui="add" data-val="ebb">${icon('Plus',16)}手动添加</button><button data-ui="capture" ${!S.app?'disabled':''}>${icon('Scan',16)}识别后添加</button></div>`}
    <p class="explainer">网页只识别模拟桌面里的窗口。匹配顺序为整个应用、单个窗口、标题、网站域名。切换模式保留当前水位。</p>`
}
function looksView(){
  const view=look();
  const tile=(name,kind)=>`<button data-ui="${kind}" data-val="${name}" aria-pressed="${view[kind]===name}" ${isStory()?'disabled':''}>${kind==='glass'?'<canvas width="300" height="370" data-glass="'+name+'"></canvas>':'<img alt="" src="'+art[name].src+'">'}<span>${choices[name]||'我的鱼'}</span></button>`;
  return `<div class="setHead"><h3>瓶子与鱼</h3></div>
    <div class="tiles">${bottles.map(i=>tile(i,'glass')).join('')}</div>
    <div class="tiles small">${[...fishes,...(art.custom?['custom']:[])].map(i=>tile(i,'fish')).join('')}</div>
    ${isStory()?'':`<div class="row"><span>透明鱼图 <small>仅在本次体验有效</small></span><button data-ui="upload">${icon('Upload',15)}导入 PNG 或 WebP</button><input type="file" id="uploadFile" accept="image/png,image/webp" hidden></div>`}
    <div class="row"><span>瓶身大小</span><input id="petScale" aria-label="瓶身大小" type="range" min="65" max="124" value="${view.size}" ${isStory()?'disabled':''}><output id="scaleVal">${view.size}%</output></div>
    <div class="row"><span>瓶子位置</span><button data-ui="resetPos">放回桌角</button></div>`
}
function renderChoices(){
  for(const tile of $$('canvas[data-glass]'))petFrame(tile,{...look(),glass:tile.dataset.glass},1.7,1,false)
}
function speedView(){
  const interval=(k,t)=>`<div class="row speed"><span>${t}</span><input aria-label="${t}滑块" type="range" data-pace="${k}" value="${prefs[k]}" min="1" max="${Math.max(60,prefs[k])}"><input aria-label="${t}秒数" type="number" min="1" max="3600" data-entry="${k}" value="${prefs[k]}"> 秒</div>`;
  return `<div class="setHead"><h3>潮汐与提醒</h3></div><p class="caption">网页加速演示。原生默认在第 2、5、8 分钟经过刻度，第 10 分钟满瓶。</p>
   ${isStory()?`<div class="row">剧情的水位随故事进度变化。</div>`:`${interval('rise','低潮到第三道刻度')}${interval('ebb','退一格用时')}
   <div class="row"><label for="jump">小鱼跃出瓶口</label><input id="jump" type="checkbox" role="switch" ${prefs.look.jump?'checked':''}></div>
   <div class="row"><span>最近一段涨潮</span><button data-ui="correct" ${!S.lastVisit||S.play||S.demo?'disabled':''}>这段算工作</button></div>
   <div class="row"><span>暂时离开</span><button data-ui="rest" ${S.play?'disabled':''}>${S.rest>0?'结束休息':'休息 5 分钟'}</button></div>
   <div class="row"><span>从低潮开始</span><button data-ui="resetWater">重置水位</button></div>`}
   <p class="explainer">手机或电脑开启「减弱动态效果」时，满瓶会显示静态水花，鱼留在水里。</p>`
}
function dialog(heading,html,submitText,onok){
  const w=$('#dialog');w.hidden=false;w.innerHTML=`<form><h3>${heading}</h3>${html}<div class="formBtns"><button type="button" data-ui="dismiss" class="secondary">取消</button><button class="primary" type="submit">${submitText}</button></div><p class="validation" role="alert"></p></form>`;
  $('.panelWrap').inert=true;$('.panelTop').inert=true;
  w.querySelector('form').onsubmit=e=>{e.preventDefault();onok()};
  w.querySelector('input:not([type=hidden]),select,button')?.focus({preventScroll:true})
}
function dismiss(){if($('#dialog')){$('#dialog').hidden=true;$('#dialog').innerHTML='';$('.panelWrap').inert=false;$('.panelTop').inert=false}}
function updated(msg){
  S.corrected=false;S.lastVisit=null;save();refreshUI();renderPanel(true);if(msg)toast(msg)
}
function profileEditor(edit){
  dialog(edit?'编辑工作模式':'新建工作模式',`<label>模式名称<input id="profileName" type="text" maxlength="16" required value="${edit?esc(profile().name):''}" placeholder="例如，期末复习"></label>
    ${!edit?'<label class="copyprofile"><input type="checkbox" id="cloneProfile" checked>复制当前模式的规则</label>':prefs.profiles.length>1?'<button class="danger" data-ui="deleteProfile" type="button">删除这个模式</button>':''}`,edit?'保存':'创建并切换',()=>{
      const n=$('#profileName').value.trim();
      if(!n||prefs.profiles.some((p,i)=>p.name===n&&(!edit||i!==prefs.index))){$('.validation').textContent='请填写一个没有用过的名称。';return}
      if(edit)profile().name=n;else{
        prefs.profiles.push($('#cloneProfile').checked?{...JSON.parse(JSON.stringify(profile())),name:n}:preset(n,[],[]));prefs.index=prefs.profiles.length-1
      }
      updated('已保存「'+n+'」')
    })
}
function ruleEditor(entry,index=-1,capture=false){
  const p=profile(),editing=index>=0;
  dialog(capture?'从当前窗口添加':editing?'修改规则':'添加规则',`<label>应用<select id="ruleApp" ${capture?'disabled':''}>${options(appIds.map(k=>[k,APPS[k].name]),entry.app)}</select></label>
    <label>匹配范围<select id="ruleScope"></select></label>
    <label id="condition" hidden>匹配内容<input id="rulePattern" maxlength="90" autocomplete="off"></label>
    <label>移入<select id="ruleRole">${options([['ebb','白名单 · 退潮'],['rise','黑名单 · 涨潮']],entry.action)}</select></label>
    <p class="ruleNote"></p>${editing?'<button type="button" class="danger" data-ui="removeRule" data-val="'+index+'">删除规则</button>':''}`,'保存',()=>{
      let id=$('#ruleApp').value,field=$('#ruleScope').value,action=$('#ruleRole').value,pat=$('#condition').hidden?'':$('#rulePattern').value.trim(),out=$('.validation');
      if(!pat&&!$('#condition').hidden){out.textContent='请输入要匹配的内容。';return}
      if(field==='domain'){try{pat=new URL(pat.includes('://')?pat:'https://'+pat).hostname.toLowerCase();if(!pat.includes('.'))throw Error()}catch{out.textContent='请填写完整域名，例如 lib.whu.edu.cn。';return}}
      const next=rule(id,action,field,pat);
      const same=r=>r.app===id&&r.field===field&&r.pattern.toLowerCase()===pat.toLowerCase();
      const conflict=p.rules.some(r=>same(r)&&r.action!==action);
      const commit=()=>{p.rules=p.rules.filter((r,i)=>i!==index&&!same(r));p.rules.push(next);updated('已加入'+listName[action])};
      if(conflict)dialog('移动到'+listName[action]+'？','<p>确认后，'+APPS[id].name+' 的这条规则将从原来的名单移除。</p>','确认移动',commit);else commit()
    });
  const app=$('#ruleApp'),scope=$('#ruleScope'),input=$('#rulePattern');
  const changeScope=(init=false)=>{
    const field=scope.value,id=app.value;
    $('#condition').hidden=!['title','domain'].includes(field);
    input.value=init&&entry.pattern?entry.pattern:field==='domain'?S.page:field==='title'?titleOf(id):'';
    $('.ruleNote').textContent=field!=='app'&&p.rules.some((r,i)=>i!==index&&r.app===id&&r.field==='app')?'此应用已有整应用规则，优先级更高。删除该规则后，细分规则才会生效。':field==='window'?'规则只对这扇模拟窗口有效，关闭窗口后失效。':capture?'已识别「'+titleOf(S.app)+'」':'每个模拟应用仅在本网页中打开。'
  };
  function changeApp(init=false){
    const id=app.value;
    scope.innerHTML=options(Object.entries(fields).filter(([k])=>(k!=='domain'||id==='web')&&(k!=='window'||id===S.app||editing&&id===entry.app)),init?entry.field:'app');
    changeScope(init)
  }
  changeApp(true);app.onchange=()=>changeApp();scope.onchange=()=>changeScope()
}
layer.addEventListener('click',e=>{
  const b=e.target.closest('button');
  if(e.target===layer){closePanel();return}
  if(e.target.id==='dialog'){dismiss();return}
  if(!b)return;
  const {ui,val}=b.dataset;
  if(b.dataset.tab){tab=b.dataset.tab;renderPanel();return}
  switch(ui){
    case 'close':closePanel();break;
    case 'switch':closePanel();freeMode();openPanel(tab);break;
    case 'play':closePanel();togglePlay();break;
    case 'new':profileEditor(false);break;
    case 'rename':profileEditor(true);break;
    case 'dismiss':dismiss();break;
    case 'deleteProfile':dialog('删除当前模式？','<p>「'+esc(profile().name)+'」的名单也会删除。</p>','删除',()=>{prefs.profiles.splice(prefs.index,1);prefs.index=0;updated()});break;
    case 'openapp':if(!isStory()){closePanel();choseApp(val)}break;
    case 'add':ruleEditor(rule(S.app||'word',val));break;
    case 'capture':if(S.app)ruleEditor(rule(S.app,decide().action==='rise'?'rise':'ebb'),-1,true);break;
    case 'edit':ruleEditor(profile().rules[+val],+val);break;
    case 'removeRule':profile().rules.splice(+val,1);updated('已移除这条规则');break;
    case 'glass':case 'fish':prefs.look[ui]=val;save();renderPanel(true);petFrame($('#petCanvas'),look(),S.water,S.time,S.play);break;
    case 'upload':$('#uploadFile').click();break;
    case 'resetPos':resetPos();closePanel();break;
    case 'rest':stopDemo();S.rest=S.rest>0?0:300;closePanel();refreshUI();break;
    case 'correct':if(S.lastVisit){S.water=Math.max(0,S.lastVisit.before-S.lastVisit.dt/prefs.ebb);S.corrected=true;S.lastVisit=null;resetMotion(S.water);closePanel();refreshUI();toast('最近一段已按工作时间重算')}break;
    case 'resetWater':stopDemo();S.water=0;S.lastVisit=null;resetMotion(0);closePanel();refreshUI();break
  }
});
layer.addEventListener('input',e=>{
  const input=e.target;
  if(input.id==='petScale'){prefs.look.size=+input.value;$('#scaleVal').textContent=input.value+'%';save();syncPet();resetPos()}
  if(input.dataset.pace){const k=input.dataset.pace;prefs[k]=+input.value;layer.querySelector('[data-entry="'+k+'"]').value=input.value;save()}
});
layer.addEventListener('change',async e=>{
  const input=e.target;
  if(input.id==='profileSel'){prefs.index=+input.value;updated()}
  if(input.id==='otherRule'){profile().other=input.value;updated()}
  if(input.id==='jump'){prefs.look.jump=input.checked;save()}
  if(input.dataset.entry){const k=input.dataset.entry;prefs[k]=clamp(Math.round(+input.value)||1,1,3600);save();renderPanel(true)}
  if(input.id==='uploadFile'&&input.files[0]){
    const f=input.files[0];if(!['image/png','image/webp'].includes(f.type)||f.size>15000000){toast('请选择小于 15 MB 的 PNG 或 WebP');return}
    const u=URL.createObjectURL(f);const img=new Image();img.src=u;
    try{await img.decode();if(!img.naturalWidth||!img.naturalHeight)throw Error();if(art.custom)URL.revokeObjectURL(art.custom.src);art.custom=img;prefs.look.fish='custom';save();renderPanel(true);petFrame($('#petCanvas'),look(),S.water,S.time,S.play)}catch{URL.revokeObjectURL(u);toast('无法读取这张图片')}
  }
});
document.addEventListener('keydown',e=>{
  if(!layer.hidden){
    const nested=$('#dialog')&&!$('#dialog').hidden;
    if(e.key==='Escape'){if(nested)dismiss();else closePanel();return}
    if(e.key==='Tab'){
      const a=[...(nested?$('#dialog'):layer).querySelectorAll('button:not(:disabled),select:not(:disabled),input:not(:disabled)')].filter(el=>el.offsetWidth);
      if(!a.length)return;
      if(!a.includes(document.activeElement)||e.shiftKey&&a[0]===document.activeElement||!e.shiftKey&&a.at(-1)===document.activeElement){e.preventDefault();a[e.shiftKey?a.length-1:0].focus()}
    }return
  }
  if(e.target.matches('input,select,[contenteditable=true]'))return;
  if(e.key==='Escape'&&win.classList.contains('enlarged'))win.classList.remove('enlarged')
});
