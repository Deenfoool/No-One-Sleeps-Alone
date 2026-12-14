"""Author scalable, deterministic HUD art from the owner's reference composition."""
from pathlib import Path
import random
OUT=Path(__file__).resolve().parents[1]/'assets/ui/reference_hud'
OUT.mkdir(parents=True,exist_ok=True)
def skin(name,active=False,button=False):
 r=random.Random(741);w,h=320,160
 s=[f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}"><defs><linearGradient id="metal" x2="0" y2="1"><stop stop-color="#34322e"/><stop offset=".24" stop-color="#272725"/><stop offset="1" stop-color="#181b1a"/></linearGradient></defs>']
 s+=[f'<rect x="1" y="1" width="318" height="158" rx="8" fill="#090c0b" stroke="{ "#705633" if active else "#504b3f"}" stroke-width="2"/>', '<rect x="5" y="5" width="310" height="150" rx="5" fill="url(#metal)" stroke="#717064" stroke-opacity=".25"/>','<path d="M8 152H312V8" fill="none" stroke="#030605" stroke-width="1.3"/>']
 for _ in range(2200):
  x,y=r.uniform(8,312),r.uniform(8,152);alpha=r.uniform(.05,.24)
  s.append(f'<circle cx="{x:.2f}" cy="{y:.2f}" r="{r.uniform(.25,1.1):.2f}" fill="{r.choice(["#a89c7e","#090b09","#73583b"])}" opacity="{alpha:.3f}"/>')
 if active:
  for inset,alpha,width in [(3,.16,8),(5,.25,5),(7,.5,2),(8,.95,1.3)]:
   s.append(f'<rect x="{inset}" y="{inset}" width="{w-2*inset}" height="{h-2*inset}" rx="5" fill="none" stroke="#efb860" stroke-width="{width}" opacity="{alpha}"/>')
 if not button:
  for x,y in [(10,10),(310,10),(10,150),(310,150)]:s.append(f'<circle cx="{x}" cy="{y}" r="2.3" fill="#0c100d" stroke="#635d4c" stroke-width=".7"/>')
 s.append('</svg>');(OUT/(name+'.svg')).write_text(''.join(s),encoding='utf-8')
for name,active,button in [('panel',False,False),('card',False,True),('selected',True,True),('button',False,True),('button_hover',True,True)]:skin(name,active,button)
icons={
 'clock':'<circle cx="16" cy="16" r="11" fill="none"/><path d="M16 8v8l5 3" fill="none"/>',
 'temperature':'<path d="M13 6a3 3 0 0 1 6 0v13a6 6 0 1 1-6 0Z" fill="none"/><path d="M16 10v13" fill="none"/><circle cx="16" cy="24" r="2.5"/>',
 'bus':'<rect x="4" y="6" width="24" height="19" rx="3" fill="none"/><path d="M5 15h22M12 7v8M21 7v8" fill="none"/><circle cx="9" cy="26" r="2.5"/><circle cx="23" cy="26" r="2.5"/>',
 'tasks':'<rect x="7" y="6" width="20" height="24" rx="1" fill="none"/><rect x="13" y="3" width="8" height="5" rx="1" fill="none"/><path d="M11 13h2m4 0h6M11 19h2m4 0h6M11 25h2m4 0h6" fill="none"/>',
 'map':'<path d="M16 30S5 19 5 12a11 11 0 0 1 22 0c0 7-11 18-11 18Z"/><circle cx="16" cy="12" r="4" fill="#292b25" stroke="none"/>',
 'journal':'<path d="M16 8Q9 3 2 6v22q7-3 14 2 7-5 14-2V6q-7-3-14 2Zm0 0v22" fill="none"/>',
 'pause':'<rect x="8" y="5" width="5" height="22" rx=".4"/><rect x="19" y="5" width="5" height="22" rx=".4"/>',
 'play':'<path d="m9 4 19 12L9 28Z"/>',
 'hammer':'<path d="m4 28 3 3L22 15l-4-4Z"/><path d="m12 6 7-5 12 11-4 4-5-3-3-5-4 2Z"/>',
 'bed':'<path d="M3 9v20M3 22h26v7M4 13h8v8H4M14 16h13l2 5H14Z" fill="none"/>',
 'cross':'<path d="M12 3h8v9h9v8h-9v9h-8v-9H3v-8h9Z"/>',
 'meal':'<path d="M2 14h25c-1 10-5 13-12 13S4 24 2 14Z"/><path d="m18 13 9-11" fill="none"/>',
 'water':'<path d="M16 2C14 9 5 16 5 21a11 11 0 0 0 22 0C27 16 18 9 16 2Z"/>',
 'medicine':'<rect x="3" y="9" width="26" height="20" rx="2"/><path d="M12 9V4h8v5" fill="none"/><path d="M13 14h6v4h4v5h-4v4h-6v-4H9v-5h4Z" fill="#252822" stroke="none"/>',
 'boards':'<path d="m3 13 18-9 9 5-18 9Zm0 6 9 5 18-9M3 25l9 5 18-9M12 18v12" fill="none" stroke-width="3"/>',
 'fuel':'<path d="M8 6h13l7 6v17H5V9Zm4 0V2h9v4M9 10l14 14m0-14L9 24" fill="none" stroke-width="2.4"/>',
 'ammo':'<path d="M4 29V11l3-7 3 7v18Zm10 0V11l3-7 3 7v18Zm10 0V11l3-7 3 7v18Z"/><path d="M4 19h6m4 0h6m4 0h6" stroke="#292b25" fill="none"/>'}
for name,paths in icons.items():
 (OUT/(name+'.svg')).write_text('<svg xmlns="http://www.w3.org/2000/svg" width="40" height="40" viewBox="0 0 32 32" fill="#c4bda5" stroke="#c4bda5" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round">'+paths+'</svg>',encoding='utf-8')
