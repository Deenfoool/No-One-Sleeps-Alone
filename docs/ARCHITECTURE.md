# Архитектура — утверждённое направление
Godot 4, GDScript, Forward+, Blender, GitHub. Раздельные симуляция, отображение, управление, данные и тесты. Графический дом не требуется для тестов поведения.

## Структура
- assets/{characters,environment,furniture,textures,audio,ui}: модели и материалы, атрибуция.
- scenes/{world,characters,objects,ui}: сцены Godot.
- scripts/core: время, тактическая пауза, скорость, координация.
- scripts/characters/{needs,personality,health,relationships,memory,ai}: модель состояния и логика людей.
- scripts/commands: выбор, очередь и исполнение приказов.
- scripts/interaction: доступные действия объектов, точки взаимодействия, резервирование.
- scripts/{inventory,construction,combat,zombies,events,story,saving}: будущие отдельные системы.
- resources: данные персонажей, профессий, черт, событий и предметов.
- tests: headless-проверки логики.
- docs: канон, архитектура, дорожная карта, UI и вступление.

Планируемые средства: NavigationAgent3D, NavigationRegion3D, NavigationLink3D для лестниц при необходимости; RayCast3D/пространственные запросы для указателя; Area3D; AnimationTree; Control и CanvasLayer; AudioStreamPlayer3D; Camera3D/Path3D/AnimationPlayer для вступления. Состояние игры не привязано к анимациям. Сохранять идентификаторы сущностей, параметры и память, состояние времени, действия и события; формат сохранений пока открыт.

## Текущее содержимое
Минимальный project.godot, техническая сцена, автозагрузка GameClock и Controls, базовый тест часов. Ввод зарегистрирован программно при запуске. Реально подключены только пауза и скорости в debug-сцене; остальные действия пока имена в InputMap. Пауза останавливает GameClock и зависимую от его минут симуляцию потребностей при подключённом адаптере. Стартовое время и скорость минут условны.
Добавлен независимый от сцен генератор SurvivorProfile / SurvivorGenerator / StartingRoster, каталоги TraitCatalog и BackgroundCatalog; тесты написаны, но не запущены. Добавлены SurvivorState, NeedsContext, NeedsBalance, NeedsSimulation, HealthCondition и SurvivorSimulation (адаптер GameClock). Подключение к будущей кампании явное, визуальные входы и действия ещё отсутствуют. Нет готового дома, полноценного AI, катсцены, HUD, навигации и сохранений. Документация отделяет утверждённое от предложений. Пустые директории зафиксированы через .gitkeep.

Добавлены SocialSimulation, MemoryBook, SocialEventCatalog. Социальная симуляция подключена к SurvivorSimulation и игровому времени, хранит направленные мнения и историю, выдаёт производный grief_penalty для сна/работы. Реальные игровые события и восприятие ещё не подключены; API описан в SOCIAL_SIMULATION.md.

Добавлены ActionController, UtilityPolicy, ActionOffer, OrderQueue и ReservationTable. AI включается явно на пешку, получает возможности из мира, выбирает действие и требует подтверждения прибытия/результата. Подключён к SurvivorSimulation после тика потребностей. Реальное выполнение в сцене ещё не реализовано. См. AI_RUNTIME.md.

Добавлены Stockpile, ItemCatalog, RecipeCatalog, WorldObject, ShelterState, ShelterActions и ShelterRuntime. Среда обновляется до потребностей по before_survivor_tick; подтверждённые результаты AI выполняются атомарно. Реальная навигация, физический инвентарь, строительные сцены и визуальные адаптеры ещё отсутствуют. См. SHELTER_RUNTIME.md.

Добавлены InfectedState, InfectedPerception, CombatSimulation и CombatRuntime. Восприятие и контакт задаёт сцена, результат боя изменяет логические состояния; after_world_tick обновляет угрозу и предложения до потребностей и AI. См. COMBAT_RUNTIME.md. Директор и распространение шума ещё не реализованы.

Добавлены LocationState, LocationCatalog, ExpeditionSimulation, EventDirector и WorldRuntime. Путь абстрактный, на месте SiteState и SiteActions используют общий AI и отдельный CombatSimulation; участники исключены из локального AI/боя дома. Груз доставляется однократно при подтверждении возвращения. Директор использует факты среды и существующих заражённых; не спавнит их. См. WORLD_RUNTIME.md.

SiteState хранит контейнеры, среду, предметы и заражённых независимо от визуальной сцены. Scene path и стабильные маркеры связывают Blender-модули и игровой мир; см. BLENDER_MODULAR_KIT.md. Автоматический поиск и случайные травмы удалены.

WeatherSimulation и WeatherRuntime обновляют общую погоду на weather_tick до ShelterRuntime; WorldRuntime копирует климат на внешние локации. WeatherVisual — отдельный адаптер освещения/частиц/ветра. См. WEATHER_RUNTIME.md.

UI: main_menu.tscn теперь стартовая сцена. SurvivalTheme, MenuArt, UISettings и MainMenu — независимая оболочка; GameplayUI принимает известные данные и отправляет сигналы, не меняет симуляцию напрямую. См. UI_RUNTIME.md. Bootstrap оставлен для диагностики.

PreviewSession — временный адаптер существующих модулей с собственными часами и движением по точкам; PreviewGame — 3D-представление из примитивов и связка UI. SessionLaunch хранит локальный replay-слот; это не финальный формат сохранения кампании. См. PREVIEW_SESSION.md.

SessionSnapshot сериализует явные поля существующих симуляций и восстанавливает ссылки на актёров; SlotStore управляет двоичными checkpoint-файлами, SessionLaunch проверяет отдельный экземпляр перед сохранением/сменой сцены. См. SAVE_SYSTEM.md. Старый replay поддержан только как миграционный путь.


### 11 декабря: читаемость и камера
Реализованы правки FHD/MSDF, нижнего HUD и низкой перспективной камеры в scripts/ui/shelter_camera.gd; прежний вид в сохранениях мигрирует без изменения симуляции. Технический одноэтажный полигон не является финальной моделью дома.
Проверки добавлены в tests/test_ui.gd; визуальное сравнение и headless CI требуют фактического запуска.


### 11 декабря — Cinematic UI
Единая nine-slice тема металлических кнопок и панелей, встроенные шрифты OFL с MSDF, звуки CC0 через Effects, анимированный снег/дымка/параллакс, настройка отключения движения, переходы страниц и реальная доступность продолжения. Тема используется меню и HUD. Не добавлены музыкальная дорожка, ветер и окончательный 3D-фон; визуальный контроль на устройстве ещё нужен.


### 11 декабря — зимний звук
Soundscape autoload: menu/home/site context, persistent real-time audio, fade between contexts, menu loop, gameplay music with periods of silence, wind intensity based on weather, indoor low-pass and attenuation, randomized gust envelope every 15–45 seconds. Only three volume controls: Master, Music, Effects; internal Wind bus sends to Effects, no independent ambient setting. Audio preview live; Apply saves, Back restores persisted values. Site reuses menu score until a separate track is available. Tests added for import, wind intensity and bus routing; real playback and CI not yet verified.
