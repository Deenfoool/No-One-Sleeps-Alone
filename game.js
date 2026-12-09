import {fresh,advance,taskNames,roomFor,stockNames,dateText} from './simulation.js';
const $=id=>document.getElementById(id), key='nosa-save-v1';let state=fresh();try{const raw=localStorage.getItem(key);if(raw){const s=JSON.parse(raw);if(s.version===1&&s.people?.length===5)state=s}}catch{}
let updateScene=()=>{},chooseRoom=()=>{};

function persist(){try{localStorage.setItem(key,JSON.stringify(state))}catch{$('status').textContent='Не удалось сохранить в браузере'}}
function render(){$('clock').textContent=dateText(state);$('stock').className='stock';$('stock').replaceChildren(...Object.entries(state.stock).map(([k,v])=>{const el=document.createElement('span');el.textContent=stockNames[k]+': '+v;return el}));$('people').replaceChildren(...state.people.map((p,i)=>{const el=document.createElement('div');el.className='person';const label=document.createElement('div');label.className='person-title';label.textContent=p.name+' · '+p.role;const stats=document.createElement('div');stats.className='person-stats';for(const [name,value] of [['Здоровье',p.health],['Сытость',p.satiety],['Силы',p.energy],['Дух',p.morale]]){const item=document.createElement('div');const txt=document.createElement('span');txt.textContent=name+' '+value;const bar=document.createElement('i');const fill=document.createElement('b');fill.style.width=Math.max(0,Math.min(100,value))+'%';fill.className=value<25?'critical':value<55?'warning':'stable';bar.append(fill);item.append(txt,bar);stats.append(item)}const s=document.createElement('select');for(const [k,v] of Object.entries(taskNames)){const o=document.createElement('option');o.value=k;o.textContent=v;s.append(o)}s.value=p.task;s.disabled=state.ended||!p.health;s.onchange=()=>{p.task=s.value;persist();updateScene()};el.append(label,stats,s);return el}));$('log').replaceChildren(...state.log.slice(-10).reverse().map(t=>{const p=document.createElement('p');p.textContent=t;return p}));$('advance').disabled=state.ended;updateScene()}
$('advance').onclick=()=>{advance(state);persist();render()};$('save').onclick=()=>{persist();$('status').textContent='Состояние сохранено в браузере'};$('reset').onclick=()=>{if(confirm('Начать новую игру? Сохранение будет заменено.')){state=fresh();persist();render()}};render();

import {createShelterScene} from './src/shelter-scene.js?v=0.4.1';
try {
 const visual=createShelterScene(window.BABYLON,$('view'),{status:$('status'),rooms:$('rooms'),getState:()=>state,roomFor});
 updateScene=visual.update;
 updateScene();
}catch(e){$('status').textContent='3D недоступно: '+e.message+' · управление продолжает работать';console.error(e)}
