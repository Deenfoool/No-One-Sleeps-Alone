# No One Sleeps Alone · PRE-ALPHA 0.3.0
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
