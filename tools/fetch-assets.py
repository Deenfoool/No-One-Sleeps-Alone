#!/usr/bin/env python3
"""Download optional CC0 assets for self-hosting. Run from repository root."""
import json, pathlib, urllib.request, urllib.parse
ROOT=pathlib.Path(__file__).resolve().parents[1]
TEXTURES=['plastered_wall','brick_wall_005','concrete_floor','old_wood_floor','wood_table','rusty_metal_02','rusty_metal_sheet','snow_02']
MODELS=['wooden_table_02','wooden_crate_01','painted_wooden_chair_01','ArmChair_01']
def request(url):
    return urllib.request.urlopen(urllib.request.Request(url,headers={'User-Agent':'NOSA-assets/0.3 (CC0 game development)'}),timeout=45)
def save(url,path):
    path.parent.mkdir(parents=True,exist_ok=True)
    tmp=path.with_suffix(path.suffix+'.tmp')
    try:
        with request(url) as src, tmp.open('wb') as out:
            while chunk:=src.read(1024*256): out.write(chunk)
        tmp.replace(path)
    finally:
        if tmp.exists(): tmp.unlink()
def files(id):
    with request('https://api.polyhaven.com/files/'+id) as r: return json.load(r)
def run():
    errors=[]
    for id in TEXTURES:
        try:
            meta=files(id)
            for key in ['diff','nor_gl','arm']:
                leaf=meta.get(key,{}).get('1k',{}).get('jpg',{})
                if 'url' not in leaf: continue
                save(leaf['url'],ROOT/'assets/polyhaven/textures'/id/(id+'_'+key+'_1k.jpg'))
            print('texture',id)
        except Exception as e: errors.append((id,str(e)))
    for id in MODELS:
        try:
            meta=files(id)
            leaf=meta['gltf']['1k']['gltf']
            dest=ROOT/'assets/polyhaven/models'/id
            save(leaf['url'],dest/(id+'_1k.gltf'))
            for name,dep in leaf.get('include',{}).items():
                target=(dest/name).resolve()
                if not target.is_relative_to(dest.resolve()): raise ValueError('Unsafe dependency path')
                save(dep['url'],target)
            # Verify all external references exist before declaring the model complete.
            g=json.loads((dest/(id+'_1k.gltf')).read_text())
            for item in g.get('buffers',[])+g.get('images',[]):
                uri=item.get('uri','')
                if uri and not uri.startswith('data:') and not (dest/urllib.parse.unquote(uri)).is_file(): raise ValueError('Missing dependency: '+uri)
            print('model',id)
        except Exception as e: errors.append((id,str(e)))
    for id,e in errors: print('FAILED',id,e)
    return bool(errors)
if __name__=='__main__': raise SystemExit(run())
