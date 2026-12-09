import {random} from './shelter-materials.js?v=0.4.2';

// Decorative geometry is batched and never participates in room picking.
export function buildLandscape(B,scene,{m,flat}){
 const r=random(1829),V=(x,y,z)=>new B.Vector3(x,y,z),groups=new Map(),fallback=[];
 const bark=flat('weathered bark','#494743'),twigs=flat('distant branches','#555b5d'),needles=flat('winter spruce','#344543'),snowShade=flat('packed snow','#919ea6'),track=flat('icy tire rut','#717f87'),stone=flat('frozen soil','#57534c');
 function add(mesh,mat,x,y,z){mesh.position.set(x,y,z);mesh.material=mat;mesh.isPickable=false;mesh.receiveShadows=true;if(!groups.has(mat))groups.set(mat,[]);groups.get(mat).push(mesh);return mesh}
 const box=(n,x,y,z,w,h,d,mat)=>add(B.MeshBuilder.CreateBox(n,{width:w,height:h,depth:d},scene),mat,x,y,z);
 function branch(a,b,base,tip,mat){
  const start=V(...a),end=V(...b),dir=end.subtract(start),len=dir.length();
  const mesh=add(B.MeshBuilder.CreateCylinder('tapered branch',{height:len,diameterBottom:base,diameterTop:tip,tessellation:6},scene),mat,...start.add(end).scale(.5).asArray());
  const unit=dir.scale(1/len),up=V(0,1,0),axis=B.Vector3.Cross(up,unit),dot=Math.max(-1,Math.min(1,B.Vector3.Dot(up,unit)));
  if(axis.lengthSquared()>1e-8)mesh.rotationQuaternion=B.Quaternion.RotationAxis(axis.normalize(),Math.acos(dot));else if(dot<0)mesh.rotation.x=Math.PI;
 }
 // Terrain behind the cutaway; no surface in front of the basement.
 const distant=B.MeshBuilder.CreateGround('distant snowfield',{width:100,height:40},scene);distant.position.set(1,-.21,-39);distant.material=m.snow;distant.isPickable=false;distant.receiveShadows=true;fallback.push(distant);
 for(let row=0;row<2;row++)for(let i=0;i<17;i++){
  const x=-38+i*4.6+(r()-.5)*2.8,z=-14-row*13-r()*5,h=3.6+r()*4.6;
  if((i+row)%3===0){
   branch([x,-.12,z],[x,h,z],.24,.055,bark);
   for(let j=0;j<5;j++){const y=h*(.28+j*.135),radius=h*(.24-j*.035);
    const cone=add(B.MeshBuilder.CreateCylinder('spruce crown',{height:h*.33,diameterTop:0,diameterBottom:radius*2,tessellation:9},scene),needles,x,y+h*.10,z);
    cone.rotation.y=r()*6.28;
    const cap=add(B.MeshBuilder.CreateCylinder('snow on spruce',{height:h*.24,diameterTop:0,diameterBottom:radius*1.48,tessellation:9},scene),snowShade,x,y+h*.15,z);
    cap.rotation.y=cone.rotation.y;
   }
  }else{
   const lean=(r()-.5)*.8;branch([x,-.12,z],[x+lean,h,z],.22+r()*.12,.035,bark);
   for(let k=0;k<6;k++){const a=r()*Math.PI*2,y=h*(.38+k*.085),span=h*(.24-k*.024),dx=Math.cos(a)*span,dz=Math.sin(a)*span,xx=x+lean*y/h;
    const end=[xx+dx,y+h*.20,z+dz];branch([xx,y,z],end,.085-k*.008,.018,bark);
    for(const side of [-1,1])branch([xx+dx*.53,y+h*.10,z+dz*.53],[end[0]+Math.cos(a+side)*span*.35,end[1]+h*.13,end[2]+Math.sin(a+side)*span*.35],.031,.008,twigs);
   }
  }
 }
 // Packed driveway, wheel ruts and snow piled along the shoulder.
 for(let i=0;i<18;i++){
  const z=3.4-i*.42;
  for(const x of [14.2,15.85]){const p=box('wheel rut',x+(r()-.5)*.075,-.094,z,.23+r()*.09,.018,.49,track);p.rotation.y=(r()-.5)*.09}
  for(const x of [13.55,16.55]){const p=add(B.MeshBuilder.CreateSphere('plowed snow',{diameter:1,segments:8},scene),m.snow,x,-.075,z);p.scaling.set(.75+r()*.35,.18+r()*.20,.65+r()*.35)}
 }
 // Exposed frozen soil strata on the visible cut edge below the basement.
 for(let i=0;i<25;i++){const x=-8.45+i*.79;const o=box('soil stratum',x,-3.19+(r()-.5)*.11,2.93,.84,.12+r()*.09,.08,stone);o.rotation.z=(r()-.5)*.08}
 // Merge by material to avoid hundreds of separate draw calls for the forest.
 for(const [mat,meshes] of groups){const merged=B.Mesh.MergeMeshes(meshes,true,true);if(merged){merged.name='landscape '+mat.name;merged.material=mat;merged.isPickable=false;merged.receiveShadows=true;if([bark,twigs,needles,snowShade].includes(mat))fallback.push(merged)}}
 return {hideDistant(){for(const mesh of fallback)mesh.setEnabled(false)}};
}
