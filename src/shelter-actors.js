// Articulated local survivor models. No external skeleton dependency.
export function makeSurvivor(B,scene,shadow,flat,m,i,name){
 const colors=['#495b57','#715c51','#62654a','#64636c','#4f5968'],coat=flat('winter coat '+i,colors[i]),pants=flat('trousers '+i,['#343b3c','#444745','#353b36','#4c4845','#353b43'][i]),skin=flat('skin '+i,'#a9917d'),boots=flat('boot leather '+i,'#292c2a'),hair=flat('hair '+i,['#392e26','#634837','#69665b','#65584e','#3c342f'][i]),zip=flat('zip '+i,'#88837a',.35),scarf=flat('scarf '+i,['#776955','#8b6b5b','#515b4e','#80766b','#657075'][i]);
 const root=new B.TransformNode(name,scene),body=new B.TransformNode(name+' torso',scene);body.parent=root;const V=(x,y,z)=>new B.Vector3(x,y,z);
 function ell(id,parent,x,y,z,w,h,d,mat){const o=B.MeshBuilder.CreateSphere(id,{diameter:1,segments:12},scene);o.parent=parent;o.position=V(x,y,z);o.scaling=V(w,h,d);o.material=mat;o.receiveShadows=true;shadow.addShadowCaster(o);return o}
 function block(id,parent,x,y,z,w,h,d,mat){const o=B.MeshBuilder.CreateBox(id,{width:w,height:h,depth:d},scene);o.parent=parent;o.position=V(x,y,z);o.material=mat;o.receiveShadows=true;shadow.addShadowCaster(o);return o}
 ell('padded jacket',body,0,1.13,0,.49,.61,.29,coat);ell('hips',body,0,.84,0,.36,.25,.27,pants);ell('collar',body,0,1.42,0,.34,.17,.28,scarf);
 ell('head',body,0,1.58,.025,.235,.31,.235,skin);ell('hair or cap',body,0,1.695,.006,.25,.13,.245,i===2?coat:hair);ell('nose',body,0,1.57,.14,.055,.08,.07,skin);
 block('jacket zipper',body,0,1.14,.15,.018,.42,.018,zip);for(const a of [-1,1])block('jacket pocket',body,a*.13,.99,.14,.115,.11,.025,coat);
 const arms=[],legs=[];
 for(const a of [-1,1]){
  const arm=new B.TransformNode('shoulder',scene);arm.parent=body;arm.position=V(a*.235,1.34,0);arm.rotation.z=a*.12;ell('upper sleeve',arm,0,-.15,0,.16,.34,.17,coat);ell('lower sleeve',arm,0,-.37,.025,.13,.28,.15,coat);ell('glove',arm,0,-.52,.035,.115,.15,.11,boots);arms.push(arm);
  const leg=new B.TransformNode('hip joint',scene);leg.parent=body;leg.position=V(a*.105,.78,0);ell('thigh',leg,0,-.18,0,.18,.38,.19,pants);ell('shin',leg,0,-.49,0,.15,.35,.15,pants);ell('winter boot',leg,0,-.70,.065,.19,.19,.31,boots);legs.push(leg);
 }
 if(i===1){block('medical pouch',body,.18,.83,.13,.18,.18,.10,scarf);block('medical mark h',body,.18,.83,.19,.105,.023,.012,skin);block('medical mark v',body,.18,.83,.20,.025,.105,.012,skin)}
 if(i===2||i===4)block('tool pouch',body,-.18,.82,.08,.17,.22,.14,boots);
 root.rotation.y=(i%2?.15:-.15);
 return {root,body,arms,legs,animate(t,task){const sleep=task==='sleep';body.position.y=sleep?-.16:Math.sin(t*1.8+i)*.012;body.rotation.z=sleep?.20:Math.sin(t*.7+i)*.018;for(let j=0;j<2;j++){arms[j].rotation.x=task==='repair'||task==='cook'||task==='medical'?-.46+Math.sin(t*2.7+j*.8)*.16:Math.sin(t*1.5+j*3+i)*.055;legs[j].rotation.x=sleep?-.12:0}}};
}
