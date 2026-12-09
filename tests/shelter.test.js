import assert from 'node:assert/strict';
import {rooms,levels,roomById,actorPosition} from '../src/shelter-layout.js';
import {modelSpecs} from '../src/shelter-external.js';
import {specs,random} from '../src/shelter-materials.js';
assert.equal(rooms.length,8);assert.equal(new Set(rooms.map(r=>r.id)).size,8);
for(const id of ['kitchen','workshop','storage','bedroom','medical','living']){const r=roomById(id);assert.equal(r.id,id);assert.ok(levels.includes(r.y));for(let i=0;i<5;i++){const [x,y,z]=actorPosition(r,i);assert.ok(x>r.x-r.w/2&&x<r.x+r.w/2);assert.equal(y,r.y);assert.ok(Math.abs(z)<2.7)}}
assert.equal(roomById('unknown').id,'living');assert.equal(modelSpecs.length,10);assert.ok(Object.keys(specs).length>=8);assert.equal(random(42)(),random(42)());
console.log('Shelter layout tests passed');
