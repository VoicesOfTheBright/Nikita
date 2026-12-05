# Classic Warfare — RTS для Roblox

В проекте есть экономика в **Tix**, захват шахт и складов, сборщики (Harvester), цвета команд, бой юнитов и **боковая панель в стиле C&C3: Tiberium Wars** с вкладками, очередью производства и точками сбора.

## Что нового: интерфейс C&C3

Боковая панель (`StarterPlayerScripts/CNCSidebar.lua`) прижата к правому краю и состоит из:

- **Шапки фракции** с эмблемой и цветом команды.
- **Тактической карты** — точки захвата, постройки, юниты и персонаж в реальном времени.
- **Казны** — Tix, доход в секунду и число сборщиков.
- **Пяти вертикальных вкладок** (как в прототипе):
  1. **Постройки** — здания базы и производственные цеха.
  2. **Оборона** — турели, стены и ПВО.
  3. **Пехота** — обучение пехоты.
  4. **Наземная техника** — мастерские и танки.
  5. **Воздушная техника** — аэродромы, планеры и дирижабли.
- **Сетки кнопок 3×N** с ценой, подсказкой и рендером.
- **Очереди производства** из 5 слотов с прогресс-барами и отменой по ЛКМ.

### Цвет интерфейса зависит от фракции

| Фракция | Оформление |
|---|---|
| **Noobs** | синий по краям → зелёный в центре |
| **Guests** | красный по краям → чёрный в центре |

Палитра задаётся в `ReplicatedStorage/InterfaceTheme.lua` (`InterfaceTheme.Factions.Noobs` и `.Guests`). Меняйте `Edge`, `Inner`, `EdgeDeep`, `InnerDeep`, `Accent` — интерфейс перекрасится целиком, включая градиенты, вкладки, кнопки и подсказки.

### Рендеры для построек и юнитов

Разработчик может вставить рендер тремя способами (по приоритету):

1. **ID ассета прямо в данных типа:**
   ```lua
   BuildingTypes.NoobBarracks.Render = "rbxassetid://1234567890"
   UnitTypes.NoobKnight.Render = 1234567890
   ```
2. **Папка `ReplicatedStorage/Renders`**: положите туда `ImageLabel` (или `Decal`/`Texture`) с картинкой и назовите объект именем типа, например `NoobBarracks`. Панель сама найдёт его.
3. **3D-превью**: положите в `ReplicatedStorage/Renders` **Model** с именем типа. Кнопка покажет его во `ViewportFrame` (скрипты внутри модели удаляются, части фиксируются).

Если рендера нет, рисуется процедурная иконка категории и инициалы — панель остаётся рабочей без ассетов.

## Точка сбора (Rally Point)

1. Постройте производящее здание (казармы, мастерскую, аэродром и т.п.).
2. Нажмите **ЛКМ** по своей постройке — она подсветится, вокруг появится **круг цвета вашей команды** (`TeamColor`, не цвет фракции).
3. Нажмите **ПКМ** по земле внутри круга. Появится **флажок**, который виден **только владельцу** (он создаётся на клиенте владельца и не реплицируется другим игрокам).
4. Новые юниты выходят из постройки (перед дверью) и идут к флажку. Если враг ближе 34 studs — сначала вступают в бой.

Ограничения:

- Постройка должна принадлежать вам и иметь список `CanTrain`.
- Радиус установки флажка — `GameConfig.RallyRadius` (по умолчанию 55).
- Флаг можно переставлять сколько угодно раз.
- При уничтожении постройки флажок исчезает автоматически.

## Производство

- Юнит заказывается из вкладки панели, Tix списываются сразу.
- У каждой постройки своя очередь до 5 юнитов (`GameConfig.BuildQueuePerBuilding`).
- Время производства — поле `BuildTime` в `UnitTypes.lua`.
- Отмена слота в очереди возвращает Tix.
- Если постройка уничтожена, незавершённые заказы отменяются с возвратом Tix.
- Оборона (турели, ПВО) автоматически стреляет по ближайшим врагам; ПВО бьёт только авиацию.

## Экономика (без изменений)

- Единая валюта — **Tix**. Стартовый баланс: `350` (`ResourceConfig.StartingTix`).
- Все постройки и юниты стоят Tix.
- Баланс, доход и траты реплицируются через атрибуты игрока.

### Шахты
- Пассивно приносят владельцу **10 Tix/сек**.
- Захватываются присутствием персонажа или юнитов в радиусе 24 studs.
- Время захвата — 5 секунд непрерывного присутствия.

### Склады
- Запас **30 000 Tix**, до **3** сборщиков на склад.
- Сборщик выкачивает **15 Tix/сек** владельцу.
- При нуле склад получает статус **«Истощён / Empty»**, сборщики отвязываются.
- Пополнение **500 Tix/мин**.

### Сборщики (Harvester)
- Нанять — кнопка в HUD или клавиша **H**, стоимость 200 Tix.
- Свободный сборщик сам ищет ближайший активный склад владельца.
- Лимит — 6 сборщиков на игрока.

### Цвета команд
- До 8 игроков, 8 цветов.
- В **FFA** каждому игроку выдаётся уникальный цвет.
- В **Teams** Noobs — синие, Guests — красные.
- **Белый** — нейтральные точки и постройки.
- Круг точки сбора и флажок всегда используют цвет команды игрока.

## Управление

| Действие | Кнопка |
|---|---|
| Выбрать свою производящую постройку | **ЛКМ** по зданию |
| Поставить / перенести точку сбора | **ПКМ** по земле в круге |
| Начать размещение здания | **ЛКМ** по карточке во вкладке «Постройки»/«Оборона» |
| Построить здание | **ЛКМ** по земле |
| Отменить размещение / снять выбор | **ПКМ** или **Esc** |
| Отменить производство | **ЛКМ** по слоту очереди |
| Нанять сборщика | **H** |

## Файлы и классы объектов

### ReplicatedStorage (ModuleScript)
| Файл | Класс | Назначение |
|---|---|---|
| `GameConfig.lua` | ModuleScript | режимы, радиусы, лимиты |
| `Factions.lua` | ModuleScript | фракции и их списки |
| `BuildingTypes.lua` | ModuleScript | постройки, категории, `CanTrain` |
| `UnitTypes.lua` | ModuleScript | юниты, категории, `BuildTime` |
| `TeamColors.lua` | ModuleScript | цвета команд |
| `ResourceConfig.lua` | ModuleScript | экономика |
| `InterfaceTheme.lua` | ModuleScript | темы фракций, вкладки, рендеры |

### ServerScriptService
| Файл | Класс |
|---|---|
| `GameServer.lua` | **Script** |
| `BuildingService.lua` | **Script** |
| `UnitService.lua` | **Script** |
| `RoomService.lua` | **Script** |
| `MatchmakingService.lua` | **Script** |
| `ServerModules/RemoteSetup.lua` | **ModuleScript** |
| `ServerModules/TeamService.lua` | **ModuleScript** |
| `ServerModules/EconomyService.lua` | **ModuleScript** |
| `ServerModules/NodeService.lua` | **ModuleScript** |
| `ServerModules/HarvesterService.lua` | **ModuleScript** |
| `ServerModules/Visuals.lua` | **ModuleScript** |
| `ServerModules/RallyService.lua` | **ModuleScript** |
| `ServerModules/ProductionService.lua` | **ModuleScript** |

`ServerModules` — **папка** (Folder) внутри `ServerScriptService`.

### StarterPlayerScripts (LocalScript)
| Файл | Класс |
|---|---|
| `MainMenuClient.lua` | LocalScript |
| `MatchHUD.lua` | LocalScript |
| `NodeVisuals.lua` | LocalScript |
| `CNCSidebar.lua` | **LocalScript** — боковая панель C&C3 |

## Быстрый старт

1. Скопируйте папки `ReplicatedStorage`, `ServerScriptService`, `StarterPlayerScripts` в соответствующие сервисы Roblox Studio.
2. Проверьте классы объектов: `GameServer.lua`, `BuildingService.lua`, `UnitService.lua` — **Script**; файлы из `ServerModules` — **ModuleScript**; `CNCSidebar.lua` — **LocalScript**.
3. В `ReplicatedStorage/GameConfig.lua` укажите `GameConfig.MatchPlaceId`.
4. RemoteEvent-ы создаются автоматически в `ReplicatedStorage/Remotes` при старте `GameServer`.
5. Запустите матч. Папка `ResourceNodes` появится автоматически, вместе с ней — боковая панель.

### Своя карта точек захвата
По умолчанию 8 складов и 8 шахт расставляются кольцами вокруг центра (`0, 0, 0`). Чтобы использовать свои позиции:

1. Создайте в `workspace` папку `ResourcePoints`.
2. Положите в неё части с именами, содержащими `Mine`/`Warehouse` (или «Шахта»/«Склад»), либо задайте атрибут `NodeType` = `Mine` или `Warehouse`.
3. Точки будут созданы по позициям этих частей.

## Каталог построек и юнитов

### Постройки (вкладка «Постройки»)
| Noobs | Guests | Производит |
|---|---|---|
| Noob Hut | Guest Camp | — |
| Noob Barracks | Guest Barracks | пехоту |
| Noob Archery Range | Guest Forge | дальнюю пехоту |
| Noob Stable | Guest Stable | тяжёлую пехоту |
| Noob Workshop | Guest Foundry | наземную технику |
| Noob Aerodrome | Guest Aerie | воздушную технику |

### Оборона (вкладка «Оборона»)
| Noobs | Guests |
|---|---|
| Noob Tower | Guest Watchtower |
| Noob Palisade | Guest Barricade |
| Noob Flak Tower | Guest Flak Nest |

### Юниты
- **Пехота:** Recruit, Slinger/Hunter, Knight/Warden, Brute/Overseer.
- **Техника:** Kart/Wagon, Steam Tank/Ironclad.
- **Авиация:** Glider/Kite, Blimp/Zeppelin.

Все категории задаются полем `Category` в `UnitTypes.lua` и `BuildingTypes.lua`:
`Structures`, `Defense`, `Infantry`, `Vehicle`, `Aircraft`.

## Настройка баланса

```lua
-- ReplicatedStorage/ResourceConfig.lua
ResourceConfig.Mine.IncomePerSecond = 10
ResourceConfig.Warehouse.Capacity = 30000
ResourceConfig.Warehouse.RegenerationPerMinute = 500
ResourceConfig.Warehouse.MaxHarvesters = 3
ResourceConfig.Harvester.CostTix = 200
ResourceConfig.Harvester.GatherPerSecond = 15
ResourceConfig.Harvester.MaxPerPlayer = 6

-- ReplicatedStorage/GameConfig.lua
GameConfig.RallyRadius = 55
GameConfig.PlacementRange = 45
GameConfig.BuildQueuePerBuilding = 5
GameConfig.MapExtent = 420
GameConfig.AircraftAltitude = 10
```

## Важные замечания

- Баланс Tix хранится в памяти сервера и не сохраняется в DataStore.
- `RoomService` и `MatchmakingService` используют `TeleportService` и `DataStoreService`; в Studio без API-доступа создание комнаты может не сработать.
- Захват работает от персонажа и юнитов: персонаж даёт вес 2, каждый юнит — 1.
- В командном режиме союзники складывают силы и не мешают друг другу.
- При выходе игрока его точки становятся нейтральными, а сборщики и юниты удаляются.
- Старая панель обучения юнитов из `MatchHUD.lua` убрана — её заменила боковая панель `CNCSidebar.lua`. Список точек захвата перенесён влево, чтобы не перекрывать панель.
- Для проверки без телепортации просто запустите место с `GameServer`.

## Как быстро проверить

1. Запустите место: справа должна появиться панель с радаром, казной и пятью вкладками.
2. Захватите ближайшую шахту (подойдите к ней) — она даёт **10 Tix/сек**.
3. Во вкладке «Постройки» выберите **Noob Barracks** (350 Tix) и поставьте здание на землю.
4. Выберите вкладку «Пехота», закажите **Noob Recruit** — он появится в очереди внизу панели.
5. Нажмите **ЛКМ** по казарме: вокруг неё появится круг цвета вашей команды.
6. Нажмите **ПКМ** внутри круга: появится флажок «ТОЧКА СБОРА», видимый только вам.
7. Дождитесь окончания очереди — юнит выйдет из казармы и подойдёт к флажку.
8. Для техники постройте **Noob Workshop**, для авиации — **Noob Aerodrome**.

> Если не хватает Tix на первый юнит, подождите несколько секунд дохода с шахты
> или наймите сборщика (H) после захвата склада.

