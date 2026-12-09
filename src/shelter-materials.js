// Original, deterministic canvas textures; no network needed for the base scene.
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
  tex.update();tex.wrapU=tex.wrapV=B.Texture.WRAP_ADDRESSMODE;
  const m=new B.PBRMaterial(id,scene);m.albedoTexture=tex;m.roughness=s.rough;m.metallic=s.metal||0;m.environmentIntensity=.45;m.maxSimultaneousLights=8;result[id]=m;
  if(s.asset){pending.push({id,s,local:tex,material:m})}
 }
 const flat=(id,hex,metallic=0,roughness=.85)=>{const m=new B.PBRMaterial(id,scene);m.albedoColor=B.Color3.FromHexString(hex);m.metallic=metallic;m.roughness=roughness;m.maxSimultaneousLights=8;return m};
 // Use CDN maps only after successful download. The generated originals remain available if CORS/network fails.
 const base='https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/';
 function upgrade(){for(const {s,local,material} of pending){const root=base+s.asset+'/'+s.asset+'_';let color; color=new B.Texture(root+'diff_1k.jpg',scene,false,true,B.Texture.TRILINEAR_SAMPLINGMODE,()=>{color.wrapU=color.wrapV=B.Texture.WRAP_ADDRESSMODE;material.albedoTexture=color;local.dispose();let normal;normal=new B.Texture(root+'nor_gl_1k.jpg',scene,false,true,B.Texture.TRILINEAR_SAMPLINGMODE,()=>{normal.level=.65;material.bumpTexture=normal},()=>normal?.dispose());let arm;arm=new B.Texture(root+'arm_1k.jpg',scene,false,true,B.Texture.TRILINEAR_SAMPLINGMODE,()=>{material.metallicTexture=arm;material.useAmbientOcclusionFromMetallicTextureRed=true;material.useRoughnessFromMetallicTextureGreen=true;material.useRoughnessFromMetallicTextureAlpha=false;material.useMetallnessFromMetallicTextureBlue=true;material.roughness=1;material.metallic=1},()=>arm?.dispose());},()=>color?.dispose());}}
 return {m:result,flat,upgrade};
}
