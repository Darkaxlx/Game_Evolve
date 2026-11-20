# 🌐 Синглтоны и глобальные менеджеры (Autoloads)

Проект использует архитектуру глобальных менеджеров на базе шины событий **EventBus**. В `project.godot` зарегистрировано 15 автозагружаемых узлов:

```mermaid
graph TD
    EB["EventBus (Центральная шина событий)"]
    
    GS["GameState<br/>Состояние, время, фазы"]
    CDB["ContentDB<br/>Реестр .tres ресурсов"]
    Econ["Economy<br/>Кошелек, курсы, баланс"]
    Evol["Evolution<br/>Экипировка, сокеты, части"]
    SM["SaveManager<br/>Сохранение в JSON / LocalStorage"]
    OP["OfflineProgress<br/>Симуляция дохода оффлайн"]
    TM["TimeManager<br/>Игровое время и таймеры"]
    Unl["Unlocks<br/>Условия открытия контента"]
    Upg["Upgrades<br/>Уровни и покупки улучшений"]
    Mut["Mutations<br/>Выбор и драфт мутаций"]
    Stats["Stats<br/>Модификаторы и коэффициенты"]
    Aud["Audio<br/>Управление громкостью и шинами"]
    Anl["Analytics<br/>Анонимная телеметрия баланса"]
    Set["Settings<br/>Настройки графики и DoF"]

    EB <--> GS
    EB <--> Econ
    EB <--> Evol
    EB <--> Unl
    EB <--> SM
    EB <--> OP
```

---

## 1. Реестр синглтонов

| Синглтон | Файл | Ответственность |
| :--- | :--- | :--- |
| **`EventBus`** | `core/autoload/event_bus.gd` | Центральная слабосвязанная шина сигналов (`resource_changed`, `tier_reached`, `phase_completed`, `sockets_changed` и др.). |
| **`GameState`** | `core/autoload/game_state.gd` | Текущая фаза (`current_phase`), учет игрового времени (`playtime_s`), история сессий, флаги, наследие (`heritage`). |
| **`ContentDB`** | `core/autoload/content_db.gd` | Динамическая база данных всех 576 определений контента, поддержка алиасов (`renamed_from`). |
| **`Economy`** | `core/autoload/economy.gd` | Управление объектом `Wallet`, проверка покупок, расчет скользящего темпа прироста ресурсов (`RollingAverage`). |
| **`Evolution`** | `core/autoload/evolution.gd` | Активная раскладка частей тела (`PartLoadout`), управление сокетами, расчет пассивных генераторов биомассы/ДНК. |
| **`SaveManager`** | `core/autoload/save_manager.gd` | Автосохранение (каждые 30 сек), дебаунс запросов на запись, поддержка десктопных файлов и Web `localStorage`. |
| **`OfflineProgress`** | `core/autoload/offline_progress.gd` | Расчет накопленных ресурсов за время отсутствия игрока с учетом установленных органов и освещенности. |
| **`TimeManager`** | `core/autoload/time_manager.gd` | Диспетчер таймингов, суточного цикла и пауз. |
| **`Unlocks`** | `core/autoload/unlocks.gd` | Проверка выполнения условий (`ConditionDef`) для открытия новых частей, мутаций и зон. |
| **`Upgrades`** | `core/autoload/upgrades.gd` | Учет купленных уровней улучшений и применение их эффектов к статам. |
| **`Mutations`** | `core/autoload/mutations.gd` | Пул доступных мутаций, генерация случайных троек карт и учет активных перков. |
| **`Stats`** | `core/autoload/stats.gd` | Центральный реестр числовых статов существа (скорость, здоровье, урон, радиус зрения). |
| **`Audio`** | `core/autoload/audio.gd` | Воспроизведение процедурных звуков, позиционирование аудио в 3D и фоновая музыка. |
| **`Analytics`** | `core/autoload/analytics.gd` | Отправка анонимной телеметрии пейсинга на Cloudflare Worker (`increvolve-stats.workers.dev`). |
| **`Settings`** | `core/autoload/settings.gd` | Хранение пользовательских настроек (громкость, включение DoF, чувствительность мыши). |
