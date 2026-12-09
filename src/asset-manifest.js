// Bundled CC0 assets. All paths are same-origin, relative to index.html.
export const textureIds={plaster:'blue_plaster_weathered',brick:'brick_wall_005',concrete:'concrete_floor_worn_001',floor:'dark_wooden_planks',wood:'distressed_painted_planks',metal:'rusty_metal_sheet',roof:'rusty_metal_sheet',snow:'snow_02'};
export const textureKinds=['diff','nor_gl','arm'];
export const modelSpecs=[
 {id:'painted_wooden_chair_01',fallback:'chair',size:[.54,1.08,.56],all:true},
 {id:'wooden_table_02',fallback:'dining table',size:[1.95,.87,.96],preserve:['tin','label','bowl']},
 {id:'painted_wooden_cabinet',position:[-3.15,3.15,-1.65],size:[.86,1.9,.65],hide:['wardrobe','wardrobe seam']},
 {id:'painted_wooden_sofa',fallback:'sofa',size:[2.15,1.1,.94]},
 {id:'cardboard_box_01',position:[-4.1,-2.8,.22],size:[.45,.42,.46],hide:['storage carton'],hideNearest:true},
 {id:'russian_food_cans_01',position:[-4.9,.88,-.80],size:[.62,.24,.35]},
 {id:'pot_enamel_01',position:[-7.12,.93,-1.70],size:[.34,.32,.34],hide:['pot','lid']},
 {id:'barrel_stove',fallback:'wood stove',size:[.92,1.03,.82],preserve:['flue','pot','lid','glow']},
 {id:'metal_toolbox',position:[3.0,-1.92,-1.58],size:[.50,.34,.35]},
 {id:'armchair_01',position:[5.55,0,-.55],size:[.91,1.06,.92]}
];
export function texturePaths(id,kind){return ['./assets/polyhaven/textures/'+id+'/'+id+'_'+kind+'_1k.jpg']}
export function modelPaths(id){return ['./assets/polyhaven/models/'+id+'.glb']}
export function splitPath(url){const i=url.lastIndexOf('/')+1;return [url.slice(0,i),url.slice(i)]}
export async function available(url){try{const r=await fetch(url,{method:'HEAD',signal:typeof AbortSignal!=='undefined'&&AbortSignal.timeout?AbortSignal.timeout(6000):undefined});return r.ok&&!r.headers.get('content-type')?.includes('text/html')}catch{return false}}
