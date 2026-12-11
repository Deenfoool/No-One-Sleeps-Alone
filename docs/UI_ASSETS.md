# Художественные ресурсы интерфейса
Оригиналы владельца перемещены из корня без изменения бинарных данных.
- assets/ui/logo/nosa_logo.png — логотип.
- assets/ui/backgrounds/main_menu.png — дом в метели.
- assets/ui/maps/winter_city.png — художественная карта района; не географическая схема реальных сцен.
- assets/ui/loading/{bus,city,forest,checkpoint}.jpg — фоны загрузки, выбираются по аргументу kind.
- assets/ui/portraits/atlases/{male,female}.png — два исходных атласа, каждый 4 столбца × 6 строк.
PortraitCatalog присваивает стабильный ID вида male/young_01. Возраст 18–25 / 26–35 / 36–49 / 50–65, по шесть лиц каждой группы и пола. Порядок ячеек слева направо, сверху вниз, группы по шесть подряд. Это предварительная художественная классификация, не точное определение возраста по фотографии. PortraitLibrary создаёт отдельную AtlasTexture для каждого ID, используя фактический размер изображения. Без масштабирования и повторной генерации. Ролл профиля получает ID, StartingRoster исключает дубли внутри группы и по возможности предыдущий портрет при перебросе. ID хранится в appearance.portrait_id и входит в snapshot. Не зависит от профессии; параметры будущей 3D-модели пока не синхронизированы с лицом.
Главное меню показывает временный портрет вместо отсутствующей 3D-модели. GameplayUI принимает portrait_id или реальный Texture2D (имеет приоритет); досье читает ID из appearance. Карта отображает фон; координаты меток и интерактивные маршруты предстоит подключить из контроллера. Фон сам по себе не задаёт пути и места. Загрузка использует указанный kind, по умолчанию forest.
Если нужны 48 физически раздельных PNG из оригиналов репозитория: pip install Pillow; python tools/extract_portraits.py. Godot не требует Python и использует оригинальные атласы. Отдельные PNG не дублируются в Git. Проверить импорт и визуальную обрезку исходных PNG в Godot; тесты написаны, запуск не подтверждён.


### 11 декабря — Cinematic UI
Подключены Roboto Condensed и Oswald из google/fonts (OFL 1.1, полные лицензии рядом с TTF). Kenney Interface Sounds, click_002.ogg и switch_001.ogg (CC0), оригинал https://kenney.nl/assets/interface-sounds, зеркало https://github.com/GeorgeQLe/assets-sfx-ui. SVG metal_{normal,hover,active,disabled,panel,danger} — собственные процедурно составленные текстуры проекта, не скачанные PBR. Снег, туман, зерно и параллакс — собственные CanvasItem shaders, без внешних изображений. Исходные фон и логотип сохранены.


### 11 декабря — зимний звук
- assets/audio/ambience/wind.ogg — wind1, Luke.RUSTLTD, CC0, https://opengameart.org/content/wind1 ; OGG loop from https://github.com/BrenoBertucci/Terrarium/blob/main/assets/audio/wind.ogg (source SHA 2025cb481e33d668a044a76ee801868235d6e35c). Attribution record: https://github.com/BrenoBertucci/Terrarium/blob/main/assets/audio/CREDITS.md .
- assets/audio/music/menu.ogg — Dark Shrine Loop, qubodup remix of yd, CC0, https://opengameart.org/content/dark-shrine-loop ; mirror https://github.com/euuuuuuan/moonshard-warden-public/blob/main/src/assets/ambient/oga-dark-shrine.ogg (SHA b204531a6832f6e4f1ba715f4fc96b8fd764fb8a).
- assets/audio/music/home.ogg — Cathedral in the forest (ambient loop), congusbongus, CC0, https://opengameart.org/content/cathedral-in-the-forest-ambient-loop ; mirror https://github.com/euuuuuuan/moonshard-warden-public/blob/main/src/assets/ambient/oga-cathedral-forest.ogg (SHA ce5461379fb6e328eca8bb9f366ba253b9768522). Music license record: https://github.com/euuuuuuan/moonshard-warden-public/blob/main/LICENSES.md .
CC0 legal text: https://creativecommons.org/publicdomain/zero/1.0/ . The original requested Long Winter and separate blizzard samples were not retrievable; alternative licensed recordings were copied, not acoustically auditioned. Gust layer uses same wind sample with independent pitch/offset/envelope.
