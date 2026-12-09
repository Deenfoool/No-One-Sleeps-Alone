# No One Sleeps Alone · PRE-ALPHA 0.4.0
Зимняя браузерная стратегия выживания, Babylon.js, GitHub Pages.

## Запуск
`python -m http.server 8000` в корне; http://localhost:8000. GitHub Pages: main / (root).

## Обновление 0.2.0
- Новое убежище в разрезе: подвал, два жилых этажа, чердак, гараж, лестницы, окна, заснеженная крыша, окружение.
- Восемь выбираемых зон, колесо мыши для масштаба, раздельные модели оборудования.
- Локальные процедурные текстуры дерева, штукатурки, бетона, кирпича, металла, ткани, снега и плитки; PBR-материалы. Внешние CC0 карты Poly Haven загружаются по возможности, с локальным резервом.
- Составные модели печи, кроватей, мебели, генератора, фильтра, радио, инструмента, канистр и условного фургона. Это собственные резервные модели. Дополнительно подключены четыре внешние текстурированные модели Poly Haven через glTF CDN (стол, ящик, стул, кресло); замена только после успешной загрузки.
- Симуляция и ключ localStorage сохранены от 0.1.0. Старый GLB сохранён для истории, новая сцена его не использует.

## Ограничения
Чердак и гараж пока визуальные зоны. Переходы персонажей мгновенные, анимаций нет. Фургон условный, не точная модель Соболя. Внешние URL и браузерный WebGL требуют реальной проверки. Игровая логика и баланс остаются прототипом.

## Visual overhaul 0.3.0
- Corrected gable, garage passage, foundation, roof details and room-specific dressing; local albedo and normal maps, optional CC0 replacements.
- Three lighting phases, lamp diffusers, snowfall and chimney smoke, optional ACES/FXAA/bloom, graphics quality switch.
- Articulated custom survivor silhouettes with idle/task animation and compact stat bars. No simulation or save schema changes.
- `python tools/fetch-assets.py` optionally downloads verified Poly Haven files into the local static asset tree. No downloaded binaries are included in this commit. Browser CDN assets can fail; procedural fallbacks remain active. Browser rendering and frame rate still need real-device validation.

## Asset pass 0.4.0
- 10 real textured, self-contained GLB prop files and seven 1K PBR material sets (21 JPEG maps) stored in the repository. No Poly Haven network calls for these bundled assets at runtime.
- Local prop importer fits meshes to authored placements, shares geometry/materials for repeated chairs, and preserves procedural fallbacks if import fails. 
- Live model/material counters and FPS, zoom/pan and camera reset. 
- No simulation or localStorage schema changes. The Babylon.js runtime still needs the CDN; actual browser rendering must be validated separately.
- npm test includes binary structure and asset manifest checks.

### Visual update 0.4.1

- Batched winter forest, tapered branches, snow-covered spruces, driveway tracks and frozen foundation strata.
- Distance fog, phase-dependent light colors, warm emissive lamps and contact occlusion.
- Snowfall masked over the shelter, world-space chimney smoke, high-DPI weather overlay and quality-dependent shadow filtering.

### Visual update 0.4.2

Five local CC0 winter parallax layers (Zuujis Snow Mountains) replace the distant procedural forest when all textures are ready. Each depth has independent camera displacement, aspect-correct cropping and phase-dependent tint. Near 3D terrain and shelter remain unchanged. The earlier landscape stays available as a loading/failure fallback.

### Visual update 0.4.3

Three selectable orthographic camera angles: left, front, right. The oblique views expose top and side surfaces while opening the camera-facing walls and trimming roof depth. Five more local CC0 models replace or supplement furniture; see ASSET_ROADMAP.md for the next asset categories.
