// Optional real, textured CC0 furniture from Poly Haven. Each import is isolated.
export const modelSpecs=[
 {id:'wooden_table_02',fallback:'dining table',size:[1.95,.85,.92]},
 {id:'wooden_crate_01',fallback:'wooden crate',size:[.72,.5,.5]},
 {id:'wooden_chair_01',fallback:'chair',size:[.52,1.05,.55]},
 {id:'ArmChair_01',position:[5.5,0,-.55],size:[.95,1.12,.95]}
];
export async function upgradeFurniture(B,scene,shadow,onResult=()=>{}){
 const base='https://dl.polyhaven.org/file/ph-assets/Models/gltf/1k/';
 // Sequential loads keep the initial render responsive and limit simultaneous downloads.
 for(const spec of modelSpecs){
  let container,wrapper;
  try{
   const folder=base+spec.id+'/';
   container=await B.SceneLoader.LoadAssetContainerAsync(folder,spec.id+'_1k.gltf',scene);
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
