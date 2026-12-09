import {random} from './shelter-materials.js';
export function dressShelter(B,scene,{box,cyl,m,flat,shadow,rooms}){
 const r=random(841),black=flat('soot iron','#282a28',.1),paper=flat('cardboard','#8b795f'),red=flat('oxide','#683c30'),olive=flat('old olive paint','#545b45'),white=flat('dusty porcelain','#b1aca0'),cloth=flat('old curtain','#7d7462'),glass=flat('cold glass','#435662',.12,.35);
 const V=(x,y,z)=>new B.Vector3(x,y,z);
 function decal(name,x,y,z,w,h,kind){
  const t=new B.DynamicTexture(name,{width:128,height:128},scene,false),c=t.getContext();c.clearRect(0,0,128,128);
  if(kind==='damp'||kind==='soot'){for(let i=0;i<22;i++){const px=r()*128,py=r()*128,rr=9+r()*34,g=c.createRadialGradient(px,py,0,px,py,rr);g.addColorStop(0,kind==='soot'?'rgba(26,22,18,.20)':'rgba(48,53,37,.22)');g.addColorStop(1,'rgba(40,40,30,0)');c.fillStyle=g;c.fillRect(px-rr,py-rr,rr*2,rr*2)}}
  else {for(let i=0;i<9;i++){c.strokeStyle='rgba(35,33,29,.55)';c.lineWidth=.6+r()*1.1;c.beginPath();let px=64+r()*22-11,py=5+r()*40;c.moveTo(px,py);for(let k=0;k<8;k++){px+=r()*20-10;py+=r()*12;c.lineTo(px,py)}c.stroke()}}
  t.hasAlpha=true;t.update();const mat=new B.StandardMaterial(name,scene);mat.diffuseTexture=t;mat.useAlphaFromDiffuseTexture=true;mat.backFaceCulling=false;mat.specularColor=B.Color3.Black();mat.maxSimultaneousLights=8;const mesh=B.MeshBuilder.CreatePlane(name,{width:w,height:h},scene);mesh.position=V(x,y,z);mesh.material=mat;mesh.isPickable=false;
 }
 for(const room of rooms.filter(a=>a.id!=='garage'&&a.id!=='attic')){
  const {x,y,w}=room;decal('damp '+room.id,x-w*.25,y+.53,-2.496,w*.42,1.05,'damp');decal('cracks '+room.id,x+w*.35,y+1.9,-2.492,1.3,1.5,'crack');
  for(const a of [-1,1])box('window curtain',x+a*.93,y+1.70,-2.26,.33,1.52,.07,cloth);
  for(let i=0;i<7;i++){const xx=x-w*.44+r()*w*.88,zz=-2.2+r()*.4;const b=box('floor debris',xx,y+.025,zz,.07+r()*.18,.04,.06+r()*.15,i%3?paper:m.concrete);b.rotation.y=r()*6.28}
 }
 decal('stove soot',-7.25,1.75,-2.48,1.8,2.2,'soot');
 // Lived-in kitchen: tiled backsplash, sink, cabinets, utensils, bottles, drying cloth.
 for(let i=0;i<5;i++)box('kitchen backsplash',-7.7+i*.46,1.15,-2.47,.45,.54,.04,m.tile);
 box('base cabinet',-7.38,.43,-.65,.85,.83,.58,m.wood);box('sink rim',-7.38,.88,-.65,.88,.08,.61,white);box('sink basin',-7.38,.93,-.65,.54,.025,.36,black);
 cyl('faucet',-7.38,1.06,-.88,.045,.30,m.metal);box('faucet spout',-7.38,1.20,-.77,.05,.05,.24,m.metal);
 for(let i=0;i<4;i++){const p=box('split firewood',-6.75+(i%2)*.24,.10+Math.floor(i/2)*.16,-.05,.42,.14,.18,m.wood);p.rotation.y=.3+i*.16}
 // Basement: visible plumbing, wiring, sacks, supplies.
 for(const y of [-2.4,-1.95]){const p=cyl('water pipe',-5.0,y,-2.39,.075,6.1,m.metal);p.rotation.z=Math.PI/2}
 for(let i=0;i<5;i++){const b=B.MeshBuilder.CreateSphere('supply sack',{diameter:1,segments:12},scene);b.position=V(-7.65+i*.37,-2.52,-.65);b.scaling.set(.37,.56,.47);b.material=m.cloth;b.receiveShadows=true;shadow.addShadowCaster(b)}
 for(let i=0;i<5;i++)box('storage carton',-4.1+(i%3)*.40,-2.58+Math.floor(i/3)*.32,.22,.38,.32,.40,paper);
 // Workshop: drawers, vise hardware, oil cans and hanging cable.
 for(let i=0;i<4;i++){box('steel drawer',1.45,-2.59+i*.27,-1.8,.72,.24,.53,red);box('drawer handle',1.45,-2.59+i*.27,-1.51,.22,.055,.05,m.metal)}
 const cable=B.MeshBuilder.CreateTorus('rolled cable',{diameter:.48,thickness:.035,tessellation:24},scene);cable.rotation.x=Math.PI/2;cable.position=V(6.6,-1.05,-2.36);cable.material=black;
 // Living room: rug, books, old radiator, wall clock.
 box('worn rug',3.65,.013,.35,2.9,.024,1.5,m.cloth);for(let i=0;i<9;i++)box('radiator fin',5.38+i*.12,.43,-2.18,.09,.69,.20,white);
 const clock=cyl('clock',2.2,2.2,-2.42,.39,.07,white);clock.rotation.x=Math.PI/2;box('clock hand',2.2,2.24,-2.37,.024,.15,.018,black).rotation.z=.62;
 // Bedrooms: pillows and folds on existing beds, storage, hanging coat.
 for(const x of [-7,-5.4])for(let i=0;i<4;i++){const b=box('blanket fold',x,3.75,-.6-i*.25,.87,.026,.10,m.cloth);b.rotation.y=(r()-.5)*.12}
 box('wardrobe',-3.15,4.10,-1.65,.79,1.9,.6,m.wood);box('wardrobe seam',-3.15,4.1,-1.33,.025,1.83,.022,black);
 // Clinic and radio: cabinet, bottles, chart and cable.
 box('medicine cabinet',1.22,5.1,-2.25,.78,.85,.30,white);for(let i=0;i<3;i++)box('medicine carton',1.0+i*.20,4.85,-2.07,.15,.22,.08,paper);
 box('notice board',5.65,5.25,-2.45,1.3,.73,.06,m.wood);for(let i=0;i<4;i++)box('paper notice',5.22+i*.28,5.25,-2.40,.22,.32,.018,white).rotation.z=(r()-.5)*.16;
 // Exterior: foundation courses, corrugated roof seams, gutters, chimney flashing.
 for(let i=0;i<14;i++){const x=-8.05+i*1.14;box('foundation blocks',x,-.32,2.72,1.06,.38,.16,m.concrete)}
 for(const dir of [-1,1])for(let i=0;i<8;i++){const x=-.6+dir*(.55+i*1.03),y=8.51-Math.abs(x+.6)*2.15/8.05;const seam=box('roof seam',x,y+.10,-.18,.037,.06,5.88,m.metal);seam.rotation.z=-dir*Math.atan2(2.15,8.05)}
 for(const x of [-8.7,7.48]){const pipe=cyl('gutter downspout',x,3.15,-2.45,.11,6.30,m.metal);pipe.isPickable=false}
 // Entrance and garage: jambs and working-sized passage in the right-hand volume.
 box('garage door guide',7.48,1.40,2.59,.10,2.80,.14,m.metal);box('garage door guide',12.52,1.40,2.59,.10,2.80,.14,m.metal);
 for(let i=0;i<4;i++){const tire=B.MeshBuilder.CreateTorus('spare tire',{diameter:.60,thickness:.16,tessellation:20},scene);tire.rotation.x=Math.PI/2;tire.position=V(12.12,.16+i*.18,-1.42);tire.material=m.rubber;shadow.addShadowCaster(tire)}
 // Irregular snow banks, not perfect cubes.
 for(let i=0;i<16;i++){const x=i<8?-9.2-r()*2:13.0+r()*2,z=-2.4+r()*4;const s=B.MeshBuilder.CreateSphere('snow drift',{diameter:1,segments:10},scene);s.position=V(x,-.10,z);s.scaling.set(1+r()*1.7,.22+r()*.22,.8+r()*1.3);s.material=m.snow;s.receiveShadows=true;s.isPickable=false}
}
