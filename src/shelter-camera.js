export function cameraFrame(width,height,zoom=1){
 const aspect=Math.max(.1,width/Math.max(1,height));const halfWidth=Math.max(11.9,6.7*aspect)*zoom;
 return {left:-halfWidth,right:halfWidth,top:halfWidth/aspect,bottom:-halfWidth/aspect};
}
export function clampPan(x,y){return [Math.max(-8,Math.min(11,x)),Math.max(-3,Math.min(8,y))]}
