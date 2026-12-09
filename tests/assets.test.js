import assert from 'node:assert/strict';
import {readFileSync} from 'node:fs';
import {textureIds,textureKinds,texturePaths,modelSpecs,modelPaths} from '../src/asset-manifest.js';
const read=p=>readFileSync(new URL('../'+p.replace(/^\.\//,''),import.meta.url));
for(const id of new Set(Object.values(textureIds)))for(const kind of textureKinds){const b=read(texturePaths(id,kind)[0]);assert.equal(b.readUInt16BE(0),0xffd8);assert.equal(b.readUInt16BE(b.length-2),0xffd9)}
for(const {id} of modelSpecs){const b=read(modelPaths(id)[0]);assert.equal(b.toString('ascii',0,4),'glTF');assert.equal(b.readUInt32LE(4),2);assert.equal(b.readUInt32LE(8),b.length);const len=b.readUInt32LE(12);assert.equal(b.toString('ascii',16,20),'JSON');const g=JSON.parse(b.toString('utf8',20,20+len));assert.ok(g.meshes?.length);assert.ok(g.materials?.length);assert.ok(g.images?.length);assert.ok(g.images.every(x=>!x.uri||x.uri.startsWith('data:')));assert.ok(g.buffers.every(x=>!x.uri||x.uri.startsWith('data:')))}
console.log('Bundled GLB/JPEG file checks passed');

for(const i of [1,2,3,4,5]){const b=read('./assets/backgrounds/snow-mountains/'+i+'.png');assert.equal(b.subarray(0,8).toString('hex'),'89504e470d0a1a0a');assert.ok(b.readUInt32BE(16)>0);assert.ok(b.readUInt32BE(20)>0);assert.equal(b.toString('ascii',b.length-8,b.length-4),'IEND')}
console.log('Winter background PNG checks passed');
