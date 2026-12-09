// Multi-part props authored for the shelter; independent transform nodes for future upgrades.
export function furnish(B,scene,kit){
 const {box,cyl,m,flat}=kit;
 const dark=flat('black iron','#292f30',.3),pale=flat('old enamel','#9a9d8d'),red=flat('rust red','#733e32'),green=flat('olive paint','#525a43'),paper=flat('paper','#a99b78'),white=flat('dirty linen','#b5b2a3'),glass=flat('dark glass','#303b37',.15,.28),orange=flat('fire','#c46b32');orange.emissiveColor=B.Color3.FromHexString('#b34b16');
 const root=(name,x,y,z)=>{const n=new B.TransformNode(name,scene);n.position.set(x,y,z);return n};
 const b=(n,id,x,y,z,w,h,d,mat,rot=0)=>{const a=box(id,x,y,z,w,h,d,mat,n);a.rotation.z=rot;return a};
 const c=(n,id,x,y,z,diam,h,mat)=>cyl(id,x,y,z,diam,h,mat,n);
 const objects={};
 function table(name,x,y,z,w=1.75,d=.82){const n=root(name,x,y,z);b(n,'top',0,.82,0,w,.10,d,m.wood);for(const a of [-1,1])for(const q of [-1,1])b(n,'leg',a*(w/2-.13),.39,q*(d/2-.12),.11,.78,.11,m.wood);b(n,'brace',0,.23,-d/2+.12,w-.2,.09,.08,m.wood);return n}
 function chair(x,y,z){const n=root('chair',x,y,z);b(n,'seat',0,.45,0,.49,.08,.48,m.wood);for(const a of [-1,1])for(const q of [-1,1])b(n,'leg',a*.19,.22,q*.18,.055,.44,.055,m.wood);for(const a of [-1,1])b(n,'back post',a*.19,.72,-.2,.06,.58,.06,m.wood);b(n,'back',0,.88,-.2,.43,.18,.065,m.wood);return n}
 function shelf(x,y,z,w=1.4){const n=root('shelf',x,y,z);for(const a of [-1,1])for(const q of [-1,1])b(n,'upright',a*w/2,.95,q*.25,.055,1.9,.055,m.metal);for(const h of [.16,.65,1.14,1.63])b(n,'shelf board',0,h,0,w,.055,.6,m.wood);return n}
 function crate(x,y,z){const n=root('wooden crate',x,y,z);b(n,'body',0,.24,0,.68,.48,.48,m.wood);for(const a of [-1,1]){b(n,'rim',0,.24,a*.25,.72,.07,.045,m.wood);b(n,'rim',0,.46,a*.25,.72,.07,.045,m.wood);for(const q of [-1,1])b(n,'corner',q*.29,.24,a*.26,.08,.49,.05,m.wood)}return n}
 function bed(x,y,z){const n=root('iron bed',x,y,z);for(const a of [-1,1])for(const q of [-1,1]){c(n,'post',a*.49,.34,q*.93,.055,.68,m.metal);b(n,'rail',0,.33,q*.93,1.02,.06,.05,m.metal)}for(const a of [-1,1]){b(n,'side rail',a*.48,.30,0,.06,.09,1.95,m.metal);b(n,'head rail',a*.35,.49,-.93,.035,.28,.035,m.metal)}b(n,'mattress',0,.44,0,.94,.18,1.83,white);b(n,'blanket',0,.55,.19,.95,.07,1.38,m.cloth);b(n,'pillow',0,.58,-.65,.69,.13,.36,white);return n}
 function can(n,x,y,z){c(n,'tin',x,y,z,.10,.13,pale);c(n,'label',x,y,z,.102,.085,green)}
 function jerry(x,y,z){const n=root('jerry can',x,y,z);b(n,'tank',0,.22,0,.30,.44,.20,green);b(n,'handle',0,.47,0,.22,.07,.08,dark);c(n,'cap',.10,.48,0,.065,.05,red);return n}
 const stove=objects.stove=root('wood stove',-7.25,0,-1.7);b(stove,'iron case',0,.55,0,.83,.76,.63,dark);for(const a of [-1,1])for(const q of [-1,1])b(stove,'feet',a*.31,.11,q*.22,.08,.22,.08,dark);b(stove,'door',0,.55,.33,.62,.48,.06,m.metal);b(stove,'glass',0,.57,.37,.38,.28,.025,glass);b(stove,'glow',0,.52,.388,.29,.12,.02,orange);b(stove,'handle',.30,.55,.42,.06,.21,.08,dark);c(stove,'flue',0,1.95,-.10,.15,2.1,dark);c(stove,'pot',.13,1.04,0,.34,.23,m.metal);c(stove,'lid',.13,1.17,0,.38,.035,pale);
 const kitchen=objects.kitchen=table('dining table',-4.9,0,-.8,1.95,.92);chair(-6.1,0,-.65);chair(-3.65,0,-.65);for(let i=0;i<4;i++)can(kitchen,-.6+i*.24,.94,0);c(kitchen,'bowl',.52,.91,.18,.26,.08,pale);
 const ks=shelf(-2.95,0,-2.05,1);for(let i=0;i<5;i++)can(ks,-.39+i*.18,.75,.03);
 const bench=objects.workbench=table('workbench',3.65,-2.8,-1.5,2.35,.95);b(bench,'vise',.85,1.03,.22,.32,.32,.26,m.metal);for(let i=0;i<5;i++)b(bench,'tool',-.84+i*.23,.91,-.12,.07,.06,.34,dark,i*.16);
 const peg=root('tool board',3.65,-2.8,-2.3);b(peg,'board',0,1.68,0,2.25,.78,.09,m.wood);for(let i=0;i<7;i++)b(peg,'hand tool',-.8+i*.25,1.68,.09,.07,.42,.08,m.metal,i%2?.28:-.2);
 const gen=objects.generator=root('generator',6.05,-2.8,-1.6);b(gen,'engine',0,.38,0,.56,.45,.47,m.metal);b(gen,'fuel tank',0,.72,0,.78,.18,.54,red);b(gen,'panel',0,.41,.30,.75,.33,.10,dark);for(let i=0;i<3;i++)c(gen,'socket',-.23+i*.23,.42,.37,.07,.05,pale).rotation.x=Math.PI/2;for(const a of [-1,1])for(const q of [-1,1])b(gen,'tube frame',a*.45,.45,q*.34,.06,.90,.06,dark);for(const a of [-1,1])for(const h of [.05,.87])b(gen,'frame',0,h,a*.34,.96,.06,.06,dark);
 for(let i=0;i<3;i++)jerry(5.1+i*.36,-2.8,-.35);
 for(const x of [-7,-5.5,-4]){const n=shelf(x,-2.8,-1.95,1.2);for(let i=0;i<4;i++)can(n,-.4+i*.25,1.24,0);crate(x,-2.8,-.8)}
 const water=objects.water=root('water purifier',-3,-2.8,-.6);c(water,'barrel',0,.52,0,.63,1.04,green);c(water,'lid',0,1.06,0,.66,.05,m.metal);c(water,'filter',0,1.28,0,.31,.43,pale);b(water,'pipe',.38,1.12,0,.13,.11,.11,m.metal);c(water,'tap',.43,.68,0,.07,.21,m.metal);jerry(-2.8,-2.8,.22);
 const sofa=root('sofa',3.8,0,-1.5);b(sofa,'base',0,.35,0,2.1,.42,.86,m.cloth);b(sofa,'back',0,.84,-.35,2.1,.65,.25,m.cloth);for(const a of [-1,1])b(sofa,'arm',a*.98,.62,0,.26,.45,.9,m.cloth);for(const a of [-.54,0,.54])b(sofa,'seat',a,.59,.04,.52,.18,.62,m.cloth);table('low table',3.7,0,.15,1.2,.6).scaling.y=.58;
 const book=shelf(6.1,0,-2.02,1);for(let i=0;i<7;i++)b(book,'book',-.4+i*.13,.82,0,.10,.32,.25,i%2?paper:green);
 bed(-7,3.15,-1.18);bed(-5.4,3.15,-1.18);crate(-3.9,3.15,-1.6);shelf(-2.8,3.15,-2.0,.8);
 const med=objects.medical=table('medical table',2.4,3.15,-1.4,1.55,.8);b(med,'first aid box',-.3,1.03,0,.55,.35,.32,pale);b(med,'cross h',-.3,1.04,.17,.22,.05,.02,red);b(med,'cross v',-.3,1.04,.18,.06,.22,.02,red);for(let i=0;i<3;i++)c(med,'medicine bottle',.1+i*.16,.98,0,.09,.19,glass);
 const radio=objects.radio=table('radio table',5.7,3.15,-1.6,1.3,.65);b(radio,'receiver',0,1.05,0,.65,.32,.27,dark);b(radio,'dial',.12,1.1,.15,.28,.09,.02,pale);for(let i=0;i<5;i++)b(radio,'speaker',-.26+i*.065,1.04,.15,.025,.17,.02,m.metal);b(radio,'antenna',.25,1.52,0,.025,.75,.025,m.metal,-.3);chair(5.7,3.15,-.65);
 // The parked van is a custom prop, not an exact GAZ replica.
 const van=objects.van=root('utility van',10,0,-.40);b(van,'lower body',0,.75,0,3.75,.79,1.75,green);b(van,'cargo cabin',-.42,1.46,0,2.83,1.15,1.70,green);b(van,'cab',1.18,1.36,0,1.01,.92,1.70,green);b(van,'windscreen',1.59,1.60,0,.04,.55,1.43,glass);for(const q of [-1,1]){b(van,'side window',1.20,1.60,q*.86,.64,.50,.025,glass);b(van,'cargo seam',-.08,1.28,q*.86,.025,1.25,.025,dark);b(van,'handle',.64,1.26,q*.89,.16,.045,.035,dark);for(const x of [-1.25,1.25]){const tire=c(van,'tire',x,.37,q*.83,.72,.28,m.rubber);tire.rotation.x=Math.PI/2;const hub=c(van,'hub',x,.37,q*.99,.37,.045,m.metal);hub.rotation.x=Math.PI/2}}b(van,'front bumper',1.91,.54,0,.13,.19,1.82,dark);for(const q of [-1,1])b(van,'headlight',1.89,.91,q*.58,.06,.19,.28,pale);
 crate(8.15,0,-1.9);jerry(12.0,0,-1.8);crate(-3,6.3,-1.1);crate(3,6.3,-1.2);
 return objects;
}
