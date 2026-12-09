import {random} from './shelter-materials.js';
export function phaseLight(phase){return [{sky:.88,sun:1.55,room:.42,color:[.22,.28,.34,1]},{sky:.68,sun:1.18,room:.57,color:[.18,.23,.29,1]},{sky:.24,sun:.22,room:1.25,color:[.035,.053,.085,1]}][phase]||{sky:.68,sun:1.18,room:.57,color:[.18,.23,.29,1]}}
export function createAtmosphere(B,scene,engine,camera,canvas){
 const r=random(774),snow=[],smoke=[];let elapsed=0,phase=0,quality='normal',pipeline=null;
 const overlay=document.createElement('canvas');overlay.className='weather-overlay';overlay.setAttribute('aria-hidden','true');canvas.parentElement.append(overlay);const c=overlay.getContext('2d');
 for(let i=0;i<220;i++)snow.push({x:r(),y:r(),s:.5+r()*1.65,v:.025+r()*.11,alpha:.14+r()*.5});
 for(let i=0;i<22;i++)smoke.push({life:r(),drift:r()-.5});
 function setup(){try{if(!B.DefaultRenderingPipeline)return;pipeline=new B.DefaultRenderingPipeline('film',true,scene,[camera]);pipeline.fxaaEnabled=true;pipeline.samples=2;pipeline.bloomEnabled=true;pipeline.bloomThreshold=.88;pipeline.bloomWeight=.13;pipeline.bloomKernel=32;const cfg=scene.imageProcessingConfiguration;cfg.toneMappingEnabled=true;cfg.toneMappingType=B.ImageProcessingConfiguration.TONEMAPPING_ACES;cfg.exposure=1.12;cfg.contrast=1.15}catch(e){console.warn('Optional film pipeline unavailable',e);pipeline?.dispose();pipeline=null}}
 setup();
 function setQuality(q){quality=q;if(pipeline){pipeline.bloomEnabled=q!=='low';pipeline.samples=q==='high'?4:q==='normal'?2:1}engine.setHardwareScalingLevel(q==='low'?1.5:q==='high'?1:Math.max(1,window.devicePixelRatio/1.5))}
 function update(p){phase=p}
 function frame(dt){if(!c)return;elapsed+=dt;const w=canvas.clientWidth,h=canvas.clientHeight;if(!w||!h)return;if(overlay.width!==w||overlay.height!==h){overlay.width=w;overlay.height=h}c.clearRect(0,0,w,h);
 const n=quality==='low'?70:quality==='high'?220:140;for(let i=0;i<n;i++){const a=snow[i];a.y=(a.y+a.v*dt)%1;a.x=(a.x+(.021+Math.sin(elapsed*.9+i)*.008)*dt+1)%1;c.fillStyle='rgba(218,231,242,'+(a.alpha*(phase===2?.65:1))+')';c.beginPath();c.ellipse(a.x*w,a.y*h,a.s,a.s*.74,0,0,Math.PI*2);c.fill()}
 // Project the chimney into the same viewport as the 3D camera; smoke follows zoom.
 if(B.Vector3.Project){const v=B.Vector3.Project(new B.Vector3(-6.95,8.85,-1.9),B.Matrix.Identity(),scene.getTransformMatrix(),camera.viewport.toGlobal(engine.getRenderWidth(),engine.getRenderHeight()));if(Number.isFinite(v.x)&&Number.isFinite(v.y)){const px=v.x*w/engine.getRenderWidth(),py=v.y*h/engine.getRenderHeight();for(const a of smoke){a.life=(a.life+dt*.19)%1;const x=px+a.life*55+a.drift*a.life*22,y=py-a.life*72,rr=3+a.life*16,g=c.createRadialGradient(x,y,0,x,y,rr);g.addColorStop(0,'rgba(149,156,159,'+(.11*(1-a.life))+')');g.addColorStop(1,'rgba(149,156,159,0)');c.fillStyle=g;c.fillRect(x-rr,y-rr,rr*2,rr*2)}}}
 }
 return {update,frame,setQuality};
}
