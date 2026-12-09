function shelter(){
 const parts=[],rooms=[],box=(id,p,s,material,rotationZ=0)=>parts.push({id,position:[p[0],p[1],p[2]*1.4],size:[s[0],s[1],s[2]*1.4],material,rotationZ}),b=(id,a,c,d,e,f,g,m)=>box(id,[(a+c)/2,(d+e)/2,(f+g)/2],[c-a,e-d,g-f],m);
 const P="wall_plaster",C="wall_concrete",W="floor_wood",F="frame_wood",S="stairs_concrete";
 b("foundation",-8.25,8.25,-.42,-.15,-2.25,2.25,"foundation");b("floor_0",-8,8,-.15,0,-2,2,W);
 for(const [n,a,c,f,g] of [["left",-8,-3,-2,2],["right",-1.1,8,-2,2],["rear_landing",-3,-1.1,-2,-1.25],["front_lip",-3,-1.1,1.2,2]])b("floor_1_"+n,a,c,2.95,3.2,f,g,W);
 b("ceiling",-8,8,6.15,6.35,-2,2,C);
 for(let k=0;k<2;k++){const y=k*3.2,t=y+2.95,p="F"+k+"_";
 for(const [j,a,c] of [[0,-8,-3],[1,-3,-1.1],[2,-1.1,3.4],[3,3.4,8]]){if(j===1){b(p+"rear_stairs",a,c,y,t,-2.2,-2,P);continue}const m=(a+c)/2,l=m-.85,r=m+.85;
 for(const [n,x,z,u,v] of [["left",a,l,y,t],["right",r,c,y,t],["sill",l,r,y,y+1],["lintel",l,r,y+2.15,t]])b(p+"rear_"+j+"_"+n,x,z,u,v,-2.2,-2,P);
 for(const [n,x,z,u,v] of [["left",l,l+.065,y+1,y+2.15],["right",r-.065,r,y+1,y+2.15],["bottom",l+.065,r-.065,y+1,y+1.065],["top",l+.065,r-.065,y+2.085,y+2.15],["middle",m-.025,m+.025,y+1.065,y+2.085]])b(p+"window_"+j+"_"+n,x,z,u,v,-2.04,-1.96,F);}
 b(p+"left_outer",-8.2,-8,y,t,-2.2,2,C);
 if(k===0){for(const [n,f,g,u,v] of [["rear",-2.2,.55,y,t],["front",1.55,2,y,t],["lintel",.55,1.55,y+2.15,t]])b(p+"right_entry_"+n,8,8.2,u,v,f,g,C);box(p+"entry_door",[8.05,1.05,1.05],[.10,2.10,.92],F)}else b(p+"right_outer",8,8.2,y,t,-2.2,2,C);
 for(const [j,x] of [[0,-3],[1,-1.1],[2,3.4]]){const [l,r]=j<2?(k?[-1.9,-.75]:[.95,1.9]):[.45,1.55];for(const [n,f,g,u,v] of [["rear",-2,l,y,t],["front",r,2,y,t],["lintel",l,r,y+2.15,t]])b(p+"partition_"+j+"_"+n,x-.08,x+.08,u,v,f,g,P);
 for(const [n,f,g,u,v] of [["rear",l,l+.06,y,y+2.15],["front",r-.06,r,y,y+2.15],["top",l+.06,r-.06,y+2.09,y+2.15]])b(p+"doorframe_"+j+"_"+n,x-.1,x+.1,u,v,f,g,F);}
 for(const [a,c,id] of [[-8,-3,k?"bedroom":"kitchen"],[-1.1,3.4,k?"medical":"workshop"],[3.4,8,k?"living":"storage"]])rooms.push({id:p+id,floor:k,center:[(a+c)/2,y,0],bounds:{min:[a+.12,y,-2.66],max:[c-.12,t,2.66]},walkwayZ:1.2,suggestedUse:id});
 }
 for(let i=0;i<16;i++){const f=1.2-i*2.45/16;b("stair_"+String(i).padStart(2,"0"),-2.85,-1.25,0,(i+1)*.2,f-2.45/16,f,S)}
 const run=8.45,rise=1.55,ang=Math.atan2(rise,run),length=Math.hypot(run,rise);box("roof_left",[-run/2,6.4+rise/2,-.1],[length,.16,4.55],"roof_metal",ang);box("roof_right",[run/2,6.4+rise/2,-.1],[length,.16,4.55],"roof_metal",-ang);b("entry_step",8.2,8.9,-.15,.02,.4,1.7,S);
 return {schemaVersion:1,units:"m",coordinates:"glTF RH, +Y up, +Z front",rooms,parts,stairs:{from:[-2.05,0,2.1],to:[-2.05,3.2,-2.17]},camera:{position:[0,4.9,19],target:[0,3.2,0],orthoHalfWidth:10}};
}
export default shelter;
