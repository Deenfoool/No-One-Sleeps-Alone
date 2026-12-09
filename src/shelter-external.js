import {modelSpecs,modelPaths,splitPath} from './asset-manifest.js?v=0.4.3';
export {modelSpecs};
export function fitModel(min,max,target,limit){
 const extent=max.map((n,i)=>n-min[i]);
 if(extent.some(n=>!Number.isFinite(n)||n<=0))throw Error('Invalid bounds');
 const scale=Math.min(...limit.map((v,i)=>v/extent[i]));
 if(!Number.isFinite(scale)||scale<=0||scale>1000)throw Error('Invalid scale');
 return {scale,position:[target[0]-(min[0]+max[0])*scale/2,target[1]-min[1]*scale,target[2]-(min[2]+max[2])*scale/2]};
}
function removeFallback(shadow,old,preserve=[]){
 const names=new Set(preserve);
 for(const mesh of old.getChildMeshes()){if(names.has(mesh.name))continue;shadow.removeShadowCaster(mesh);mesh.setEnabled(false)}
 if(!preserve.length)old.setEnabled(false);
}
export async function upgradeFurniture(B,scene,shadow,onResult=()=>{}){
 // Preserve a stable scene even if a single binary is corrupt or WebGL rejects it.
 for(const spec of modelSpecs){
  let container,wrapper;const placed=[];
  try{
   const [folder,name]=splitPath(modelPaths(spec.id)[0]);
   container=await B.SceneLoader.LoadAssetContainerAsync(folder,name,scene);
   if(!container.meshes.some(m=>m.getTotalVertices()>0))throw Error('Empty model');
   const old=spec.fallback?scene.transformNodes.filter(n=>n.name===spec.fallback&&n.isEnabled()):[];
   const targets=spec.fallback?(spec.all?old:old.slice(0,1)).map(n=>({old:n,point:n.getAbsolutePosition().asArray()})):[{point:spec.position}];
   if(!targets.length||targets.some(t=>!t.point))throw Error('No placement');
   container.addAllToScene();
   wrapper=new B.TransformNode('CC0 '+spec.id,scene);
   for(const node of new Set([...container.meshes,...container.transformNodes]))if(!node.parent)node.parent=wrapper;
   for(const mesh of wrapper.getChildMeshes())mesh.computeWorldMatrix(true);
   const bounds=wrapper.getHierarchyBoundingVectors(true,m=>m.getTotalVertices?.()>0);
   const min=bounds.min.asArray(),max=bounds.max.asArray();
   // Clone while the template is untransformed. Materials and GPU buffers are shared.
   const copies=targets.map((_,i)=>i?wrapper.clone('CC0 '+spec.id+' '+i,null,false):wrapper);
   placed.push(...copies);
   for(let i=0;i<targets.length;i++){const node=copies[i],{scale,position}=fitModel(min,max,targets[i].point,spec.size);node.scaling.setAll(scale);node.position.set(...position);node.computeWorldMatrix(true);for(const mesh of node.getChildMeshes()){mesh.receiveShadows=true;shadow.addShadowCaster(mesh);if(mesh.material&&'maxSimultaneousLights' in mesh.material)mesh.material.maxSimultaneousLights=8}}
   // Disable only after all copies were successfully placed. Keep table clutter and chimney.
   for(const t of targets)if(t.old)removeFallback(shadow,t.old,spec.preserve);
   if(spec.hide){let candidates=scene.meshes.filter(m=>spec.hide.includes(m.name)&&m.isEnabled());if(spec.hideNearest){const p=new B.Vector3(...targets[0].point);candidates=candidates.sort((a,b)=>B.Vector3.DistanceSquared(a.getAbsolutePosition(),p)-B.Vector3.DistanceSquared(b.getAbsolutePosition(),p)).slice(0,1)}for(const m of candidates){shadow.removeShadowCaster(m);m.setEnabled(false)}}
   onResult(spec.id,true,targets.length);
  }catch(error){for(const node of placed){for(const m of node.getChildMeshes())shadow.removeShadowCaster(m);node.dispose()}container?.dispose();wrapper?.dispose();console.warn('Bundled model unavailable:',spec.id,error.message);onResult(spec.id,false,0)}
 }
}
