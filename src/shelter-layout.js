// Coordinates in metres; open front faces +Z.
export const rooms=[
 {id:'storage',name:'Склад и вода',x:-5.2,y:-2.8,w:6.4,h:2.65},
 {id:'workshop',name:'Мастерская',x:3.85,y:-2.8,w:6.7,h:2.65},
 {id:'kitchen',name:'Кухня',x:-5.2,y:0,w:6.4,h:2.95},
 {id:'living',name:'Общая комната',x:3.85,y:0,w:6.7,h:2.95},
 {id:'bedroom',name:'Спальня',x:-5.2,y:3.15,w:6.4,h:2.95},
 {id:'medical',name:'Медпункт и связь',x:3.85,y:3.15,w:6.7,h:2.95},
 {id:'garage',name:'Гараж',x:10,y:0,w:5.2,h:2.95},
 {id:'attic',name:'Чердак · резерв',x:0,y:6.3,w:11,h:1.75}
];
export const levels=[-2.8,0,3.15];
export const cameraBounds={left:-11.8,right:15.2,bottom:-3.35,top:9.1};
export function roomById(id){return rooms.find(r=>r.id===id)||rooms.find(r=>r.id==='living')}
export function actorPosition(room,i){return [room.x-room.w/2+.6+(i%7)*.78,room.y,1.66-Math.floor(i/7)*.65]}
