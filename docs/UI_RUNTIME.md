# Интерфейс — Post-Soviet Cinematic Survival
Утверждено 10 декабря 2026: мрачный кинематографичный минимализм, общий графитовый интерфейс, грязно-белый текст, приглушённый красный/янтарный/зелёный/холодный акцент. Прямоугольные кнопки, читаемая кириллица, никаких стеклянных карточек. Главный экран временно использует два пользовательских PNG из assets/ui: backgrounds/main_menu.png (фон cover) и logo/nosa_logo.png (прозрачный логотип). Сохранять оригиналы. Затем заменить только слой фона на живую 3D-сцену. Новые изображения для остальных окон не обязательны: унифицированная тема и реальные данные важнее декораций.
## Главное меню
project.godot запускает scenes/ui/main_menu.tscn. scripts/ui/survival_theme.gd создаёт единый Theme с обычными/hover/pressed/disabled/focus стилями, палитрой и помощниками. menu_gradient.gdshader затемняет левую часть, оставляет дом читаемым. Временный шрифт Godot; Oswald/PT Sans/Roboto Mono надо отдельно подключить с лицензиями. Анимации кнопок, звук, окончательная типографика ещё не готовы. 
Главное меню → параметры (seed) → генерация четырёх персонажей из StartingRoster → выбор дома → подтверждение. Группа, навыки, биография и черты реальные; ролл независимый. Вместо 3D-preview отображается временный портрет из атласа. available_houses заполняет будущий контроллер (id/title), campaign_available включает финальную кнопку только при готовой кампании. campaign_requested(seed,profiles,house_id) передаёт выбранное. Continue/Load отключены, пока нет сохранений. Меню ставит GameClock на тактическую паузу; при старте игры контроллер должен выставить время и снять паузу. Технический bootstrap сохранён отдельно, не является кампанией.
Настройки: разрешение окна, полноэкранный режим, VSync, громкость Master/Music/Effects/Ambient; сохраняются в user://settings.cfg после Apply. Бусы создаются при необходимости, сцена должна правильно назначать аудиопотоки. Управление отображается по GDD, переназначение и качество рендера пока не подключены. Settings и остальные страницы используют общую тему.
## Игровой интерфейс
scenes/ui/gameplay_ui.tscn — самостоятельный Control для CanvasLayer. Контроллер передаёт update_hud(stock,actors,clock_text,temperature,days_left,task_text,selected_ids). actors: [{id,name,health,task,critical,portrait:Texture2D (опционально)}]. Нижний HUD: ресурсы, центральные карточки персонажей и время, задания/скорость/карта/журнал/меню справа. 12 оригинальных монохромных SVG ресурсов (assets/ui/icons/resources) с количеством под иконкой; портреты передаются из сцены. Не добавлять постоянных кнопок инвентаря/строительства/радио. Персонажи кликабельны, Ctrl для группового выбора, повторный клик центрирует камеру через сигнал. Контроллер должен подключить клавиатурное управление и сигналы.
Окна: show_dossier(profile,state,relations) семь показателей и травмы; show_inventory(stock,title) только из физического склада; show_map(locations,actors) только известные точки и доступные участники (id/name/available); show_journal(events) только известные события (time/text); show_pause(can_save,can_load); show_loading(message,progress,kind); show_context(actor,title,actions,at) с реальным action_id, label, minutes, enabled, reason. Контекстное окно передаёт action_requested(actor,id,append); Shift добавляет в очередь; UI не выполняет действие самостоятельно. Карта содержит художественный фон района и список известных локаций; фактические координаты и маршруты ещё не подключены. Окно паузы и сохранения лишь сигналы запросов, настройки открывает контроллер. Не показывать секретные данные локаций/врагов. Реальные 3D-модели персонажей, модели домов, географические привязки карты, дополнительные инвентарные иконки и игровые привязки ещё отсутствуют. Все окна должны использовать один Theme.
## Проверка
После импорта Godot запустить tests/test_ui.gd и основное меню. Проверить 1280×720, 1920×1080, 2560×1440, масштабирование, кириллицу, все кнопки, выход, возвраты, настройки и видимость логотипа. Тесты написаны, не запускались в текущей среде. Не считать макеты игровых окон завершённой интеграцией.

Подробности переноса ассетов и портретов см. UI_ASSETS.md.

## DEV 0.0.11
Главное меню теперь запускает явно обозначенный технический полигон, Continue/Load открывают локальный слот, окна связаны с реальными данными. См. PREVIEW_SESSION.md; прежние ограничения относятся к финальной кампании.

DEV 0.0.12: полноценные окна списка слотов, ручное/автосохранение, загрузка, удаление, подтверждения. См. SAVE_SYSTEM.md.


### 11 декабря: читаемость и камера
База 1920×1080, canvas_items/expand, полноэкранный режим по умолчанию для новых настроек. Системный MSDF-шрифт (Roboto Condensed при наличии, иначе PT Sans/Segoe UI/Arial/DejaVu Sans); сторонние бинарники не добавлены. Масштаб 75–150% в графических настройках; длинные меню и группы HUD прокручиваются при нехватке пространства. HUD 210 логических px, 40 px иконки, 26 px числа, 208×136 карточки. Старый 720p default мигрирует при чтении конфигурации.
Проверки добавлены в tests/test_ui.gd; визуальное сравнение и headless CI требуют фактического запуска.


### 11 декабря — Cinematic UI
Единая nine-slice тема металлических кнопок и панелей, встроенные шрифты OFL с MSDF, звуки CC0 через Effects, анимированный снег/дымка/параллакс, настройка отключения движения, переходы страниц и реальная доступность продолжения. Тема используется меню и HUD. Не добавлены музыкальная дорожка, ветер и окончательный 3D-фон; визуальный контроль на устройстве ещё нужен.


### 11 декабря — зимний звук
Soundscape autoload: menu/home/site context, persistent real-time audio, fade between contexts, menu loop, gameplay music with periods of silence, wind intensity based on weather, indoor low-pass and attenuation, randomized gust envelope every 15–45 seconds. Only three volume controls: Master, Music, Effects; internal Wind bus sends to Effects, no independent ambient setting. Audio preview live; Apply saves, Back restores persisted values. Site reuses menu score until a separate track is available. Tests added for import, wind intensity and bus routing; real playback and CI not yet verified.


## 12.12.2026 — HUD по утверждённому референсу и камера дома
`ReferenceHudView` отвечает за представление поверх существующих сигналов `GameplayUI`: шесть ресурсов в одну строку, четыре крупные карточки, приподнятая полоса времени/погоды/эвакуации, Задания/Карта/Журнал, Пауза и ×1/×2/×4. Координаты нормализованы от 1672×941; нижняя полоса 173 px при исходной ширине. Длинные группы прокручиваются горизонтально, полные имена/задачи/здоровье доступны в подсказках. Цифры, портреты и состояния берутся из симуляции; значения с референса не подставляются. Дополнительные ресурсы перечислены в подсказках. Дом/Строительство/Контакты/Совет доступны через Esc. Обучение сохранено.

`ReferenceHudSkin` использует отдельные авторские SVG, воспроизводимые `tools/create_reference_hud_assets.py`; текущие модальные окна сохраняют прежнюю тему. Источник композиции и происхождение искусства: `assets/ui/reference_hud/README.md`. `ReferenceTimePlaque` рисует приподнятую металлическую плашку. Изображение референса не накрывает игровой экран.

`ReferenceHouseCamera` задаёт низкую перспективу с небольшим боковым смещением для авторского одноэтажного дома; геометрия дома не изменяется. Панорамирование WASD, колесо и двойной щелчок по портрету сохранены. `view.framing_version=2` мигрирует прежний ракурс один раз; новые сохранения восстанавливают позицию, поворот и FOV. Возврат с вылазки восстанавливает домашний ракурс, камера вылазки не меняется. Старые дома сохраняют свою камеру.

Статус: реализовано, тесты геометрии HUD/живых данных/сигналов/большой группы/фокуса/ограничений zoom и сохранения камеры добавлены в `test_ui.gd` и `test_cottage_actions.gd`. Визуальный просмотр Forward+ выполнен на 1600×900. Ручная приёмка владельцем ожидается: структура HUD повторяет референс, изображения портретов и фактический одноэтажный дом остаются игровыми, полное попиксельное совпадение не заявляется. База коммита 6a132ff, изменения локальные без коммита.

Проверка 12.12 завершена: импорт Godot 4.7.2 и общий прогон — 38/41; прежние сбои `test_action_ai`, `test_dialogue_content`, `test_recruitment` сохраняются. После последней настройки положения камеры и вертикального выравнивания ресурсов отдельно повторены `test_ui` и `test_cottage_actions`: failures=0, без SCRIPT ERROR/ERROR. Фактический снимок Forward+ 1600×900: `work/reference-hud-runtime.png`; логи `work/reference-hud-final-ui.log`, `work/reference-hud-final-cottage_actions.log`, `work/reference-hud-regressions/`. Игра оставлена открытой. Ручная приёмка и CI не подтверждены.


## 15.12.2026 — usability correction
- Click on the full projected character/capsule, selected characters have a world-space ring. Ctrl-click adds/removes group members. Right-click on floor in the cottage directly issues walk, Ctrl+RMB run, Alt+RMB crouch; Shift queues. Context menus retain object actions and have a close button, Escape and outside-click dismissal.
- Centered, bounded modal windows; compact contextual actions; restrained shared charcoal theme, clearer portrait cards with live health bars, labeled resources and visible pause/resume state. Settings centered with real interface options, character creation retains 3D inspection and individual reroll.
- Source mesh defects, garment fit, and house art/detail require visual Blender/Godot review; not declared fixed. Local/CI visual validation pending.


## 16.12.2026 — consolidated UI polish pass
Scope: existing player-facing screens; no new gameplay rules, assets, save schema or input bindings. The approved bottom HUD and object-based interaction stay unchanged. Acceptance: readable FHD and alternate viewport layouts, actionable failure feedback, genuine simulation data, original command contracts, import/headless and visual playthrough.
- Modal/context close controls and focus scrolling; shared field focus, primary and destructive button states. HUD condition icons/strips, resource scrolling, selected pause and live task panel (update visible content only if displayed data changes).
- Inventory: weight limits, selected stack mass, status badges and drag preview. Load colors are presentation only: amber at 80%, red at full capacity. Shared item presentation also used by shelter stock.
- Construction: exact missing materials, route and actor blockers, work progress. Stations: condition color and specific recipe deficits; preserve original rejection reason.
- Duty matrix: numeric priorities, explicit disabled state, zero stock warning. Expedition planner: visible reason for disabled departure, member count, free capacity, trip progress.
- Main menu, character creation and settings: keyboard focus scrolling, narrow layout stacks columns (settings <950 logical px; roster <1150). Journal clear/search, unknown dossier vitals no longer show an empty bar as if measured.
- Regression coverage added to tests/test_ui.gd, including earlier 15.12 changes. Existing signals and IDs retained.
Verification: code through e7d4921 is committed. Local Godot binary and repository clone unavailable in this execution environment (DNS/network restricted); push workflow query for ebd405d returned no runs. No new import, headless or rendered results confirmed. Status: implemented but unverified. Run python3 tools/check_godot.py with Git LFS objects present, then manual FHD/720p/ultrawide and 75–150% UI-scale walkthrough (menu, roster, settings, shelter, tasks, duties, inventory/drag, construction, stations, map, journal, save/load, Escape/keyboard). Do not mark visual acceptance or release-ready until this succeeds.
