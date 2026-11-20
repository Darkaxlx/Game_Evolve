# 📦 Система данных и определений (ContentDB & BaseDef)

Проект построен по принципу **Data-Driven Architecture** (управление данными через декларативные ресурсы Godot `.tres`).

---

## 1. Базовый класс определений ([`BaseDef`](file:///Users/tabi/Desktop/Increvolve/core/defs/base_def.gd))

Все игровые сущности наследуются от `BaseDef` (`Resource`):
```gdscript
@tool
class_name BaseDef
extends Resource

@export var id: StringName
@export var renamed_from: Array[StringName] = [] # Поддержка миграции сохранений
@export var title: String = ""
@export_multiline var description: String = ""
@export var icon: Texture2D
@export var sort_order: int = 0

# Поддержка контекстной локализации под разные стадии эволюции:
@export var stage_titles: Dictionary[StringName, String] = {}
@export var stage_descriptions: Dictionary[StringName, String] = {}
```

---

## 2. Иерархия классов контента

```mermaid
classDiagram
    Resource <|-- BaseDef
    BaseDef <|-- PhaseDef
    BaseDef <|-- PartDef
    BaseDef <|-- UpgradeDef
    BaseDef <|-- FoodDef
    BaseDef <|-- CreatureDef
    BaseDef <|-- ZoneDef
    BaseDef <|-- MilestoneDef
    BaseDef <|-- MutationDef
    BaseDef <|-- SkinMaterialDef
    PartDef <|-- LegPartDef

    class BaseDef {
        +StringName id
        +String title
        +String description
        +get_title()
        +get_description()
    }

    class PartDef {
        +int unlock_cost
        +Array~EffectDef~ effects
        +Array~StringName~ sockets
    }

    class UpgradeDef {
        +int base_cost
        +float cost_factor
        +Array~EffectDef~ effects
    }
```

---

## 3. Композиция логики: Условия (Conditions) и Эффекты (Effects)

Вместо жестко закодированных проверок в скриптах, поведение описывается через вложенные ресурсы:

### Условия ([`ConditionDef`](file:///Users/tabi/Desktop/Increvolve/core/defs/conditions/condition_def.gd)):
* `AllOf` / `AnyOf` / `NotCondition` — логические связки (И / ИЛИ / НЕ).
* `ResourceAtLeast` — наличие заданного количества ресурса (например, ДНК $\ge 500$).
* `PartPlaced` — проверка, установлена ли конкретная часть тела на организме.
* `PartLevelAtLeast` — проверка уровня прокачки органа.
* `LifetimeStatAtLeast` — достижение пожизненной статистики (например, съедено 100 клеток).
* `FlagSet` — проверка флага сюжета или события.

### Эффекты ([`EffectDef`](file:///Users/tabi/Desktop/Increvolve/core/defs/effects/effect_def.gd)):
* `GeneratorEffect` — генерация ресурса в секунду (с модификатором от освещенности `by_light`).
* `StatModifierEffect` — добавление или процентный бонус к характеристикам (скорость, здоровье, урон).
* `GrantResourceEffect` — единовременная выдача ресурса при активации.
* `GrantPartEffect` — бесплатная разблокировка новой эволюционной части.

---

## 4. Динамическое сканирование ([`ContentScanner`](file:///Users/tabi/Desktop/Increvolve/core/systems/content_scanner.gd))
При старте игры `ContentScanner.scan()` рекурсивно обходит директорию `res://content/`, загружает все `.tres` файлы, индексирует их по базовым и дочерним типам, и проверяет целостность на предмет дубликатов `id` и битых ссылок.
