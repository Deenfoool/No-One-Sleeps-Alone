import assert from 'node:assert/strict';
import {textureIds,modelSpecs,texturePaths,modelPaths,splitPath} from '../src/asset-manifest.js';
import {phaseLight} from '../src/shelter-atmosphere.js';
assert.equal(Object.keys(textureIds).length,8);
assert.equal(modelSpecs.length,10);assert.equal(new Set(modelSpecs.map(x=>x.id)).size,10);
for(const id of Object.values(textureIds)){const paths=texturePaths(id,'diff');assert.ok(paths[0].startsWith('./assets/'));assert.ok(paths[0].endsWith(id+'_diff_1k.jpg'))}
for(const {id} of modelSpecs){for(const p of modelPaths(id)){const [folder,file]=splitPath(p);assert.equal(folder+file,p);assert.equal(file,id+'.glb')}}
assert.ok(phaseLight(0).sun>phaseLight(1).sun);assert.ok(phaseLight(1).sun>phaseLight(2).sun);assert.ok(phaseLight(2).room>phaseLight(0).room);
console.log('Visual manifest and lighting tests passed');

import {fitModel} from '../src/shelter-external.js';
import {cameraFrame,clampPan} from '../src/shelter-camera.js';
const fitted=fitModel([-1,-.5,-1],[1,1.5,1],[4,2,3],[2,1,2]);assert.equal(fitted.scale,.5);assert.equal(fitted.position[1],2.25);assert.equal(fitted.position[0],4);
for(const [w,h] of [[1920,1080],[390,844],[800,600]]){const c=cameraFrame(w,h);assert.ok(c.right>=11.9);assert.ok(c.top>=6.7-1e-8)}
assert.equal(clampPan(999,-999)[0],11);assert.equal(clampPan(999,-999)[1],-3);

assert.ok(phaseLight(2).sky < phaseLight(1).sky);
assert.ok(phaseLight(2).room > phaseLight(1).room);
assert.ok(phaseLight(0).color[0] > phaseLight(2).color[0]);
