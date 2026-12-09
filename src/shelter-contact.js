// Soft contact occlusion for wall/floor junctions; no extra lights or shadow maps.
export function addContactOcclusion(B,scene,rooms){
 const texture=new B.DynamicTexture('contact falloff',{width:64,height:128},scene,false),c=texture.getContext();
 const gradient=c.createLinearGradient(0,0,0,128);gradient.addColorStop(0,'rgba(13,16,19,0)');gradient.addColorStop(.83,'rgba(13,16,19,.25)');gradient.addColorStop(1,'rgba(13,16,19,.48)');c.fillStyle=gradient;c.fillRect(0,0,64,128);texture.hasAlpha=true;texture.update();
 const material=new B.StandardMaterial('contact occlusion',scene);material.diffuseTexture=texture;material.useAlphaFromDiffuseTexture=true;material.disableLighting=true;material.backFaceCulling=false;material.disableDepthWrite=true;material.specularColor=B.Color3.Black();
 for(const room of rooms.filter(r=>r.id!=='attic')){
  const p=B.MeshBuilder.CreatePlane('wall contact '+room.id,{width:room.w-.12,height:.55},scene);p.rotation.x=Math.PI/2;p.position.set(room.x,room.y+.007,-2.16);p.material=material;p.isPickable=false;
 }
}
