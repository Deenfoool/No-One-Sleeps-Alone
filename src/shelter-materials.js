// Original, deterministic canvas textures; no network needed for the base scene.
import {textureIds,texturePaths} from './asset-manifest.js?v=0.4.1';
export const specs={
 plaster:{color:'#8a8b7b',kind:'plaster',asset:'painted_plaster_wall',rough:.94},
 brick:{color:'#825d50',kind:'brick',asset:'wall_bricks_plaster',rough:.96},
 concrete:{color:'#777c7d',kind:'concrete',asset:'concrete_floor_01',rough:.94},
 floor:{color:'#75634c',kind:'wood',asset:'old_wood_floor',rough:.85},
 wood:{color:'#795d41',kind:'wood',rough:.86},
 roof:{color:'#555c60',kind:'metal',rough:.8,metal:.45},
 metal:{color:'#505857',kind:'metal',asset:'rusty_metal_02',rough:.77,metal:.4},
 cloth:{color:'#72776a',kind:'cloth',rough:1},
 snow:{color:'#b8c2c7',kind:'snow',asset:'snow_floor',rough:.95},
 tile:{color:'#777d76',kind:'tile',rough:.85},
 rubber:{color:'#252a2b',kind:'rubber',rough:1}
};
export function random(seed=1234){return ()=>{seed=(Math.imul(seed,1664525)+1013904223)>>>0;return seed/4294967296}}
export function createMaterials(B,scene){
 const result={},pending=[];
 for(const [id,s] of Object.entries(specs)){
  const tex=new B.DynamicTexture('local-'+id,{width:512,height:512},scene,true),c=tex.getContext(),r=random(913+id.length*23);
  c.fillStyle=s.color;c.fillRect(0,0,512,512);
  for(let i=0;i<3800;i++){const a=r()*.15;c.fillStyle=r()<.5?'rgba(15,18,17,'+a+')':'rgba(220,215,196,'+a+')';const w=2+r()*22;c.fillRect(r()*512,r()*512,w,2+r()*18)}
  if(s.kind==='wood'){for(let y=0;y<512;y+=64){c.fillStyle='rgba(15,12,10,.75)';c.fillRect(0,y,512,2);c.fillRect((y*3)%400,y,2,64);for(let i=0;i<45;i++){c.strokeStyle='rgba(28,20,12,.18)';c.beginPath();const yy=y+r()*62;c.moveTo(0,yy);c.bezierCurveTo(150,yy+r()*8,300,yy-r()*7,512,yy);c.stroke()}}}
  if(s.kind==='brick'){for(let y=0;y<512;y+=64){c.fillStyle='#504c43';c.fillRect(0,y,512,5);for(let x=-(y%128);x<512;x+=128)c.fillRect(x,y,5,64)}}
  if(s.kind==='tile'){c.strokeStyle='#444b47';c.lineWidth=3;for(let i=0;i<512;i+=64){c.beginPath();c.moveTo(i,0);c.lineTo(i,512);c.moveTo(0,i);c.lineTo(512,i);c.stroke()}}
  if(['plaster','concrete','metal'].includes(s.kind)){for(let i=0;i<32;i++){const x=r()*512,y=r()*512,rr=12+r()*60;const g=c.createRadialGradient(x,y,0,x,y,rr);g.addColorStop(0,s.kind==='metal'?'rgba(94,43,22,.55)':'rgba(37,34,29,.28)');g.addColorStop(1,'rgba(30,30,30,0)');c.fillStyle=g;c.fillRect(x-rr,y-rr,rr*2,rr*2)}for(let i=0;i<14;i++){c.strokeStyle='rgba(25,27,25,.33)';c.lineWidth=.5+r();c.beginPath();let x=r()*512,y=r()*512;c.moveTo(x,y);for(let j=0;j<5;j++){x+=r()*18-9;y+=r()*24;c.lineTo(x,y)}c.stroke()}}
  if(s.kind==='cloth'){c.fillStyle='rgba(15,15,12,.12)';for(let i=0;i<512;i+=4){c.fillRect(i,0,1,512);c.fillRect(0,i,512,1)}}
  // Fine surface grain and physically interpretable tangent-space normal map.
  const pixels=c.getImageData(0,0,512,512),d=pixels.data;
  for(let i=0;i<d.length;i+=4){const noise=(r()-.5)*(s.kind==='snow'?15:29);for(let j=0;j<3;j++)d[i+j]=Math.max(0,Math.min(255,d[i+j]+noise))}
  c.putImageData(pixels,0,0);
  const relief=new B.DynamicTexture('relief-'+id,{width:512,height:512},scene,true),rc=relief.getContext(),normal=rc.createImageData(512,512),nd=normal.data;
  const height=(x,y)=>{const a=((y+512)%512*512+(x+512)%512)*4;return (d[a]*.3+d[a+1]*.59+d[a+2]*.11)/255};
  for(let y=0;y<512;y++)for(let x=0;x<512;x++){const i=(y*512+x)*4,dx=(height(x-1,y)-height(x+1,y))*2,dy=(height(x,y-1)-height(x,y+1))*2,len=Math.hypot(dx,dy,1);nd[i]=128+127*dx/len;nd[i+1]=128+127*dy/len;nd[i+2]=128+127/len;nd[i+3]=255}
  rc.putImageData(normal,0,0);relief.update(false);relief.gammaSpace=false;relief.level=s.kind==='cloth'?.2:.48;relief.wrapU=relief.wrapV=B.Texture.WRAP_ADDRESSMODE;
  tex.update();tex.wrapU=tex.wrapV=B.Texture.WRAP_ADDRESSMODE;
  const m=new B.PBRMaterial(id,scene);m.albedoTexture=tex;m.bumpTexture=relief;m.roughness=s.rough;m.metallic=s.metal||0;m.environmentIntensity=.45;m.maxSimultaneousLights=8;result[id]=m;
  if(textureIds[id])pending.push({id,local:tex,relief,material:m})
 }
 const flat=(id,hex,metallic=0,roughness=.85)=>{const m=new B.PBRMaterial(id,scene);m.albedoColor=B.Color3.FromHexString(hex);m.metallic=metallic;m.roughness=roughness;m.maxSimultaneousLights=8;return m};
 // Local and remote replacements are independent; failed requests never remove the fallback.
 async function load(urls,linear=false){for(const url of urls){const t=await new Promise(resolve=>{let tex;tex=new B.Texture(url,scene,false,true,B.Texture.TRILINEAR_SAMPLINGMODE,()=>resolve(tex),()=>{tex?.dispose();resolve(null)});tex.gammaSpace=!linear});if(t){t.wrapU=t.wrapV=B.Texture.WRAP_ADDRESSMODE;t.anisotropicFilteringLevel=8;return t}}return null}
 async function upgrade(onResult=()=>{}){for(const {id,local,relief,material} of pending){const asset=textureIds[id];const [color,normal,arm]=await Promise.all([load(texturePaths(asset,'diff')),load(texturePaths(asset,'nor_gl'),true),load(texturePaths(asset,'arm'),true)]);if(color){material.albedoTexture=color;local.dispose()}if(normal){normal.level=id==='snow'?.32:.60;material.bumpTexture=normal;relief.dispose()}if(arm){material.metallicTexture=arm;material.useAmbientOcclusionFromMetallicTextureRed=true;material.useRoughnessFromMetallicTextureGreen=true;material.useRoughnessFromMetallicTextureAlpha=false;material.useMetallnessFromMetallicTextureBlue=true;material.roughness=1;material.metallic=1}onResult(id,!!color,[color,normal,arm].filter(Boolean).length)}}
 return {m:result,flat,upgrade};
}
