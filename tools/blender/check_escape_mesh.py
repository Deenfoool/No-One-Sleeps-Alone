"""Regression: detect stretched hand/arm vertices and identical motion strips."""
import bpy,numpy as np
s=bpy.context.scene
roots=[s.objects['SURVIVOR_SLOT_'+str(i)] for i in range(1,5)]+[s.objects['NPC_01_FALLS'],s.objects['NPC_02_DISTRACTS']]
assert len(set(root['performance'] for root in roots))==6
def vertices(obj):
    co=np.empty(len(obj.data.vertices)*3,np.float32)
    obj.data.vertices.foreach_get('co',co)
    return co.reshape(-1,3)
def lengths(obj,edges):
    v=vertices(obj)
    return np.linalg.norm(v[edges[:,0]]-v[edges[:,1]],axis=1)
tests={}
for root in roots:
    obj=s.objects['Civilian_'+root.name]
    assert not obj.data.shape_keys
    edges=np.empty(len(obj.data.edges)*2,np.int32)
    obj.data.edges.foreach_get('vertices',edges)
    edges=edges.reshape(-1,2)
    tests[obj]=(edges,lengths(obj,edges))
worst=(0,'',0)
samples=0
for f in sorted(set([q['exit_start']+dt for q in roots for dt in [4,14,21,29,39,47,56,70]]+list(range(2070,2104,2))+[2287,2306,2325,2525,2555,3009,3189,3211])):
    s.frame_set(f)
    dg=bpy.context.evaluated_depsgraph_get()
    for obj,(edges,rest) in tests.items():
        if obj.parent.parent.scale.x<.9:continue
        lengths_now=lengths(obj.evaluated_get(dg),edges)
        assert np.isfinite(lengths_now).all()
        worst=max(worst,(float(np.max(lengths_now-rest)),obj.name,f));samples+=1
print('mesh samples',samples,'max edge extension',worst,flush=True)
assert worst[0]<.19,worst
print('PASS: no long spikes in sampled meshes')
