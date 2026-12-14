"""Append a hand-closing morph in bind space. Run after rigmodels_cast.py."""
import json,struct
from pathlib import Path
import numpy as np

def grip(path):
    raw=path.read_bytes()
    end=20+struct.unpack_from('<I',raw,12)[0]
    doc=json.loads(raw[20:end])
    mesh=doc['meshes'][0]
    if mesh.get('extras',{}).get('targetNames')==['Grip'] and all('targets' in p for p in mesh['primitives']):
        return
    assert mesh.get('extras',{}).get('targetNames',[]) in ([],['Grip'])
    buf=bytearray(raw[end+8:])
    for surface in mesh['primitives']:
        if 'targets' in surface:continue
        src=doc['accessors'][surface['attributes']['POSITION']]
        view=doc['bufferViews'][src['bufferView']]
        assert 'byteStride' not in view and src['componentType']==5126
        offset=view.get('byteOffset',0)+src.get('byteOffset',0)
        points=np.frombuffer(buf,dtype='<f4',count=src['count']*3,offset=offset).reshape(-1,3).copy()
        delta=np.zeros_like(points)
        if doc['materials'][surface['material']]['name'].startswith('Skin'):
            # Fold the four fingers around the handle, with opposing thumb.
            for side in (-1,1):
                mask=points[:,0]*side>.76
                x,y,z=points[mask].T
                x=x*side
                thumb=(z>-.024+(x-.77)*.51)&(x<.829)
                u=(x-.79)*.92+(z+.061)*.39
                w=np.clip((u-.008)/.043,0,1)
                angle=w*1.95
                radius=.032+(y-1.426)*.48
                forward=.016+radius*np.sin(angle)
                down=.032-radius*np.cos(angle)
                dx=(forward-u)*.92
                dz=(forward-u)*.39
                shift=np.column_stack((side*dx*w,(1.426-down-y)*w,dz*w))
                opposition=np.clip((z+.025)/.06,0,1)
                shift[thumb]=np.column_stack((side*.01*opposition,-.023*opposition,-.027*opposition))[thumb]
                delta[mask]=shift
        surface['targets']=[{'POSITION':len(doc['accessors'])}]
        doc['accessors'].append(dict(bufferView=len(doc['bufferViews']),componentType=5126,count=len(points),type='VEC3',min=delta.min(0).tolist(),max=delta.max(0).tolist()))
        doc['bufferViews'].append(dict(buffer=0,byteOffset=len(buf),byteLength=delta.nbytes))
        buf.extend(delta.tobytes())
    mesh.setdefault('extras',{})['targetNames']=['Grip']
    mesh['weights']=[0.0]
    doc['buffers'][0]['byteLength']=len(buf)
    js=json.dumps(doc,separators=(',',':')).encode()
    js+=b' '*(-len(js)%4)
    path.write_bytes(struct.pack('<4sIII4s',b'glTF',2,28+len(js)+len(buf),len(js),b'JSON')+js+struct.pack('<I4s',len(buf),b'BIN\0')+buf)

if __name__=='__main__':
    for file in Path('assets/characters/winter').glob('*.glb'):
        if file.stem.startswith(('male_', 'female_', 'cast')):
            grip(file)
