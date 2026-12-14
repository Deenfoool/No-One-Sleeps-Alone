import numpy as np,json,struct
from pathlib import Path
from scipy.spatial.transform import Rotation as R
def read(p):
 b=Path(p+'.glb').read_bytes();n=int.from_bytes(b[12:16],'little');d=json.loads(b[20:20+n]);data=b[28+n:]
 def arr(i):
  a=d['accessors'][i];v=d['bufferViews'][a['bufferView']];return np.frombuffer(data,{5126:'f',5123:'H',5121:'B',5125:'I'}[a['componentType']],offset=v.get('byteOffset',0)+a.get('byteOffset',0),count=a['count']*{'MAT4':16,'VEC4':4,'VEC3':3,'VEC2':2,'SCALAR':1}[a['type']]).reshape(a['count'],-1)
 sk=d['skins'][0];names=[d['nodes'][i]['name'] for i in sk['joints']];m=np.linalg.inv(arr(sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1))
 return d,arr,dict(zip(names,m)),names
import sys
D=sys.argv[1]+'/cast'

from scipy.spatial.transform import Slerp
folder='assets/characters/winter/'
Y=R.from_euler('y',90,degrees=True).as_matrix()
def payload(p):
 b=Path(p+'.glb').read_bytes()
 return bytearray(b[28+int.from_bytes(b[12:16],'little'):])
def view(data):
 i=len(out['bufferViews'])
 out['bufferViews'].append(dict(buffer=0,byteOffset=len(buf),byteLength=len(data)))
 buf.extend(data);buf.extend(bytes(-len(buf)%4))
 return i
def acc(x,kind='f'):
 x=np.asarray(x,dtype=kind).reshape(len(x),-1)
 i=len(out['accessors'])
 out['accessors'].append(dict(bufferView=view(x.tobytes()),componentType={'f':5126,'H':5123,'I':5125}[kind],count=len(x),type=['','SCALAR','VEC2','VEC3','VEC4'][x.shape[1]],min=x.min(0).tolist(),max=x.max(0).tolist()))
 return i
def motion(i,idx,name):
 d,a,rest,_=read(D+str(i))
 anim=d['animations'][idx]
 print(name,anim['name'])
 duration=max(float(a(s['input'])[-1,0]) for s in anim['samplers'])
 times=np.linspace(0,duration,round(duration*30)+1)
 tracks={}
 for ch in anim['channels']:
  s=anim['samplers'][ch['sampler']];t=a(s['input']).flatten();v=a(s['output'])
  key=ch['target']['node']
  if ch['target']['path']=='rotation':
   tracks[key]=Slerp(t,R.from_quat(v))(times.clip(t[0],t[-1])).as_matrix() if len(t)>1 else R.from_quat(v[0]).as_matrix()
  elif ch['target']['path']=='translation' and d['nodes'][key]['name']=='root':
   lift=np.interp(times,t,v[:,1])*.007
 world={}
 def walk(j,parent):
  node=d['nodes'][j]
  rot=parent@tracks.get(j,R.from_quat(node.get('rotation',[0,0,0,1])).as_matrix())
  world[node.get('name')]=rot
  for c in node.get('children',[]):walk(c,rot)
 walk(d['scenes'][0]['nodes'][0],np.eye(3))
 mapping={'pelvis':'rootx','spine_01':'spine_01x','spine_02':'spine_02x','spine_03':'spine_04x' if 'spine_04x' in rest else 'spine_03x','neck_01':'neckx','Head':'headx'}
 align={}
 for side in 'lr':
  for k,v in zip(['clavicle','upperarm','lowerarm','hand','thigh','calf','foot','ball'],['shoulder','arm_stretch','forearm_stretch','hand','thigh_stretch','leg_stretch','foot','toes_01']):
   mapping[k+'_'+side]=v+side
  for k,c in [('upperarm','lowerarm'),('lowerarm','hand'),('thigh','calf'),('calf','foot')]:
   k+='_'+side;c+='_'+side
   u=Y@(rest[mapping[c]][:3,3]-rest[mapping[k]][:3,3]);v=target[c][:3,3]-target[k][:3,3]
   align[k]=R.align_vectors(u/np.linalg.norm(u),v/np.linalg.norm(v))[0].as_matrix()
  align['hand_'+side]=align['lowerarm_'+side]
 pose={'root':target['root'][:3,:3]}
 clip=dict(name=name,channels=[],samplers=[])
 time=acc(times)
 def channel(k,path,values):
  node=out['skins'][0]['joints'][names.index(k)]
  clip['channels'].append(dict(sampler=len(clip['samplers']),target=dict(node=node,path=path)))
  clip['samplers'].append(dict(input=time,output=acc(values)))
 for k,bone in mapping.items():
  pose[k]=world[bone]@(Y@rest[bone][:3,:3]).T@align.get(k,np.eye(3))@target[k][:3,:3]
  parent=next(n['name'] for n in out['nodes'] if out['skins'][0]['joints'][names.index(k)] in n.get('children',[]))
  local=np.swapaxes(pose[parent],-1,-2)@pose[k]
  q=R.from_matrix(local).as_quat()
  if name=='hurt_idle':idle[k]=q
  if name=='hurt_walk' and k.startswith(('upperarm','lowerarm','hand','clavicle')):
   ref=idle[k][np.linspace(0,len(idle[k])-1,len(q)).astype(int)]
   q=q*.23+ref*.77*np.where((q*ref).sum(1,keepdims=True)<0,-1,1)
   q/=np.linalg.norm(q,axis=1,keepdims=True)
  channel(k,'rotation',q)
 pos=np.tile(out['nodes'][out['skins'][0]['joints'][names.index('pelvis')]]['translation'],(len(times),1))
 pos[:,1]+=lift-lift.max()
 channel('pelvis','translation',pos)
 out.setdefault('animations',[]).append(clip)
idle={}
for i in [0,1,2,3]:
 base=folder+['female_1','male_3','male_0','male_3'][i]
 out,orig,target,names=read(base);buf=payload(base)
 d,a,m,n=read(D+str(i));raw=payload(D+str(i))
 prim=out['meshes'][0]['primitives']
 hands=prim[0];tri=orig(hands['indices']).reshape(-1,3)
 hands['indices']=acc(tri[(abs(orig(hands['attributes']['POSITION'])[tri,0])>.4).all(1)].flatten(),'I')
 prim[:]=[p for p in prim if not out['materials'][p['material']]['name'].startswith(('Skin details','Eyes','Eyebrows','Eyelashes','Teeth','Tongue','Hair'))]
 src=d['meshes'][0]['primitives'][0];attr=src['attributes']
 pos=a(attr['POSITION'])@Y.T
 tri=a(src['indices']).reshape(-1,3)
 tri=tri[((pos[tri,1]>83)&(abs(pos[tri,0])<15)).all(1)]
 ids,ind=np.unique(tri.flatten(),return_inverse=True)
 p=pos[ids]*.0071+[0,.892,.053]
 if i<2:
  p[:,0]*=np.clip((p[:,1]-1.49)/.06,.65,1)
  p[:,2]*=1-.47*np.clip((1.56-p[:,1])/.051,0,1)
  p[:,1]-=.009
 j=np.zeros((len(p),4));j[:,0]=names.index('Head');j[:,1]=names.index('neck_01')
 w=np.zeros_like(j);w[:,0]=np.clip((p[:,1]-1.49)/.067,0,1);w[:,1]=1-w[:,0]
 mat={'alphaMode':'MASK','alphaCutoff':.32,'doubleSided':True,'name':'Cast'+str(i),'pbrMetallicRoughness':dict(metallicFactor=0,roughnessFactor=.77,baseColorTexture=dict(index=len(out['textures'])))}
 uv=a(attr['TEXCOORD_0'])[ids]
 if i<2:
  from PIL import Image
  photo=Path(D+str(i)+'.jpg')
  im=np.asarray(Image.open(photo)).astype(float)
  xyz=pos[ids].copy()
  yaw,tilt,scale,x,y,f=[[31,-.7,8.65,460,192,.0043],[32.5,1.3,8.27,459,181,.0088]][i]
  # Project the visible cheek symmetrically and continue into the hair.
  center=[-.16,-.74][i]
  xyz[:,0]=center-abs(xyz[:,0]-center)
  r=(xyz-[0,105,0])@R.from_euler('yx',[yaw,tilt],degrees=True).as_matrix().T
  uv=r[:,:2]*[scale,-scale]/(1-r[:,2:]*f)+[x,y]
  # Continue the rear UVs on the same side of the silhouette.
  h=xyz[:,1];z=xyz[:,2]
  if i==0:
   uv[:,0]=np.maximum(uv[:,0],np.interp(uv[:,1],[15,45,95,160,265,350,380],[465,424,390,362,341,370,415]))
   uv[:,1]=np.maximum(uv[:,1],np.interp(uv[:,0],[350,395,450,485,540],[145,70,37,33,66]))
   hair=(z<3)|(abs(xyz[:,0])>9)
   uv[hair,1]=np.minimum(uv[hair,1],318)
  else:
   uv[:,0]=np.maximum(uv[:,0],np.interp(uv[:,1],[0,30,65,125,200,270,380],[460,431,382,360,374,418,436]))
   uv[:,1]=np.maximum(uv[:,1],np.interp(uv[:,0],[350,400,450,490,540],[122,53,24,24,54]))
   uv[:,0]+=np.clip((z-16)/4,0,1)*4
  uv[:,0]+=[4,5][i]*np.exp(-((h-[106.6,105.5][i])/2.0)**2-((xyz[:,0]+4.5)/3.2)**2)
  # Split UV islands at the back, outside the photographic field of view.
  ind=ind.flatten()
  uv=uv[ind];xyz=xyz[ind];p=p[ind];ids=ids[ind];j=j[ind];w=w[ind]
  rear=np.repeat(xyz[:,2].reshape(-1,3).mean(1)<[1.2,3.8][i],3)
  h=xyz[:,1];x=xyz[:,0];z=xyz[:,2]
  if i==0:
   uv[rear]=np.stack((388+2*x,216-5*(h-100)),1)[rear]
  else:
   uv[rear]=np.stack((474+3*x,66-.76*(h-106)+.45*z),1)[rear]
   skin=rear & np.repeat(h.reshape(-1,3).mean(1)<94,3)
   uv[skin]=np.stack((469+x,239+h-91),1)[skin]
  ind=np.arange(len(ids))
  assert not np.any(np.linalg.norm(im[uv[:,1].astype(int),uv[:,0].astype(int)]-im[0,0],axis=1)<30), "Backdrop leaking into projected UVs"
  uv/=[950,634]
  raw=photo.read_bytes();off=0;v={'byteLength':len(raw)}
 else:
  v=d['bufferViews'][d['images'][0]['bufferView']];off=v.get('byteOffset',0)
 out['textures'].append(dict(source=len(out['images'])))
 out['images'].append(dict(mimeType='image/jpeg' if i<2 else 'image/png',bufferView=view(raw[off:off+v['byteLength']])))
 prim.append(dict(indices=acc(ind,'I'),material=len(out['materials']),attributes=dict(POSITION=acc(p),NORMAL=acc(a(attr['NORMAL'])[ids]@Y.T),TEXCOORD_0=acc(uv),JOINTS_0=acc(j,'H'),WEIGHTS_0=acc(w))))
 out['materials'].append(mat)
 # Cuffs cover the transition between the interchangeable sleeves and wrists.
 wool=next(k for k,v in enumerate(out['materials']) if v['name'].startswith('Wool_'))
 for side,sign in [('l',1),('r',-1)]:
  pts=[];norm=[];faces=[];bones=[];weights=[]
  for row,(length,radius) in enumerate([(-.064,.018),(-.028,.023),(.002,.026),(.009,.025),(.009,.018)]):
   for j0 in range(24):
    ang=j0*np.pi/12
    normal=np.array([0,np.cos(ang),np.sin(ang)])
    pts.append(target['hand_'+side][:3,3]+[sign*length,-.008,.005]+normal*radius)
    norm.append(normal)
    bones.append([names.index('lowerarm_'+side),names.index('hand_'+side),0,0])
    t=np.clip((length+.03)/.05,0,1)
    weights.append([1-t,t,0,0])
    if row:
     u=row*24+j0;v=row*24+(j0+1)%24
     faces.extend([u-24,v-24,v,u-24,v,u][::sign])
  prim.append(dict(indices=acc(faces,'I'),material=wool,attributes=dict(POSITION=acc(pts),TEXCOORD_0=acc([[j/24,k/4] for k in range(5) for j in range(24)]),NORMAL=acc(norm),JOINTS_0=acc(bones,'H'),WEIGHTS_0=acc(weights))))
 if i==2:
  for args in [(1,0,'run'),(2,20,'walk'),(0,0,'hurt_idle'),(2,16,'hurt_walk')]:motion(*args)
 out['buffers'][0]['byteLength']=len(buf)
 js=json.dumps(out,separators=(',',':')).encode();js+=b' '*(-len(js)%4)
 Path(folder+'cast'+str(i)+'.glb').write_bytes(struct.pack('<4sIII4s',b'glTF',2,28+len(js)+len(buf),len(js),b'JSON')+js+struct.pack('<I4s',len(buf),b'BIN\0')+buf)




