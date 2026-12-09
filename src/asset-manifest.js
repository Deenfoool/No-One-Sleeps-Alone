// Poly Haven assets are CC0. Local files win; public CDN is an optional upgrade.
export const textureIds={plaster:'plastered_wall',brick:'brick_wall_005',concrete:'concrete_floor',floor:'old_wood_floor',wood:'wood_table',metal:'rusty_metal_02',roof:'rusty_metal_sheet',snow:'snow_02'};
export const modelSpecs=[
 {id:'wooden_table_02',fallback:'dining table',size:[1.95,.85,.92]},
 {id:'wooden_crate_01',fallback:'wooden crate',size:[.72,.5,.5]},
 {id:'painted_wooden_chair_01',fallback:'chair',size:[.52,1.05,.55]},
 {id:'ArmChair_01',position:[5.5,0,-.55],size:[.95,1.12,.95]}
];
export function texturePaths(id,kind){return ['./assets/polyhaven/textures/'+id+'/'+id+'_'+kind+'_1k.jpg','https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/'+id+'/'+id+'_'+kind+'_1k.jpg']}
export function modelPaths(id){return ['./assets/polyhaven/models/'+id+'/'+id+'_1k.gltf','https://dl.polyhaven.org/file/ph-assets/Models/gltf/1k/'+id+'/'+id+'_1k.gltf']}
export function splitPath(url){const i=url.lastIndexOf('/')+1;return [url.slice(0,i),url.slice(i)]}
export async function available(url){try{const r=await fetch(url,{method:'HEAD',signal:AbortSignal.timeout?AbortSignal.timeout(6000):undefined});return r.ok&&!r.headers.get('content-type')?.includes('text/html')}catch{return false}}
