# 🧬 Increvolve — Map of Content (MOC)

> **Increvolve** — эволюционный инкрементальный 3D-симулятор эволюции на Godot 4.
> Игра соединяет механику глубокого кликера/idle-игры, процедурную биологическую симуляцию в духе *Spore*, кастомизацию организмов и многоуровневый переход между фазами развития жизни.

---

## 🗺️ Навигационная карта базы знаний

```mermaid
flowchart TD
    MOC["00 - MOC (Главная)"]
    GD["01 - Game Design"]
    Micro["02 - Micro Stage (Клетка)"]
    Creature["03 - Creature Stage (Суша)"]
    Tech["04 - Technical Architecture"]
    Tools["05 - Tools & Verification"]
    Roadmap["06 - Roadmap & Development"]

    MOC --> GD
    MOC --> Micro
    MOC --> Creature
    MOC --> Tech
    MOC --> Tools
    MOC --> Roadmap

    GD -->|"Концепция & Импакт"| Micro
    Micro -->|"Наследие (Heritage)"| Creature
    Creature -->|"План реализации"| Roadmap
    Tech -->|"Поддержка систем"| Micro
    Tech -->|"Поддержка систем"| Creature
    Tools -->|"Балансировка"| Tech
```

---

## 📂 Разделы базы знаний

### 🎮 [[01 - Game Design/GDD Overview|01 - Игровой дизайн (GDD)]]
* [[01 - Game Design/GDD Overview|Общий Game Design Document]]: Вижн, философия, игровой цикл (Core Loop) и эволюционная петля.
* [[01 - Game Design/Controls & Interface|Управление и интерфейс]]: Полная раскладка клавиатуры и мыши для Micro и Creature стадий, шорткаты и HUD.
* [[01 - Game Design/Progression & Pacing|Прогрессия и пейсинг]]: Тайминги стадий, экспоненциальная экономика, оффлайн-прогресс и автопилот.
* [[01 - Game Design/Heritage & Meta-Progression|Наследие и мета-прогрессия]]: Перенос биологических признаков и ДНК-черт между стадиями.

---

### 🔬 [[02 - Micro Stage (Cell)/Overview & Awakening|02 - Микро-стадия (Клетка / Первичный бульон)]]
* [[02 - Micro Stage (Cell)/Overview & Awakening|Пробуждение и кликер-стадия]]: От минималистичного текстового интерфейса с кнопкой «Absorb» к первичному синтезу биомассы.
* [[02 - Micro Stage (Cell)/Tide Pool & Navigation|Приливной бассейн и навигация]]: 3D-вода, плавание, динамическое расширение масштаба мира, термовенты и солнечные лучи.
* [[02 - Micro Stage (Cell)/Vision Progression System|Система развития зрения]]: Уникальная механика эволюции чувств (от слепоты и серых теней к цветному четкому зрению).
* [[02 - Micro Stage (Cell)/Cell Editor & Body Shapes|Редактор клетки и формы тела]]: Свободное рисование формы мембраны (SDF/Clay), сокеты и размещение органелл.
* [[02 - Micro Stage (Cell)/Diet, Mouths & Consumables|Диета, типы ртов и питание]]: Травоядные, хищные и всеядные пути; фильтраторы, челюсти, хоботки.
* [[02 - Micro Stage (Cell)/Parts, Organelles & Mutations|Органеллы, части и мутации]]: Жгутики, реснички, шипы, токсины, хлоропласты и перманентные мутации этапа.

---

### 🦖 [[03 - Creature Stage (Land)/Overview & Island Awakening|03 - Наземная стадия (Существо / Остров)]] *(Дизайн & Концепт)*
* [[03 - Creature Stage (Land)/Overview & Island Awakening|Выход на сушу и Остров]]: Первый выход из прибоя, масштаб мыши, гигантские хвощи, физика веса и гравитации.
* [[03 - Creature Stage (Land)/Scale, Camera & Depth of Field|Масштабирование, камера и Depth of Field]]: Макро-эффект малой глубины резкости (Tilt-Shift blur), орбитальная камера.
* [[03 - Creature Stage (Land)/3D Creature Editor & Metaballs|3D-редактор существ (Metaballs & Clay)]]: Бесшовное слияние примитивов в единую кожу, произвольное размещение ног, хвостов, рогов и челюстей.
* [[03 - Creature Stage (Land)/Locomotion, Limbs & Procedural IK|Локомоция и процедурная анимация (IK)]]: Эволюция от плавников-лап к стоячим ногам, процедурные циклы шага и взмахов.
* [[03 - Creature Stage (Land)/Ecology, Foraging & Bite-by-Bite Combat|Экология, собирательство и покусный бой]]: Поедание по кусочкам, сбор плодов, обгладывание туш и костного мозга, раскопки тайников.
* [[03 - Creature Stage (Land)/Nest, Courtship & Next Generation|Гнездо, ухаживание и следующее поколение]]: Поиск гнезда по запаху, ритуал ухаживания (`C`), пересборка потомства и инкубация яиц.
* [[03 - Creature Stage (Land)/Pack Dynamics & Social Encounters (1-4)|Стая и социальные взаимодействия (1–4)]]: Сбор стаи (`G`), ритуалы знакомства (пение, танцы, позы `1–4`), союзники vs набеги на чужие гнезда.
* [[03 - Creature Stage (Land)/Instinct Autopilot & Stances (T, Y)|Автопилот «Инстинкт» и боевые стойки]]: Idle-режим на суше, смена фокуса поведения (`Y`): мирный сбор, охота, защита гнезда.

---

### ⚙️ [[04 - Technical Architecture/Engine & Project Structure|04 - Техническая архитектура]]
* [[04 - Technical Architecture/Engine & Project Structure|Структура движка и проекта]]: Настройки Godot 4.7+, структура репозитория, модульность.
* [[04 - Technical Architecture/Autoloads & Singletons|Синглтоны (Autoloads)]]: Архитектура 15 глобальных менеджеров на базе EventBus.
* [[04 - Technical Architecture/Data-Driven Content System (ContentDB)|Система данных ContentDB]]: Базовый класс BaseDef, динамический ContentScanner, 576 ресурсов `.tres`.
* [[04 - Technical Architecture/Economy, Wallet & Rates|Экономика, кошелек и скользящие средние]]: Классы Wallet, RollingAverage, оффлайн-расчеты.
* [[04 - Technical Architecture/Save & Web Storage System|Система сохранений и Web-хранилище]]: Поддержка десктопных JSON-профилей и HTML5 Web `localStorage`.
* [[04 - Technical Architecture/Procedural Audio & Graphics Shaders|Процедурное аудио и шейдеры]]: Синтез звуковых волн в реальном времени и шейдерная магия (вода, зрение, каустика).

---

### 🛠️ [[05 - Tools & Verification/Pacing Simulators & Calibration Bots|05 - Инструменты и верификация]]
* [[05 - Tools & Verification/Pacing Simulators & Calibration Bots|Симуляторы пейсинга и боты калибровки]]: Авто-боты для тестирования баланса без участия игрока.
* [[05 - Tools & Verification/Content & Audio Generators|Генераторы контента и звука]]: Автоматическая кодогенерация контента (`gen_content.gd`, `gen_audio.gd`).
* [[05 - Tools & Verification/Testing Suite (McpTestSuite)|Тестовый фреймворк]]: 48 сьютов модульного и интеграционного тестирования.

---

### 🚀 [[06 - Roadmap & Creature Stage Development/Creature Stage Implementation Plan|06 - Роадмап разработки Creature Stage]]
* [[06 - Roadmap & Creature Stage Development/Creature Stage Implementation Plan|План реализации Creature Stage]]: Пошаговый архитектурный план воплощения всех наземных механик в коде Godot 4.
* [[06 - Roadmap & Creature Stage Development/Backlog & Feature Milestones|Бэклог задач и контрольные точки]]: Декомпозиция задач на майлстоуны от альфы до полноценного релиза.
