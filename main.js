'use strict';
const $=s=>document.querySelector(s), $$=s=>[...document.querySelectorAll(s)];
const desk=$('#desk'), win=$('#window'), pet=$('#pet'), dock=$('#dock'), notices=$('#notices'), layer=$('#layer');
const esc=s=>String(s).replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const firstLook={glass:'T010',fish:'F02',jump:true,size:100};
const rule=(app,action,field='app',pattern='')=>({app,action,field,pattern});
const preset=(name,good,bad)=>({name,other:'hold',rules:[...good.map(k=>rule(k,'ebb')),...bad.map(k=>rule(k,'rise'))]});
const distractions=['match','mango','video','delta','cs'];
const storyProfile=preset('论文冲刺',['word','zotero','obsidian','code'],distractions);
const defaults=()=>({
  look:{...firstLook},index:0,rise:12,ebb:4,profiles:[
    preset('日常工作',['word','zotero','obsidian','code'],distractions),
    preset('写作',['word','zotero','obsidian','web'],distractions),
    preset('开发',['code','obsidian'],distractions)]
});
let prefs=defaults();
try{const saved=JSON.parse(localStorage.getItem('tb.preview.v1'));if(saved?.profiles?.[saved.index]&&bottles.includes(saved.look.glass)&&fishes.includes(saved.look.fish))prefs=saved}catch{}
function save(){
  try{let snap=JSON.parse(JSON.stringify(prefs));snap.profiles.forEach(p=>p.rules=p.rules.filter(r=>r.field!=='window'));if(snap.look.fish==='custom')snap.look.fish='F02';localStorage.setItem('tb.preview.v1',JSON.stringify(snap))}catch{}
}
const profile=()=>S.mode==='story'?storyProfile:prefs.profiles[prefs.index];
const look=()=>S.mode==='story'?firstLook:prefs.look;
const S={mode:'story',step:'intro',elapsed:0,time:0,water:1.44,app:'word',play:false,rest:0,
  completed:false,paused:false,first:true,editing:'',memo:'',page:'lib.whu.edu.cn',demo:0,clock:1367,lastVisit:null,corrected:false};
const pages=[['lib.whu.edu.cn','武汉大学图书馆','文献检索'],['study.whu.edu.cn','课程作业','课程资料'],['video.example','周末放映室','视频推荐']];
const textBody='建议把部分靠近宿舍区的教室开放至深夜，增设桌灯和插座。让晚归的同学有一处安心写完最后一段的地方。';
const labels={rise:'涨潮',ebb:'退潮',hold:'水位不动'};
const listName={rise:'黑名单',ebb:'白名单',hold:'其他'};
const titleOf=id=>id==='web'?(pages.find(p=>p[0]===S.page)?.[1]||S.page):APPS[id]?.title||'桌面';
const fields={app:'整个应用',window:'仅此窗口',title:'标题包含',domain:'网站域名'};
function decide(id=S.app){
  if(!id)return {action:'hold',field:'none'};
  let rules=profile().rules.filter(r=>r.app===id);
  const title=titleOf(id).toLowerCase();
  let best=rules.find(r=>r.field==='app')||rules.find(r=>r.field==='window')||
    rules.filter(r=>r.field==='title'&&title.includes(r.pattern.toLowerCase())).sort((a,b)=>b.pattern.length-a.pattern.length)[0]||
    rules.filter(r=>r.field==='domain'&&(S.page===r.pattern||S.page.endsWith('.'+r.pattern))).sort((a,b)=>b.pattern.length-a.pattern.length)[0];
  return best||{field:'other',action:profile().other}
}
const steps={
  intro:{duration:4.6,to:'invite',from:0,end:.67},
  invite:{from:.67,app:'match',hint:'点开「锋线对决」，就玩一把'},
  gaming:{duration:13.5,to:'back',from:1,end:2},
  back:{from:2,app:'word',hint:'切回 Word，赶紧写论文'},
  writing:{duration:12.2,to:'submit',from:2.12,end:2.83},
  submit:{from:2.83,app:'send',hint:'点击提交论文'},
  reply:{duration:6.6,to:'relax',from:3,end:3.72},
  relax:{from:3.72,app:'play',hint:'让小鱼一起放松吧'},
  ending:{duration:6.5,to:'done',from:3.85,end:4},
  done:{from:4}
};
const chapters=['收到邀请','就玩一把','重回专注','提交论文','安心娱乐'];
const isStory=()=>S.mode==='story';
const activeStep=()=>steps[S.step];
let previewTick=0,sceneLive=true,toastID=0;
let paintGuide=()=>{};
function toast(txt,ms=2350){
  const t=$('#toast');t.textContent=txt;t.hidden=false;clearTimeout(toastID);toastID=setTimeout(()=>t.hidden=true,ms)
}
function makeDock(){
  const visible=isStory()?dockApps:[...dockApps.slice(0,4),'web',...dockApps.slice(4)];
  dock.innerHTML=visible.map(id=>`${id==='match'||id==='settings'?'<span class="dockline"></span>':''}<button data-app="${id}" class="dockapp" aria-label="${APPS[id].name}">${appIcon(id)}<span class="tip">${APPS[id].name}</span></button>`).join('');
  $('#journey').innerHTML=chapters.map((c,i)=>`${i?'<span class="trail"><em></em></span>':''}<span class="station"><b></b><span>${c}</span></span>`).join('');
}
let currentProgress=-9;
function progress(p){
  if(Math.abs(currentProgress-p)<.001&&p!==4)return;
  currentProgress=p;
  $$('.station').forEach((el,i)=>{
    const past=i<Math.floor(p+.00005)||S.step==='done';
    const active=i===Math.floor(p+.00005)&&!past;
    const kind=past?'past':active?'on':'';
    if(el.dataset.kind!==kind){el.dataset.kind=kind;el.querySelector('b').innerHTML=past?icon('Check',12,3):'';if(active)el.setAttribute('aria-current','step');else el.removeAttribute('aria-current')}
  });
  $$('.trail em').forEach((l,i)=>l.style.transform='scaleX('+clamp(p-i)+')');
  $('#journey').dataset.value=p.toFixed(3)
}
function emitNote(type,who,body,time='现在',action='',delay=0){
  const tag=action?'button':'div',style=type==='paper'?'BookOpen':type==='game'?'Gamepad2':type==='fish'?'Fish':type==='done'?'Check':'MessageSquareText';
  return `<${tag} class="note ${type}" style="--delay:${delay}s" ${action?'data-act="'+action+'"':''}>
    <span class="avatar">${icon(style,26,1.95)}</span>
    <span class="notebody"><span class="notehead"><strong>${who}</strong><time>${time}</time></span><span class="notecontent">${body}</span></span>
  </${tag}>`
}
const cardIcons={};
function ruleCard(id){
  const a=decide(id),up=a.action==='rise';
  return `<button class="note rulecard" data-act="status" title="查看论文冲刺模式的黑白名单"><span class="avatar">${cardIcons[id]??=appIcon(id)}</span><span class="notebody"><span class="notehead"><strong>${APPS[id].name}</strong><time>${profile().name==='论文冲刺'?'论文冲刺模式':'当前规则'}</time></span><span class="notecontent">${a.field==='other'?'未分类':listName[a.action]}<span class="rule-dot">·</span>${up?(S.step==='back'?'水满了，小鱼跳起来了':'水位正在上升'):(S.step==='submit'?'小鱼安静下来了':'水位正在回落')}</span></span></button>`
}
function messages(){
  const state=[S.step,S.app,S.elapsed>.22,S.elapsed>1.1,S.elapsed>1.55,S.elapsed>3.3,S.elapsed>7.9].join('|');
  if(notices.state===state)return;
  notices.state=state;
  let m='';
  if(S.step==='intro'||S.step==='invite'){
    const intro=S.step==='intro';
    if(!intro||S.elapsed>.22)m+=emitNote('paper','课程论文小组','余舟，今晚十二点截止，就差你那段结论啦！','22:46');
    if(!intro||S.elapsed>1.55)m+=emitNote('game','开黑小分队','小余！快上号，三缺一，就差你了！','22:47','join')
  }else if(S.step==='gaming'||S.step==='back'){
    m=ruleCard('match');
    if(S.step==='back')m+=emitNote('paper','课程论文小组','小余，还顺利吗？离截止只剩 42 分钟了。','23:18','back');
    else if(S.elapsed>7.9)m+=emitNote('game','开黑小分队','再来一把？这次肯定是最后一把！','23:08')
  }else if(S.step==='writing'||S.step==='submit'){
    m=ruleCard(S.app);
    if(S.step==='submit')m+=emitNote('paper','课程论文小组','结论补齐了，赶紧交吧！','23:46','submit')
  }else if(S.step==='reply'||S.step==='relax'){
    if(S.step==='relax'||S.elapsed>1.1)m=emitNote('me','余舟','交了！还缺人吗？','23:47');
    if(S.step==='relax'||S.elapsed>3.3)m+=emitNote('game','开黑小分队','给你留着位置呢。','23:47');
  }else if(S.step==='ending'){
    m=emitNote('fish','娱乐模式已开启','论文交了。这一局，小鱼也放个假。','23:48');
  }
  if(notices.rendered!==m){
    notices.rendered=m;
    const tpl=document.createElement('template');tpl.innerHTML=m;
    [...tpl.content.children].forEach((el,i)=>{
      const old=notices.children[i];if(!old)notices.append(el);else if(old.outerHTML!==el.outerHTML)old.replaceWith(el)
    });
    const n=(m.match(/class="note /g)||[]).length;
    while(notices.childElementCount>n)notices.lastElementChild.remove()
  }
}
function drawClock(minutes){
  let str=String(Math.floor(minutes/60)%24).padStart(2,'0')+':'+String(Math.floor(minutes)%60).padStart(2,'0');
  if($('#clock').textContent!==str)$('#clock').textContent=str
}
function syncPet(){
  const rule=decide(),inf=$('#tideLabel'),a=S.corrected?'ebb':rule.action;
  const atStart=['intro','invite'].includes(S.step);
  const msg=S.step==='relax'?'进入娱乐模式':S.play?'娱乐模式':S.rest>0?'休息 '+clockText(S.rest):S.demo?'演示一轮潮汐':!S.app?'桌面 · 水位不动':S.corrected?'这段算工作':atStart?'白名单 · 退潮':(rule.field==='other'?'其他':listName[a])+' · '+(S.water>=4&&a==='rise'?'已满瓶':S.water<=0&&a==='ebb'?'低潮':labels[a]);
  const label=icon(S.play?'Bubbles':S.step==='relax'?'Gamepad2':S.rest>0?'Coffee':'Waves',17,2)+msg;
  if(inf.dataset.text!==msg){inf.innerHTML=label;inf.dataset.text=msg;inf.setAttribute('aria-label',msg);inf.className=S.step==='relax'?'prompt':S.play?'leisure':a}
  const scale=look().size/100;pet.style.setProperty('--scale',scale);
}
function clockText(s){s=Math.ceil(s);return Math.floor(s/60)+':'+String(s%60).padStart(2,'0')}
function refreshUI(){
  desk.dataset.mode=S.mode;desk.dataset.step=S.step;
  $('#storyTab').setAttribute('aria-pressed',isStory());$('#freeTab').setAttribute('aria-pressed',!isStory());
  $('#journey').hidden=!isStory();$('#freebar').hidden=isStory();
  const target=isStory()?activeStep().app:'';
  $$('.dockapp').forEach(el=>{
    el.classList.toggle('active',el.dataset.app===S.app);
    el.classList.toggle('target',el.dataset.app===target)
  });
  if(!isStory()){
    $('#freebar').innerHTML=`<button data-act="settings">${icon('SlidersHorizontal',16)}${esc(profile().name)}</button><span class="sep"></span><button data-act="play">${icon(S.play?'BookOpen':'Bubbles',16)}${S.play?'回到工作':'娱乐模式'}</button><span class="sep"></span><button data-act="demo">${icon(S.demo?'CirclePause':'Waves',16)}${S.demo?'结束演示':'演示潮汐'}</button>`;
  }
  syncPet();messages();setHint();
}
function setHint(){
  const el=$('#hint'),tag=$('.dockapp.target');
  if(!tag||!layer.hidden||!isStory()){el.hidden=true;return}
  el.innerHTML=icon('MousePointerClick',17,2)+activeStep().hint;el.hidden=false;
  let r=tag.getBoundingClientRect(),p=desk.getBoundingClientRect();
  const x=r.left-p.left+r.width/2,b=r.top-p.top;
  const left=clamp(x,el.offsetWidth/2+10,p.width-el.offsetWidth/2-10);
  el.style.cssText='left:'+left+'px;top:'+(b-18)+'px;--point:'+(x-left)+'px'
}
function windowHead(app,title){
  return `<div class="titlebar">
    <div class="lights">${['close','min','max'].map((a,i)=>`<button data-act="${a}" aria-label="${['关闭窗口','最小化窗口','缩放窗口'][i]}" title="${['关闭窗口','最小化窗口','缩放窗口'][i]}">${icon(['X','Minus','Maximize2'][i],9,2.4)}</button>`).join('')}</div>
    <div class="filename">${appIcon(app)}<span>${esc(title)}</span></div><span class="autoSave">${app==='word'?icon('CloudCheck',17):''}</span></div>`
}
function tool(name,label,cmd,more=''){return `<button title="${label}" aria-label="${label}" data-format="${cmd}" ${more}>${icon(name,16,1.9)}</button>`}
function wordView(){
  const editable=!isStory();
  const final=S.step==='submit'||(S.mode==='free'&&S.completed);
  return `<div class="wordtools">
    ${tool('Undo2','撤销','undo')+tool('Redo2','重做','redo')}<span></span>
    <label><select aria-label="字体" data-format="fontName"><option value="Songti SC">宋体</option><option value="PingFang SC">黑体</option><option value="Kaiti SC">楷体</option></select>${icon('ChevronDown',12)}</label>
    <label><select aria-label="字号" data-format="fontSize"><option value="3">小四</option><option value="4">四号</option><option value="5">三号</option></select>${icon('ChevronDown',12)}</label>
    <span></span>${tool('Bold','粗体','bold')+tool('Italic','斜体','italic')+tool('Underline','下划线','underline')}<span></span>
    ${tool('AlignLeft','左对齐','justifyLeft')+tool('AlignCenter','居中','justifyCenter')+tool('AlignRight','右对齐','justifyRight')+tool('List','列表','insertUnorderedList')}
    <div class="flex"></div>${tool('Search','查找','find')}
  </div>
  <div class="pagewell"><article class="sheet">
    <div class="paperhead"><span>武 汉 大 学</span><span>课程论文</span></div>
    <h2>校园夜间自习空间调研报告</h2>
    <div class="byline">余舟　 · 　武汉大学　 · 　第三小组</div>
    <h3>三、调研结果</h3>
    <p>晚上十点，图书馆闭馆的提示音响起。走访中，我们发现，不少同学会抱着电脑，继续寻找一间亮着灯的教室。</p>
    <h3>四、结论与建议</h3>
    <p id="typing" contenteditable="${editable?'true':'false'}" spellcheck="false" aria-label="论文结论" class="${!editable&&!final?'caret':''}">${editable?esc(S.editing||(final?textBody:'')):(final?textBody:'')}</p>
  </article></div>
  <div class="docfoot"><span>第 4 页，共 4 页</span><span id="count">共 ${(2486+(final?textBody.length:editable?S.editing.length:0)).toLocaleString('en-US')} 字</span><div class="flex"></div><span>${icon('BookOpen',14)} 中文（简体）</span><span class="zoom">100%</span></div>
  ${S.step==='submit'?`<button class="submit-action" data-act="submit">${icon('CloudUpload',19)}提交论文</button>`:''}`
}
function matchView(id){
  return `<div class="arena">
    <div class="matchBG"></div><div class="score"><b id="blue">8</b><div><strong id="matchtime">01:36</strong><small id="round">第 16 回合</small></div><b id="red">7</b></div>
    <div class="map"><i></i><i></i><i></i></div><div class="location">港城 · 团队竞技</div>
    <div class="matchCrew">${icon('Headphones',16)} <span>开黑小分队</span> 4 / 4</div>
    <div class="roundmsg" id="roundmsg" hidden>回合结束</div>
    <div class="teamBar"><b>余舟</b><span>阿川</span><span>豆包</span><span>大齐</span></div>
    <div class="arenaMark">${id==='match'?'锋线对决':'模拟游戏窗口'}</div>
  </div>`
}
function gameTick(t){
  if(!$('#blue'))return;
  let k=Math.floor(t/4.15),frac=t/4.15-k;
  const blue=8+Math.floor((k+1)/2)%5,red=7+Math.floor(k/2)%5;
  $('#blue').textContent=blue;$('#red').textContent=red;$('#matchtime').textContent='0'+clockText((1-frac)*96);
  $('#round').textContent='第 '+(blue+red+1)+' 回合';
  $('#roundmsg').hidden=frac<.82;$('#roundmsg').textContent=k%2?'下一回合':'本回合胜利'
}
function submittedView(){
  return `<div class="receipt"><div class="submiticon">${icon('Check',44,2.4)}</div><h2>论文已提交</h2><p>《校园夜间自习空间调研报告》</p><div>23:46　·　距离截止还有 14 分钟</div></div>`
}
function otherView(id){
  const items=['学习空间与大学生的归属感','高校图书馆的延时服务','高校自习空间的照明与环境','步行可达性与夜间出行'];
  if(id==='zotero')return `<div class="papers"><aside><b>我的文库</b><span>${icon('Folder',16)}课程论文</span> 调研资料<br>待阅读<br>已归档</aside><section><h3>课程论文</h3>${items.map((x,i)=>`<div>${icon('FileText',19)}<span>${x}<small>阅读笔记　·　文献 0${i+1}</small></span></div>`).join('')}</section></div>`;
  if(id==='obsidian')return `<div class="notes"><aside>${icon('FolderOpen',19)} 珞珈笔记<div>访谈记录</div><strong>结论提纲</strong><div>参考资料</div></aside><section><small>课程论文 / 结论提纲</small><h2>给晚归的同学留一盏灯</h2><blockquote>“到最后，我只想找个有插座、离宿舍近的位置。”</blockquote><p>受访同学最在意的三件事</p><ul><li>教室离宿舍区的距离</li><li>夜间开放的时段</li><li>桌灯和插座是否充足</li></ul></section></div>`;
  if(id==='code')return `<div class="code"><aside>资源管理器<br><br> ▾　论文分析<br>　　 study.py<br>　　 survey.csv</aside><pre><span># 哪些地方适合夜间自习？</span>
<b>from</b> collections <b>import</b> Counter

needs = [<em>'照明'</em>, <em>'插座'</em>, <em>'距离'</em>]
answers = Counter(needs)

<b>for</b> key, n <b>in</b> answers.items():
    <b>print</b>(key, n)
</pre></div>`;
  if(id==='web')return `<div class="webpages"><nav>${pages.map(([url,n])=>`<button data-web="${url}" class="${S.page===url?'selected':''}">${n}</button>`).join('')}</nav><div>${icon('Globe',17)} ${S.page}</div><section>${icon('BookOpen',36)}<h2>${titleOf('web')}</h2><p>${pages.find(p=>p[0]===S.page)[2]}</p></section></div>`;
  return `<div class="movie ${id}"><span>${APPS[id].name}　/　校园纪实</span><h2>珞珈的夜</h2><p>第一集　·　熄灯以后</p><button data-act="motion">${icon('Pause',16)} 暂停预览</button></div>`
}
function showApp(id,force=false){
  if(!force&&id===S.app&&!win.hidden)return;
  if(S.app==='word'&&$('#typing')?.isContentEditable)S.editing=$('#typing').textContent;
  if(S.app!==id){S.corrected=false;S.lastVisit=null;S.gameAt=S.time}
  S.app=id;win.hidden=!id;win.classList.remove('enlarged');win.style.removeProperty('--x');win.style.removeProperty('--y');
  if(id){
    const receipt=['reply','relax'].includes(S.step),game=['match','cs','delta'].includes(id);
    win.dataset.app=id;
    win.innerHTML=windowHead(id,receipt?'课程论文 · 提交记录':titleOf(id))+(receipt?submittedView():id==='word'?wordView():game?matchView(id):otherView(id));
    win.classList.remove('opening');void win.offsetWidth;win.classList.add('opening');
  }else win.innerHTML='';
  refreshUI()
}

// Story time advances only in a cutscene. Waiting phases have no timer.
function go(step){
  S.step=step;S.elapsed=0;$('#skip').hidden=true;$('#chapterEnd').hidden=true;
  const config=steps[step];progress(config.from);
  switch(step){
    case 'intro': S.water=1.44;S.completed=false;S.play=false;drawClock(1367);showApp('word',true);break;
    case 'invite':drawClock(1367);break;
    case 'gaming':showApp('match',true);S.gameAt=S.time;break;
    case 'back':S.water=4;drawClock(1398);break;
    case 'writing':showApp('word',true);drawClock(1398);break;
    case 'submit':S.water=.55;drawClock(1426);showApp('word',true);if($('.pagewell'))$('.pagewell').scrollTop=Math.max(0,$('.pagewell').scrollHeight-$('.pagewell').clientHeight-10);break;
    case 'reply': S.completed=true;showApp('word',true);drawClock(1426);break;
    case 'relax':drawClock(1427);break;
    case 'ending':S.play=true;S.playStart=S.time;drawClock(1428);showApp('match',true);break;
    case 'done':
      S.play=true;
      $('#chapterEnd').innerHTML=`<div class="endcard"><div class="endlogo"><img src="data:image/svg+xml;base64,PHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCA2NCA2NCI+PGRlZnM+PGxpbmVhckdyYWRpZW50IGlkPSJhIiB4Mj0iMCIgeTI9IjEiPjxzdG9wIHN0b3AtY29sb3I9IiNmY2ZmZmYiLz48c3RvcCBvZmZzZXQ9IjEiIHN0b3AtY29sb3I9IiNhY2ZmZTkiLz48L2xpbmVhckdyYWRpZW50PjxsaW5lYXJHcmFkaWVudCBpZD0iYiIgeDI9Ii4yIiB5Mj0iMSI+PHN0b3Agc3RvcC1jb2xvcj0iIzU3ZTVkNyIvPjxzdG9wIG9mZnNldD0iMSIgc3RvcC1jb2xvcj0iIzE1OWNhNSIvPjwvbGluZWFyR3JhZGllbnQ+PC9kZWZzPjxwYXRoIGQ9Ik0yMSAxMXY2Qy01IDMwIDggNjAgMzIgNjBzMzctMzAgMTEtNDN2LTYiIGZpbGw9InVybCgjYSkiIHN0cm9rZT0iI2VkZmVmYiIgc3Ryb2tlLXdpZHRoPSIzIi8+PHBhdGggZD0iTTEwLjUgMzNjOS02IDIzIDQgMzEgMHE3LTMgMTItMWM1IDMyLTQ2IDM2LTQzIDEiIGZpbGw9InVybCgjYikiLz48cmVjdCB4PSIxOCIgeT0iNSIgd2lkdGg9IjI4IiBoZWlnaHQ9IjgiIHJ4PSI0IiBmaWxsPSIjYmNlZmU1IiBzdHJva2U9IndoaXRlIiBzdHJva2Utd2lkdGg9IjMiLz48cGF0aCBkPSJNNDggMzZxLTIgNiAxIDEyLTctMS05LTVjLTQgOC0xNyA2LTIwIDAtMS02IDEwLTEyIDIwLTRaIiBmaWxsPSIjZmY5OTQ2IiBzdHJva2U9IiNmOWY1ZDEiIHN0cm9rZS13aWR0aD0iMiIvPjxjaXJjbGUgY3g9IjI2IiBjeT0iNDEiIHI9IjEuNyIgZmlsbD0iIzI2MzMzZCIvPjxwYXRoIGQ9Ik0xNiAzMXEwLTQgNi04IiBmaWxsPSJub25lIiBzdHJva2U9IndoaXRlIiBzdHJva2Utd2lkdGg9IjQiIHN0cm9rZS1saW5lY2FwPSJyb3VuZCIvPjxjaXJjbGUgY3g9IjE5IiBjeT0iMzUiIHI9IjEuOCIgZmlsbD0iI2ZmZiIvPjwvc3ZnPgo=" alt=""> 桌角潮汐瓶</div><h2>专心地工作，<br>也安心地玩。</h2><p>小余交了论文，小鱼追起了泡泡。</p><div><button class="primary" data-act="explore">现在轮到你了 · 自由体验</button><button class="secondary" data-act="restart">重看故事</button></div></div>`;
      $('#chapterEnd').hidden=false;break
  }
  refreshUI();
  $('#announce').textContent=config.hint||chapters[Math.floor(config.from)];
}
function tickStory(dt){
  const phase=activeStep();if(!phase?.duration)return;
  S.elapsed+=dt;const q=clamp(S.elapsed/phase.duration),t=S.elapsed;
  if(q>=1){go(phase.to);return}
  progress(phase.from+(phase.end-phase.from)*q);
  $('#skip').hidden=t<Math.min(2.4,phase.duration*.46);
  if(S.step==='gaming'){
    drawClock(1367+31*q);
    // As in the original, the fish jumps once at the third mark and repeats only at the brim.
    S.water=Math.min(4,1.44+t*.29)
  }
  if(S.step==='writing'){
    drawClock(1398+28*q);S.water=4-3.45*q;
    const id=t<1.8?'word':t<3.7?'zotero':t<5.6?'obsidian':'word';
    if(S.app!==id)showApp(id,true);
    if(id==='word'&&t>=5.6){
      const p=$('#typing'),s=textBody.slice(0,Math.ceil(textBody.length*clamp((t-5.6)/6.15)));
      if(p&&p.textContent!==s){
        p.textContent=s;$('#count').textContent='共 '+(2486+s.length).toLocaleString('en-US')+' 字';$('.pagewell').scrollTop=999
      }
    }
  }
  if(S.step==='reply'&&t>1)drawClock(1427);
  messages()
}
function freeMode(fromEnding=false){
  const id=fromEnding?'match':(S.app||'word');
  if(isStory()){
    S.mode='free';S.step='free';S.play=fromEnding;makeDock();
    S.rest=0;S.demo=0;S.corrected=false;S.lastVisit=null;S.water=fromEnding?S.water:1.6;
    if(fromEnding)S.playStart=S.time;
    resetMotion(S.water);$('#chapterEnd').hidden=true;$('#skip').hidden=true;closePanel();resetPos();
    showApp(id,true);toast(fromEnding?'点击下方「回到工作」即可恢复潮汐':'试试切换应用，点小鱼就能修改规则。',3100)
  }
  toDesk()
}
function toDesk(){window.scrollTo({top:0,behavior:'instant'})}
function restart(){
  closePanel();S.app='';S.mode='story';S.play=false;S.demo=0;S.rest=0;S.corrected=false;S.lastVisit=null;S.editing='';
  makeDock();currentProgress=-1;resetPos();toDesk();resetMotion(1.44);go('intro');$('#toast').hidden=true
}
function togglePlay(){
  if(isStory()){if(S.step==='relax')go('ending');else openPanel('rules');return}
  stopDemo();S.rest=0;S.play=!S.play;S.playStart=S.time;resetMotion(S.water);refreshUI();
  toast(S.play?'娱乐模式 · 水位已暂停，小鱼去追泡泡了':'已回到「'+profile().name+'」')
}
function stopDemo(){if(S.demo){S.water=S.saved;S.demo=0;resetMotion(S.water)}}
function demo(){
  if(S.demo)stopDemo();else{
    S.saved=S.water;S.demo=.01;S.play=false;S.rest=0;S.water=0;resetMotion(0)
  }refreshUI()
}
function tickFree(dt){
  if(S.demo){
    S.demo+=dt;
    S.water=S.demo<=8?S.demo/2:S.demo<13?4:Math.max(0,4-(S.demo-13)/1.55);
    if(S.demo>19.7){stopDemo();refreshUI()}return
  }
  if(S.play)return;
  if(S.rest>0){S.rest=Math.max(0,S.rest-dt);if(!S.rest)refreshUI();return}
  const role=S.corrected?'ebb':decide().action;
  if(role==='rise'){
    if(!S.lastVisit)S.lastVisit={before:S.water,dt:0};
    S.lastVisit.dt+=dt;
    const time=[0,.25,.625,1,1.25],a=Math.min(3,Math.floor(S.water));
    const after=time[a]+(time[a+1]-time[a])*(S.water-a)+dt/prefs.rise;
    let i=0;while(i<3&&after>=time[i+1])i++;
    S.water=Math.min(4,i+(after-time[i])/(time[i+1]-time[i]))
  }else if(role==='ebb')S.water=Math.max(0,S.water-dt/prefs.ebb)
}
function choseApp(id){
  if(id==='settings'){openPanel('rules');return}
  if(isStory()){
    if((S.step==='invite'||S.step==='intro'&&S.elapsed>1.5)&&id==='match')go('gaming');
    else if(S.step==='back'&&id==='word')go('writing');
    else if(id===S.app&&win.hidden){win.hidden=false}
    else if(id===S.app&&!win.hidden){win.classList.remove('enlarged');win.style.removeProperty('--x');win.style.removeProperty('--y');win.animate([{opacity:.75},{opacity:1}],{duration:210})}
    else toast(activeStep().hint?activeStep().hint+'，或从顶部切换到自由体验。':'当前是剧情片段，可在「自由体验」中切换应用。');
    return
  }
  if(S.demo)stopDemo();
  showApp(id,true)
}
function tick(dt){
  S.time+=dt;
  if(isStory())tickStory(dt);else tickFree(dt);
  if(S.time-previewTick>.12){
    previewTick=S.time;syncPet();gameTick(S.time-(S.gameAt||0))
  }
  petFrame($('#petCanvas'),look(),S.water,S.play?S.time-S.playStart:S.time,S.play,petMotion);
}
let lastFrame=0;
function frame(now){
  requestAnimationFrame(frame);
  if(now-lastFrame<31)return;
  const dt=clamp((now-lastFrame)/1000,0,.12);lastFrame=now;
  if(document.hidden)return;
  if(sceneLive&&layer.hidden)tick(dt);
  paintGuide(now*.001,dt);
}
function resetPos(){pet.style.left='';pet.style.top='';pet.classList.remove('dragged')}
let drag=null,preventTap=false;
desk.addEventListener('pointerdown',e=>{
  const onPet=e.target.closest('#glass'),bar=e.target.closest('.titlebar');
  if(!onPet&&(!bar||e.target.closest('button')||win.classList.contains('enlarged')))return;
  if(e.button!==0)return;
  let el=onPet?pet:win,rect=el.getBoundingClientRect(),area=$('#workspace').getBoundingClientRect();
  drag={el,x:e.clientX,y:e.clientY,rect,area,dx:parseFloat(el.style.getPropertyValue('--x'))||0,dy:parseFloat(el.style.getPropertyValue('--y'))||0};
  preventTap=false;(onPet||bar).setPointerCapture(e.pointerId)
});
desk.addEventListener('pointermove',e=>{
  if(!drag)return;
  let {el,rect,area,dx,dy}=drag,x=e.clientX-drag.x,y=e.clientY-drag.y;
  if(!preventTap&&Math.hypot(x,y)<5)return;preventTap=true;
  if(el===pet){
    el.classList.add('dragged');el.style.left=clamp(rect.left-area.left+x,0,area.width-rect.width)+'px';el.style.top=clamp(rect.top-area.top+y,0,area.height-rect.height)+'px'
  }else{
    el.style.setProperty('--x',dx+clamp(x,area.left-rect.left,area.right-rect.right)+'px');
    el.style.setProperty('--y',dy+clamp(y,area.top-rect.top,area.bottom-rect.bottom)+'px')
  }
});
for(const ev of ['pointerup','pointercancel'])document.addEventListener(ev,()=>{drag=null;setTimeout(()=>preventTap=false,0)});
$('#glass').onclick=()=>{if(!preventTap){if(S.step==='relax')go('ending');else openPanel('rules')}};
$('#glass').oncontextmenu=e=>{e.preventDefault();openPanel('rules')};
document.addEventListener('click',e=>{
  const btn=e.target.closest('button,[data-act]');
  if(!btn||!layer.hidden&&layer.contains(btn))return;
  const {act,app,format,web}=btn.dataset;
  if(app){choseApp(app);return}
  if(web){S.page=web;S.corrected=false;S.lastVisit=null;showApp('web',true);return}
  if(format){applyFormat(format);return}
  switch(act){
    case 'free':freeMode();break;
    case 'explore':freeMode(true);break;
    case 'restart':restart();break;
    case 'story':if(!isStory()||S.step==='done')restart();else toDesk();break;
    case 'about':if(document.fullscreenElement)document.exitFullscreen().then(()=>$('#about').scrollIntoView());else $('#about').scrollIntoView({behavior:reduce.matches?'instant':'smooth'});break;
    case 'settings':openPanel('rules');break;
    case 'status':if(S.step==='relax')go('ending');else if(S.play&&!isStory())togglePlay();else openPanel('rules');break;
    case 'join':choseApp('match');break;
    case 'back':choseApp('word');break;
    case 'submit':if(S.step==='submit')go('reply');break;
    case 'play':togglePlay();break;
    case 'demo':demo();break;
    case 'full':{
      const p=document.fullscreenElement?document.exitFullscreen():desk.requestFullscreen?.();
      if(!p)toast('当前浏览器不支持全屏');else p.catch(()=>toast('当前浏览器不支持全屏'));break
    }
    case 'skip':if(activeStep()?.to&&!$('#skip').hidden)go(activeStep().to);break;
    case 'max':win.classList.toggle('enlarged');break;
    case 'min':case 'close':
      if(isStory()){win.hidden=true;toast('点击程序坞里的应用图标重新打开');if(S.step==='submit')setTimeout(()=>{if(S.step==='submit')win.hidden=false},1600)}
      else{
        if(act==='close')for(let p of prefs.profiles)p.rules=p.rules.filter(r=>r.app!==S.app||r.field!=='window');
        showApp('');save()
      }break;
    case 'motion':{
      $('.movie').classList.toggle('held');const paused=$('.movie').classList.contains('held');
      btn.innerHTML=icon(paused?'Play':'Pause',16)+(paused?' 继续预览':' 暂停预览');break
    }
  }
});
function applyFormat(cmd,val){
  if(cmd==='find'){
    let input=$('#find');if(input){input.remove();return}
    input=document.createElement('input');input.id='find';input.placeholder='查找，按回车定位';input.setAttribute('aria-label','查找文档内容');win.appendChild(input);input.focus();
    input.onkeydown=e=>{
      if(e.key==='Escape'){input.remove();return}
      if(e.key!=='Enter'||!input.value)return;
      const walk=document.createTreeWalker($('.sheet'),NodeFilter.SHOW_TEXT);let n;
      while(n=walk.nextNode()){
        const i=n.data.indexOf(input.value);if(i<0)continue;
        const r=new Range();r.setStart(n,i);r.setEnd(n,i+input.value.length);const sel=getSelection();sel.removeAllRanges();sel.addRange(r);n.parentElement.scrollIntoView({block:'nearest'});return
      }toast('当前页没有匹配内容')
    };return
  }
  const typing=$('#typing');if(!typing||!typing.isContentEditable){toast('进入自由体验，可编辑论文最后一段。');return}
  if(!typing.contains(getSelection().anchorNode))typing.focus();
  document.execCommand(cmd,false,val)
}
document.addEventListener('mousedown',e=>{if(e.target.closest('button[data-format]'))e.preventDefault()});
win.addEventListener('input',e=>{if(e.target.id==='typing'){S.editing=e.target.innerText;$('#count').textContent='共 '+(2486+S.editing.length).toLocaleString('en-US')+' 字'}});
win.addEventListener('paste',e=>{if(e.target.closest('#typing')){e.preventDefault();document.execCommand('insertText',false,e.clipboardData.getData('text/plain'))}});
win.addEventListener('change',e=>{if(e.target.dataset.format)applyFormat(e.target.dataset.format,e.target.value)});
window.addEventListener('resize',()=>{resetPos();win.style.removeProperty('--x');win.style.removeProperty('--y');setHint()});
document.addEventListener('fullscreenchange',()=>$('#full').innerHTML=icon(document.fullscreenElement?'Minimize':'Maximize',16));
new IntersectionObserver(entries=>{for(const e of entries){sceneLive=e.isIntersecting&&e.intersectionRatio>.25}},{threshold:[0,.25]}).observe(desk);
$$('[data-icon]').forEach(el=>el.innerHTML=icon(el.dataset.icon,el.classList.contains('topicon')?16:18));
function startDesktop(){
  makeDock();go('intro');
  petFrame($('#petCanvas'),firstLook,S.water,0,false,petMotion);
  $('#startup').remove();
  requestAnimationFrame(frame);
  upgrade('luojia');
  upgrade('match')
}
function showRetry(){
  $('#startupText').textContent='桌面还没准备好，请重新加载。';
  $('#retryStartup').hidden=false
}
const documentReady=new Promise(resolve=>document.addEventListener('DOMContentLoaded',resolve,{once:true}));
Promise.all([imagesReady,documentReady]).then(startDesktop).catch(showRetry);
