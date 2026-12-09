import {random} from './shelter-materials.js?v=0.4.1';
export function phaseLight(phase){return [{sky:.78,sun:1.55,room:.38,color:[.28,.34,.40,1]},{sky:.60,sun:1.12,room:.66,color:[.21,.25,.32,1]},{sky:.22,sun:.26,room:1.30,color:[.045,.065,.105,1]}][phase]||{sky:.60,sun:1.12,room:.66,color:[.21,.25,.32,1]}}
export function createAtmosphere(B,scene,engine,camera,canvas){
 const r=random(774),snow=[],smoke=[];let elapsed=0,phase=0,quality='normal',pipeline=null;
 const overlay=document.createElement('canvas');overlay.className='weather-overlay';overlay.setAttribute('aria-hidden','true');canvas.parentElement.append(overlay);const c=overlay.getContext('2d');
 for(let i=0;i<260;i++)snow.push({x:r(),y:r(),s:.45+r()*1.75,v:.025+r()*.115,alpha:.14+r()*.5});
 for(let i=0;i<24;i++)smoke.push({life:r(),drift:r()-.5});
 function setup(){try{if(!B.DefaultRenderingPipeline)return;pipeline=new B.DefaultRenderingPipeline('film',true,scene,[camera]);pipeline.fxaaEnabled=true;pipeline.samples=2;pipeline.bloomEnabled=true;pipeline.bloomThreshold=.83;pipeline.bloomWeight=.18;pipeline.bloomKernel=48;const cfg=scene.imageProcessingConfiguration;cfg.toneMappingEnabled=true;cfg.toneMappingType=B.ImageProcessingConfiguration.TONEMAPPING_ACES;cfg.exposure=1.10;cfg.contrast=1.12}catch(e){console.warn('Optional film pipeline unavailable',e);pipeline?.dispose();pipeline=null}}
 setup();
 function setQuality(q){quality=q;if(pipeline){pipeline.bloomEnabled=q!=='low';pipeline.samples=q==='high'?4:q==='normal'?2:1}engine.setHardwareScalingLevel(q==='low'?1.5:q==='high'?1:Math.max(1,window.devicePixelRatio/1.5))}
 function update(p){phase=p}
 function frame(dt){if(!c)return;elapsed+=dt;const w=canvas.clientWidth,h=canvas.clientHeight;if(!w||!h)return;
 const dpr=quality==='low'?1:Math.min(2,window.devicePixelRatio||1),pw=Math.round(w*dpr),ph=Math.round(h*dpr);if(overlay.width!==pw||overlay.height!==ph){overlay.width=pw;overlay.height=ph}c.setTransform(pw/w,0,0,ph/h,0,0);c.clearRect(0,0,w,h);
 const n=quality==='low'?65:quality==='high'?260:160,wind=.029+Math.sin(elapsed*.44)*.016;
 for(let i=0;i<n;i++){const a=snow[i];a.y=(a.y+a.v*dt)%1;a.x=(a.x+(wind+Math.sin(elapsed*.9+i)*.008)*dt+1)%1;c.fillStyle='rgba(218,231,242,'+(a.alpha*(phase===2?.62:1))+')';c.beginPath();c.ellipse(a.x*w,a.y*h,a.s,a.s*.74,0,0,Math.PI*2);c.fill()}
 if(!B.Vector3.Project)return;
 const rw=engine.getRenderWidth(),rh=engine.getRenderHeight();if(!rw||!rh)return;
 const viewport=camera.viewport.toGlobal(rw,rh),world=B.Matrix.Identity(),matrix=scene.getTransformMatrix();
 function project(x,y,z){const v=B.Vector3.Project(new B.Vector3(x,y,z),world,matrix,viewport);return [v.x*w/rw,v.y*h/rh]}
 // Clip the screen-space snowfall against the open face of the building.
 const outline=[[-8.75,-3.12],[-8.75,6.35],[-.6,8.63],[7.55,6.35],[7.55,3.55],[12.85,3.15],[12.85,-.16],[7.55,-.16],[7.55,-3.12]].map(([x,y])=>project(x,y,2.95));
 if(outline.every(p=>p.every(Number.isFinite))){c.save();c.globalCompositeOperation='destination-out';c.fillStyle='rgba(0,0,0,.94)';c.beginPath();outline.forEach(([x,y],i)=>i?c.lineTo(x,y):c.moveTo(x,y));c.closePath();c.fill();c.restore()}
 // Chimney smoke follows pan/zoom and uses world-space drift instead of pixel offsets.
 for(const a of smoke){a.life=(a.life+dt*.16)%1;const l=a.life,[x,y]=project(-6.95+l*(2.3+a.drift*.8),8.85+l*2.7,-1.9);const [sx]=project(-6.95+1,8.85,-1.9),[ox]=project(-6.95,8.85,-1.9),rr=Math.max(1,Math.abs(sx-ox)*(.11+l*.68));if(!Number.isFinite(x+y+rr))continue;const g=c.createRadialGradient(x,y,0,x,y,rr);g.addColorStop(0,'rgba(166,173,179,'+(.14*(1-l))+')');g.addColorStop(1,'rgba(166,173,179,0)');c.fillStyle=g;c.fillRect(x-rr,y-rr,rr*2,rr*2)}
 }
 return {update,frame,setQuality};
}
