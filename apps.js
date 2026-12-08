// The desktop is self-contained. Its app names, windows and rules are simulations.
const APPS={
  word:{name:'Word',title:'校园夜间自习空间调研报告.docx',bg:['#41a2ff','#1153bc'],mark:'<path fill="#134db4" d="M24 9h29v45H24z"/><path fill="#53b3fb" d="M23 9h30v12H23z"/><path fill="#2984e1" d="M23 21h30v11H23z"/><path fill="#1764c9" d="M23 33h30v11H23z"/><rect x="6" y="14" width="36" height="36" rx="4" fill="#114aa2"/><path fill="none" stroke="white" stroke-width="3.8" stroke-linejoin="round" d="m12 23 5.5 19 6-18 5.5 18 6-19"/>'},
  zotero:{name:'Zotero',title:'我的文库',bg:['#fff','#f5f4f3'],mark:'<path d="M13 14h38v6L25 46h26v6H13v-6l26-26H13Z" fill="#b6231c"/><path d="M13 14h38l-6 6H13z" fill="#ec4c39"/>'},
  obsidian:{name:'Obsidian',title:'珞珈笔记',bg:['#393453','#171326'],mark:'<path fill="#8752ee" d="M15 48 11 29l10-9 9-13 15 6 5 17 3 11-21 16Z"/><path fill="#c7a4ff" d="m11 29 10-9 9-13 3 13-8 18-10 10Z"/><path fill="#6734ce" d="m25 38 8-18 9 17-10 20Z"/><path fill="#a973ff" d="M30 7 45 13 33 20 25 38 21 20Z"/><path fill="#5927ac" d="m45 13 5 17 3 11-21 16 10-20-9-17Z"/>'},
  code:{name:'VS Code',title:'调研分析 · study.py',bg:['#fff','#e8f5ff'],mark:'<path fill="#1485d8" d="M6 23l7-7 27 20v13Z"/><path fill="#0470c0" d="M6 41l7 7L43 25V9Z"/><path fill="#19a6fa" d="M40 7l15 6v38l-15 6Z"/><path fill="#0894ee" d="m40 7 15 6-15 14v-6Z"/>'},
  match:{name:'锋线对决',title:'锋线对决 · 港城',bg:['#24314c','#101725'],mark:'<path d="M9 13h44l-6 9H24l-7 11Z" fill="#f9c458"/><path d="M26 27h18l-6 9h-7l-9 15H11Zm17 10 10-17v14L42 52H30Z" fill="#ff8337"/><path d="m17 13 7 9h14l6-9Z" fill="#fff2c9" opacity=".68"/>'},
  mango:{name:'芒果TV',title:'芒果TV · 正在热播',bg:['#ffca32','#fa7112'],mark:'<path d="M42 10c15 2 16 19 10 31-6 11-30 18-38 8S9 27 17 19q10-10 25-9Z" fill="none" stroke="white" stroke-width="4.4"/><path d="m20 40 4-16 7 11 10-13 2 16" fill="none" stroke="white" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/>'},
  video:{name:'腾讯视频',title:'腾讯视频 · 纪录片',bg:['#fff','#eaf1fa'],mark:'<path d="M10 13Q13 5 22 9L51 26Q59 31 51 38L22 55Q10 61 10 49Z" fill="#18c971"/><path d="M24 12q1-7 9-3l23 18q6 5 0 10L34 54q-8 6-10-2Z" fill="#ffb51e"/><path d="M17 17Q17 9 25 14L49 28Q55 32 49 36L25 50Q17 54 17 47Z" fill="#0b9df7"/><path d="m25 22 17 10-17 10Z" fill="white"/>'},
  settings:{name:'潮汐瓶设置',bg:['#e7ebf2','#939aa8'],mark:'<g transform="translate(5 5) scale(2.25)" stroke="#303b4b" stroke-width="2.6" fill="#566171" stroke-linecap="round" stroke-linejoin="round">'+glyphs.Settings+'</g><circle cx="32" cy="32" r="11" stroke="#d7dbe5" stroke-width="4" fill="#596375"/><circle cx="32" cy="32" r="5" fill="#252c39"/>'},
  delta:{name:'三角洲行动',title:'游戏组队',bg:['#6da394','#1a4948'],glyph:'Gamepad2'},
  cs:{name:'CS:GO',title:'游戏组队',bg:['#f2b651','#bf6a20'],glyph:'Gamepad2'},
  web:{name:'浏览器',title:'校园学习资料',bg:['#32c9ff','#0862df'],glyph:'Globe'}
};
const dockApps=['word','zotero','obsidian','code','match','mango','video','settings'];
const appIds=Object.keys(APPS).filter(id=>id!=='settings');
let uid=0;
function appIcon(id){
  const a=APPS[id],k='grad'+uid++;
  return '<svg aria-hidden="true" class="appicon" viewBox="0 0 64 64"><defs><linearGradient id="'+k+'" x1="0" y1="0" x2=".15" y2="1"><stop stop-color="'+a.bg[0]+'"/><stop offset="1" stop-color="'+a.bg[1]+'"/></linearGradient></defs><rect x="1.5" y="1.5" width="61" height="61" rx="14.5" fill="url(#'+k+')" stroke="#ffffff69" stroke-width="1.2"/>'+(a.mark||'<g transform="translate(12 12) scale(1.66)" stroke="white" stroke-linecap="round" stroke-width="2" stroke-linejoin="round" fill="none">'+glyphs[a.glyph]+'</g>')+'</svg>';
}
