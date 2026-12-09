import {rooms,levels,cameraBounds,roomById,actorPosition} from './shelter-layout.js?v=0.4.3';
import {createMaterials,random} from './shelter-materials.js?v=0.4.3';
import {furnish} from './shelter-props.js?v=0.4.3';
import {upgradeFurniture} from './shelter-external.js?v=0.4.3';
import {dressShelter} from './shelter-details.js?v=0.4.3';
import {createAtmosphere,phaseLight} from './shelter-atmosphere.js?v=0.4.3';
import {createBackground} from './shelter-background.js?v=0.4.3';
import {buildLandscape} from './shelter-landscape.js?v=0.4.3';
import {addContactOcclusion} from './shelter-contact.js?v=0.4.3';
import {makeSurvivor} from './shelter-actors.js?v=0.4.3';
import {cameraFrame,clampPan,cameraPose,cameraPanDelta} from './shelter-camera.js?v=0.4.3';
import {modelSpecs,textureIds} from './asset-manifest.js?v=0.4.3';
export function createShelterScene(B,canvas,{status,rooms:roomButtons,getState,roomFor}){
 if(!B)throw Error('Babylon.js не загрузился');
 const engine=new B.Engine(canvas,true,{stencil:true}),scene=new B.Scene(engine);scene.useRightHandedSystem=true;
 const V=(x,y,z)=>new B.Vector3(x,y,z),C=(hex)=>B.Color3.FromHexString(hex);
 const camera=new B.FreeCamera('cutaway',V(2.1,5.25,30),scene);camera.mode=B.Camera.ORTHOGRAPHIC_CAMERA;camera.setTarget(V(2.1,2.75,0));scene.activeCamera=camera;
 let zoom=1,selected=null,pan=[2.1,2.75],drag=null,view='right';
 const cutawayMeshes=[];let cutShadow=null;
 function applyCutaway(){for(const item of cutawayMeshes){const {mesh,kind,x,z,depth}=item;let visible=true;if(kind==='side')visible=view==='front'||(view==='right'?x<0:x>0);if(kind==='partition')visible=view==='front';mesh.setEnabled(visible);if(cutShadow){if(visible)cutShadow.addShadowCaster(mesh);else cutShadow.removeShadowCaster(mesh)}if(kind==='roof'){mesh.scaling.z=view==='front'?1:.48;mesh.position.z=view==='front'?z:z-depth*.26;}}}
 function applyPose(){const pose=cameraPose(...pan,view);camera.position.set(...pose.position);camera.setTarget(V(...pose.target))}
 function setView(next){if(!['left','front','right'].includes(next))return;view=next;applyPose();applyCutaway();for(const b of document.querySelectorAll('[data-camera-view]'))b.setAttribute('aria-pressed',String(b.dataset.cameraView===view));resize()}
 function resize(){engine.resize();const bounds=cameraFrame(engine.getRenderWidth(),engine.getRenderHeight(),zoom);camera.orthoLeft=bounds.left;camera.orthoRight=bounds.right;camera.orthoTop=bounds.top;camera.orthoBottom=bounds.bottom}
 function setPan(x,y){pan=clampPan(x,y);applyPose()}
 function resetCamera(){zoom=1;setPan(2.1,2.75);resize()}
 window.addEventListener('resize',resize);applyPose();resize();
 for(const b of document.querySelectorAll('[data-camera-view]'))b.addEventListener('click',()=>setView(b.dataset.cameraView));
 canvas.addEventListener('wheel',e=>{e.preventDefault();zoom=Math.min(1.55,Math.max(.32,zoom*(e.deltaY>0?1.10:.91)));resize()},{passive:false});
 canvas.addEventListener('contextmenu',e=>e.preventDefault());
 canvas.addEventListener('pointerdown',e=>{if(e.button!==1&&e.button!==2)return;e.preventDefault();drag={x:e.clientX,y:e.clientY,pan:[...pan]};canvas.setPointerCapture?.(e.pointerId);canvas.classList.add('panning')});
 canvas.addEventListener('pointermove',e=>{if(!drag)return;const w=(camera.orthoRight-camera.orthoLeft)/Math.max(1,canvas.clientWidth),h=(camera.orthoTop-camera.orthoBottom)/Math.max(1,canvas.clientHeight);const [dx,dy]=cameraPanDelta((e.clientX-drag.x)*w,(e.clientY-drag.y)*h,view);setPan(drag.pan[0]+dx,drag.pan[1]+dy)});
 const endDrag=()=>{drag=null;canvas.classList.remove('panning')};canvas.addEventListener('pointerup',endDrag);canvas.addEventListener('pointercancel',endDrag);canvas.addEventListener('lostpointercapture',endDrag);
 document.getElementById('camera-reset')?.addEventListener('click',resetCamera);
 const assets={models:0,materials:0,instances:0,maps:0,errors:0};const stats=document.getElementById('render-stats');
 function showStats(){if(stats)stats.textContent='Модели '+assets.models+'/'+modelSpecs.length+' · материалы '+assets.materials+'/'+Object.keys(textureIds).length+' · '+Math.round(engine.getFps())+' FPS · фон '+background.loaded+'/5'+(assets.errors?' · резерв '+assets.errors:'')}
 const sky=new B.HemisphericLight('overcast',V(0,1,0),scene);sky.groundColor=C('#414448');sky.diffuse=C('#d6dbe0');
 const sun=new B.DirectionalLight('winter light',V(-.4,-1,-.7),scene);sun.position=V(8,15,12);sun.diffuse=C('#d9e0e6');
 const shadow=new B.ShadowGenerator(2048,sun);cutShadow=shadow;shadow.usePercentageCloserFiltering=true;shadow.filteringQuality=B.ShadowGenerator.QUALITY_MEDIUM;shadow.bias=.001;shadow.normalBias=.025;sun.autoCalcShadowZBounds=true;sun.shadowMinZ=1;sun.shadowMaxZ=55;
 const {m,flat,upgrade}=createMaterials(B,scene),cut=flat('cut masonry','#333b3d'),trim=flat('old paint','#696b59'),dark=flat('night background','#252d34'),windowDark=flat('window outdoors','#42515b');
 const lamps=[],bulbs=[];
 scene.fogMode=B.Scene.FOGMODE_LINEAR;scene.fogStart=36;scene.fogEnd=73;
 function box(id,x,y,z,w,h,d,mat,parent=null){const o=B.MeshBuilder.CreateBox(id,{width:w,height:h,depth:d},scene);if(parent)o.parent=parent;o.position=V(x,y,z);o.material=mat;
 // UVs in metres: wall and floor patterns remain the same size across different mesh dimensions.
 const p=o.getVerticesData(B.VertexBuffer.PositionKind),n=o.getVerticesData(B.VertexBuffer.NormalKind),uv=o.getVerticesData(B.VertexBuffer.UVKind);
 if(p&&n&&uv){for(let i=0;i<p.length/3;i++){const j=i*3,k=i*2,px=p[j]+x,py=p[j+1]+y,pz=p[j+2]+z;if(Math.abs(n[j+1])>.5){uv[k]=px/2;uv[k+1]=pz/2}else if(Math.abs(n[j])>.5){uv[k]=pz/2;uv[k+1]=py/2}else{uv[k]=px/2;uv[k+1]=py/2}}o.setVerticesData(B.VertexBuffer.UVKind,uv)}
 o.receiveShadows=true;shadow.addShadowCaster(o);
 const kind=['outside wall cut','exposed masonry edge','garage end wall','garage passage edge','garage passage header','garage passage rear'].includes(id)?'side':['partition edge','partition lintel'].includes(id)?'partition':['roof','snow cap','rafter','roof seam','garage roof','garage snow'].includes(id)?'roof':null;if(!parent&&kind)cutawayMeshes.push({mesh:o,kind,x,z,depth:d});return o}
 function cyl(id,x,y,z,diam,h,mat,parent=null){const o=B.MeshBuilder.CreateCylinder(id,{diameter:diam,height:h,tessellation:16},scene);if(parent)o.parent=parent;o.position=V(x,y,z);o.material=mat;o.receiveShadows=true;shadow.addShadowCaster(o);return o}
 function wall(x,y,w,h,mat,window=false){
  const z=-2.65;if(!window){box('rear wall',x,y+h/2,z,w,h,.28,mat);return}
  const ww=1.55,wh=1.20,wy=1.06,side=(w-ww)/2;
  for(const a of [-1,1])box('window side',x+a*(ww/2+side/2),y+h/2,z,side,h,.28,mat);
  box('window sill wall',x,y+wy/2,z,ww,wy,.28,mat);box('window lintel',x,y+(wy+wh+h)/2,z,ww,h-wy-wh,.28,mat);
  box('dark outside',x,y+wy+wh/2,z-.18,ww,wh,.06,windowDark);
  for(const a of [-1,1]){box('window jamb',x+a*(ww/2-.05),y+wy+wh/2,z+.15,.10,wh,.11,m.wood);box('window rail',x,y+wy+wh/2+a*(wh/2-.05),z+.15,ww,.10,.11,m.wood)}
  box('window mullion',x,y+wy+wh/2,z+.15,.07,wh,.10,m.wood);box('window sill',x,y+wy-.04,z+.21,ww+.2,.08,.42,m.concrete);
  for(let j=0;j<2;j++){const p=box('boarded window',x,y+wy+.30+j*.47,z+.24,ww+.22,.15,.07,m.wood);p.rotation.z=j?-.09:.07}
 }
 // Main house: basement, two inhabited floors, attic; separate garage volume.
 for(const y of levels){
  const h=y<0?2.65:2.95,mat=y<0?m.brick:m.plaster;
  for(const [x,w] of [[-5.2,6.4],[3.85,6.7]]){box('floor slab',x,y-.085,0,w+.18,.17,5.5,y<0?m.concrete:m.floor);wall(x,y,w,h,mat,y>=0);box('skirting',x,y+.12,-2.46,w,.16,.10,m.wood)}
  wall(-.75,y,2.5,h,mat,false);
  for(const x of [-8.5,7.3]){if(x>0&&y===0){box('garage passage rear',x,y+h/2,-1.55,.26,h,2.2,m.brick);box('garage passage header',x,y+2.67,.66,.26,.56,2.15,m.brick);box('garage passage edge',x,y+h/2,2.05,.26,h,.65,m.brick)}else box('outside wall cut',x,y+h/2,-.25,.26,h,5.1,m.brick);box('exposed masonry edge',x,y+h/2,2.31,.27,h,.08,cut)}
  for(const x of [-2, .5]){box('partition rear',x,y+h/2,-1.65,.19,h,1.9,mat);box('partition lintel',x,y+h-.28,.12,.19,.56,1.64,mat);box('partition edge',x,y+h/2,1.30,.19,h,.30,mat)}
  for(const x of [-5.2,3.85])box('exposed slab edge',x,y-.065,2.76,x<0?6.55:6.85,.19,.12,cut);
 }
 // Alternating stair flights, open stairwell, landing and handrails.
 for(let f=0;f<2;f++){const y=levels[f],rise=levels[f+1]-y,dir=f===0?1:-1;for(let i=0;i<14;i++){const x=-.75+dir*(-1.15+i*2.3/13);box('stair tread',x,y+(i+.5)*rise/14,.20,.25,.13,1.28,m.wood);if(i%3===0)box('stair baluster',x,y+(i+.5)*rise/14+.43,.88,.045,.82,.045,m.metal)}const hand=box('handrail',-.75,y+rise/2+.85,.89,Math.hypot(2.3,rise),.07,.08,m.wood);hand.rotation.z=dir*Math.atan2(rise,2.3);box('landing',-.75+dir*1.1,y+rise-.09,-1.02,.55,.18,1.4,m.floor)}
 box('attic floor',-.6,6.22,0,15.95,.18,5.5,m.floor);
 // Back gable follows the roof, with no rectangular wall protruding through the slopes.
 for(let i=0;i<24;i++){const x=-.6-7.75+(i+.5)*15.5/24,h=2.15*(1-Math.abs(x+.6)/8.05);box('gable masonry',x,6.3+h/2,-2.65,15.5/24+.014,h,.24,m.brick)}
 for(const x of [-2.9,1.65])box('attic timber support',x,6.95,-.8,.15,1.35,.17,m.wood);
 // Pitched roof slopes in the cutaway plane, with exposed timber and snow caps.
 for(const dir of [-1,1]){const run=8.05,rise=2.15,x=-.6+dir*run/2,y=6.36+rise/2,a=-dir*Math.atan2(rise,run);for(const [id,dy,th,mat] of [['roof',0,.20,m.roof],['snow cap',.15,.11,m.snow],['rafter',-.16,.12,m.wood]]){const o=box(id,x,y+dy,-.18,Math.hypot(run,rise),th,5.9,mat);o.rotation.z=a}}
 box('chimney',-6.95,7.4,-1.9,.65,2.65,.64,m.brick);box('chimney cap',-6.95,8.75,-1.9,.78,.12,.77,m.concrete);
 // Garage open front and independent lean-to roof.
 box('garage floor',10,-.1,0,5.3,.2,5.5,m.concrete);wall(10,0,5.3,2.95,m.concrete);box('garage end wall',12.7,1.45,-.45,.24,2.9,4.6,m.brick);
 const g=box('garage roof',10,3.12,-.1,5.7,.18,5.9,m.roof);g.rotation.z=-.09;const gs=box('garage snow',10,3.25,-.1,5.7,.11,5.9,m.snow);gs.rotation.z=-.09;
 for(let i=0;i<7;i++)box('garage shutter slat',10,2.75-i*.085,2.62,5.1,.065,.13,m.metal);
 // Earth cut and outdoor scene, not a featureless flat plane.
 const ground=B.MeshBuilder.CreateGround('snowy yard',{width:85,height:45},scene);ground.position.set(1,-.15,-8);ground.material=m.snow;ground.receiveShadows=true;
 // Ground is cut away across the entire visible basement: use two side wings and back terrain.
 ground.dispose();for(const [x,w,z,d] of [[-19,20,-7,22],[22,19,-7,22],[1.8,25,-13,20]])box('snow terrain',x,-.18,z,w,.16,d,m.snow);
 box('earth under house',1.9,-3.18,-.2,22,.54,6.2,m.concrete);
 const rand=random(55);
 const landscape=buildLandscape(B,scene,{m,flat});
 const background=createBackground(B,scene,engine,()=>landscape.hideDistant());
 for(let i=0;i<11;i++){const x=-22+i*1.25;if(x>-9&&x<14)continue;box('fence post',x,.48,-4.1,.13,1.25,.13,m.wood);box('fence slat',x,.52,-4.1,1.23,.12,.08,m.wood)}
 const objects=furnish(B,scene,{box,cyl,m,flat});
 dressShelter(B,scene,{box,cyl,m,flat,shadow,rooms});
 addContactOcclusion(B,scene,rooms);
 const atmosphere=createAtmosphere(B,scene,engine,camera,canvas);setView(view);
 for(const r of rooms.filter(r=>r.id!=='attic'&&r.id!=='garage')){const light=new B.PointLight('lamp '+r.id,V(r.x,r.y+2.25,-.65),scene);light.diffuse=C('#efb97a');light.range=5.1;light.intensity=.35;lamps.push(light);cyl('lamp stem',r.x,r.y+r.h-.18,-.65,.035,.3,m.metal);cyl('lamp shade',r.x,r.y+r.h-.37,-.65,.35,.13,trim);const bulb=flat('bulb '+r.id,'#d7c09d',0,.35);bulb.emissiveColor=C('#8c6841');bulbs.push(bulb);cyl('lamp diffuser',r.x,r.y+r.h-.455,-.65,.23,.055,bulb)}
 // Transparent picking planes sit in front of geometry and never cast shadows.
 const pickMaterial=new B.StandardMaterial('room hit area',scene);pickMaterial.alpha=0;pickMaterial.backFaceCulling=false;
 let outline=null;
 function choose(r){selected=r;outline?.dispose();const z=2.94,l=r.x-r.w/2,h=r.x+r.w/2;outline=B.MeshBuilder.CreateLines('room outline',{points:[V(l,r.y+.03,z),V(h,r.y+.03,z),V(h,r.y+r.h-.03,z),V(l,r.y+r.h-.03,z),V(l,r.y+.03,z)]},scene);outline.color=C('#e3bb79');outline.isPickable=false;status.textContent=r.name+(r.id==='garage'||r.id==='attic'?' · пока визуальная зона':'');for(const b of roomButtons.children)b.classList.toggle('active',b.dataset.room===r.id)}
 roomButtons.replaceChildren();
 for(const r of rooms){const b=document.createElement('button');b.textContent=r.name;b.dataset.room=r.id;b.onclick=()=>choose(r);roomButtons.append(b);const hit=B.MeshBuilder.CreatePlane('hit '+r.id,{width:r.w,height:r.h},scene);hit.position=V(r.x,r.y+r.h/2,2.91);hit.material=pickMaterial;hit.metadata={room:r.id}}
 scene.onPointerObservable.add(pi=>{if(pi.type!==B.PointerEventTypes.POINTERPICK||pi.event?.button!==0)return;const actual=scene.pick(scene.pointerX,scene.pointerY,m=>m.isPickable&&m.isEnabled()&&!m.metadata?.room&&m.name!=='room outline');const p=actual?.pickedPoint;const r=p&&rooms.find(r=>Math.abs(p.x-r.x)<r.w/2&&p.y>=r.y-.10&&p.y<=r.y+r.h&&Math.abs(p.z)<=2.8);if(r){choose(r);return}const mesh=pi.pickInfo?.pickedMesh;if(mesh?.metadata?.room)choose(roomById(mesh.metadata.room))});
 const actors=getState().people.map((p,i)=>makeSurvivor(B,scene,shadow,flat,m,i,p.name));
 function applyQuality(q){atmosphere.setQuality(q);shadow.filteringQuality=q==='high'?B.ShadowGenerator.QUALITY_HIGH:q==='low'?B.ShadowGenerator.QUALITY_LOW:B.ShadowGenerator.QUALITY_MEDIUM;resize()}
 const quality=document.getElementById('graphics-quality');if(quality){let pref='normal';try{pref=localStorage.getItem('nosa-graphics')||pref}catch{}quality.value=['low','normal','high'].includes(pref)?pref:'normal';applyQuality(quality.value);quality.onchange=()=>{applyQuality(quality.value);try{localStorage.setItem('nosa-graphics',quality.value)}catch{}}}
 function update(){const s=getState(),night=s.phase===2,L=phaseLight(s.phase);sky.intensity=L.sky;sun.intensity=L.sun;scene.clearColor=new B.Color4(...L.color);scene.fogColor=new B.Color3(...L.color.slice(0,3));sun.diffuse=C(night?'#8eaad1':s.phase===1?'#e1c4a4':'#d9e0e6');sky.diffuse=C(night?'#91a7cd':'#d6dbe0');for(const l of lamps)l.intensity=L.room;for(const bulb of bulbs)bulb.emissiveColor=C('#eeb77b').scale(night?1.2:.32);atmosphere.update(s.phase);background.update(s.phase);const count={};s.people.forEach((p,i)=>{const r=roomById(roomFor[p.task]||'living'),k=count[r.id]||0;count[r.id]=k+1;actors[i].root.position=V(...actorPosition(r,k));actors[i].root.setEnabled(p.health>0)});if(selected)status.textContent=selected.name;else status.textContent='Убежище · 8 зон · '+(night?'ночь':'день')}
 let time=0,lastStats=0;update();engine.runRenderLoop(()=>{const dt=Math.min(.05,engine.getDeltaTime()/1000);time+=dt;const s=getState();actors.forEach((a,i)=>{if(s.people[i]?.health>0)a.animate(time,s.people[i].task)});background.frame([pan[0]+(view==='left'?-2:view==='right'?2:0),pan[1]],zoom);scene.render();atmosphere.frame(dt);if(time-lastStats>.5){lastStats=time;showStats()}});upgrade((id,ok,count)=>{if(ok)assets.materials++;else assets.errors++;assets.maps+=count;showStats()}).catch(console.warn);upgradeFurniture(B,scene,shadow,(id,ok,count)=>{if(ok){assets.models++;assets.instances+=count}else assets.errors++;showStats()}).catch(console.warn);
 return {update,scene,objects};
}
