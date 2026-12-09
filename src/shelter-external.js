import {modelSpecs,modelPaths,splitPath,available} from './asset-manifest.js';
export {modelSpecs};
export async function upgradeFurniture(B,scene,shadow,onResult=()=>{}){

 // Sequential loads keep the initial render responsive and limit simultaneous downloads.
 for(const spec of modelSpecs){
  let container,wrapper;
  try{
   for(const url of modelPaths(spec.id)){if(url.startsWith('./')&&!await available(url))continue;try{const [folder,name]=splitPath(url);container=await B.SceneLoader.LoadAssetContainerAsync(folder,name,scene);break}catch(e){console.warn('Asset source unavailable',url)}}
   if(!container)throw Error('All sources unavailable');
   const meshes=container.meshes.filter(m=>m.getTotalVertices()>0);
   if(!meshes.length)throw Error('Empty model');
   const old=spec.fallback?scene.transformNodes.find(n=>n.name===spec.fallback&&n.isEnabled()):null;
   const target=old?old.position.clone():spec.position?new B.Vector3(...spec.position):null;
   if(!target)throw Error('No placement');
   container.addAllToScene();
   wrapper=new B.TransformNode('CC0 '+spec.id,scene);
   for(const node of [...container.meshes,...container.transformNodes])if(!node.parent)node.parent=wrapper;
   for(const mesh of meshes)mesh.computeWorldMatrix(true);
   const bounds=wrapper.getHierarchyBoundingVectors(true,m=>m.getTotalVertices?.()>0);
   const size=bounds.max.subtract(bounds.min),scale=Math.min(...spec.size.map((v,i)=>v/Math.max(.0001,[size.x,size.y,size.z][i])));
   if(!Number.isFinite(scale)||scale<=0||scale>1000)throw Error('Invalid bounds');
   wrapper.scaling.setAll(scale);
   wrapper.position.set(target.x-(bounds.min.x+bounds.max.x)*scale/2,target.y-bounds.min.y*scale,target.z-(bounds.min.z+bounds.max.z)*scale/2);
   for(const mesh of meshes){mesh.receiveShadows=true;shadow.addShadowCaster(mesh);if(mesh.material&&'maxSimultaneousLights' in mesh.material)mesh.material.maxSimultaneousLights=8}
   if(old){for(const m of old.getChildMeshes())shadow.removeShadowCaster(m);old.setEnabled(false)}
   onResult(spec.id,true);
  }catch(error){container?.dispose();wrapper?.dispose();console.warn('Optional asset unavailable:',spec.id,error.message);onResult(spec.id,false)}
 }
}
