import assert from 'node:assert/strict';
import {textureIds,modelSpecs,texturePaths,modelPaths,splitPath} from '../src/asset-manifest.js';
import {phaseLight} from '../src/shelter-atmosphere.js';
assert.equal(Object.keys(textureIds).length,8);
assert.equal(modelSpecs.length,4);assert.equal(new Set(modelSpecs.map(x=>x.id)).size,4);
for(const id of Object.values(textureIds)){const paths=texturePaths(id,'diff');assert.ok(paths[0].startsWith('./assets/'));assert.ok(paths[1].endsWith(id+'_diff_1k.jpg'))}
for(const {id} of modelSpecs){for(const p of modelPaths(id)){const [folder,file]=splitPath(p);assert.equal(folder+file,p);assert.equal(file,id+'_1k.gltf')}}
assert.ok(phaseLight(0).sun>phaseLight(1).sun);assert.ok(phaseLight(1).sun>phaseLight(2).sun);assert.ok(phaseLight(2).room>phaseLight(0).room);
console.log('Visual manifest and lighting tests passed');
