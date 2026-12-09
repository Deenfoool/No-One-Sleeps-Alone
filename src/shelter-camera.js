export function cameraFrame(width,height,zoom=1){
 const aspect=Math.max(.1,width/Math.max(1,height));const halfWidth=Math.max(11.9,6.7*aspect)*zoom;
 return {left:-halfWidth,right:halfWidth,top:halfWidth/aspect,bottom:-halfWidth/aspect};
}
export function clampPan(x,y){return [Math.max(-8,Math.min(11,x)),Math.max(-3,Math.min(8,y))]}

export function cameraPose(x,y,view='right'){
 const yaw=(view==='left'?-24:view==='front'?0:24)*Math.PI/180;
 const pitch=(view==='front'?5:15)*Math.PI/180,d=30;
 return {position:[x+d*Math.cos(pitch)*Math.sin(yaw),y+d*Math.sin(pitch),d*Math.cos(pitch)*Math.cos(yaw)],target:[x,y,0],yaw,pitch};
}
export function cameraPanDelta(dx,dy,view='right'){
 const {yaw,pitch}=cameraPose(0,0,view);
 return [-dx/Math.cos(yaw),dy/Math.cos(pitch)];
}
