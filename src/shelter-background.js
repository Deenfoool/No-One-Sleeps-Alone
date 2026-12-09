// Ready-made 1920x1080 CC0 parallax layers, bundled locally.
export const backgroundPaths=[1,2,3,4,5].map(i=>'./assets/backgrounds/snow-mountains/'+i+'.png');
export const parallaxDepth=[.04,.18,.38,.68,1];
export function backgroundUV(viewAspect,imageAspect,panX,panY,zoom,depth){
 const a=Math.max(.01,viewAspect),b=Math.max(.01,imageAspect),clamp=(n,l,h)=>Math.max(l,Math.min(h,n));
 const crop=clamp(.83+(zoom-1)*.075,.73,.89),uScale=Math.min(1,a/b)*crop,vScale=Math.min(1,b/a)*crop;
 return {uScale,vScale,uOffset:clamp((1-uScale)/2+(panX-2.1)*depth*.011,0,1-uScale),vOffset:clamp((1-vScale)/2+(panY-2.75)*depth*.009,0,1-vScale)};
}

export function createBackground(B,scene,engine,onReady=()=>{}){
 if(!B.Layer)return {frame(){},update(){},get loaded(){return 0}};
 const layers=[];let phase=0,loaded=0,active=false,lastKey='';
 const colors=[[.76,.83,.88],[.58,.65,.76],[.24,.34,.51]];
 try{
  for(const [i,path] of backgroundPaths.entries()){
   const layer=new B.Layer('winter parallax '+(i+1),path,scene,true);
   layer.isEnabled=false;layer.alphaBlendingMode=B.Engine.ALPHA_COMBINE;
   layer.texture.wrapU=layer.texture.wrapV=B.Texture.CLAMP_ADDRESSMODE;
   layer.texture.hasAlpha=i>0;
   layers.push(layer);
  }
 }catch(e){for(const layer of layers)layer.dispose();console.warn('Parallax unavailable',e);return {frame(){},update(){},get loaded(){return 0}}}
 function update(p){phase=p;lastKey=''}
 function frame(pan,zoom){
  if(!active){loaded=layers.filter(l=>l.texture?.isReady()).length;if(loaded!==layers.length)return;active=true;for(const l of layers)l.isEnabled=true;onReady()}
  const w=engine.getRenderWidth(),h=engine.getRenderHeight();if(!w||!h)return;
  const key=[w,h,pan[0],pan[1],zoom,phase].join('/');if(key===lastKey)return;lastKey=key;
  const tint=colors[phase]||colors[0];
  for(let i=0;i<layers.length;i++){
   const l=layers[i],t=l.texture,size=t.getSize(),uv=backgroundUV(w/h,size.width/size.height,pan[0],pan[1],zoom,parallaxDepth[i]);
   t.uScale=uv.uScale;t.vScale=uv.vScale;t.uOffset=uv.uOffset;t.vOffset=uv.vOffset;
   l.color=new B.Color4(...tint,1);
  }
 }
 return {frame,update,get loaded(){return loaded}};
}
