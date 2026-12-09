#!/usr/bin/env python3
"""Assets in 0.4.0 are checked into Git. Verify their presence rather than downloading outdated IDs."""
import pathlib
root=pathlib.Path(__file__).resolve().parents[1]/'assets/polyhaven'
models=list((root/'models').glob('*.glb'))
maps=list((root/'textures').glob('*/*.jpg'))
print(f'Bundled models: {len(models)}; texture maps: {len(maps)}')
raise SystemExit(0 if len(models)>=10 and len(maps)>=21 else 1)
