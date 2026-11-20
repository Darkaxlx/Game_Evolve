# 💾 Система сохранений и Web-хранилище (SaveManager)

Синглтон [`SaveManager`](file:///Users/tabi/Desktop/Increvolve/core/autoload/save_manager.gd) реализует надежное сохранение прогресса как на ПК, так и в браузере (HTML5 / WebAssembly).

---

## 1. Двойная среда хранения данных

```mermaid
flowchart TD
    SaveCall["SaveManager.save_game()"] --> Platform{"Платформа"}
    
    Platform -->|"Desktop (macOS / Windows / Linux)"| FileSave["Файл user://save.json<br/>Поддержка профилей --profile="]
    Platform -->|"Web (HTML5 / Браузер)"| WebSave["window.localStorage<br/>Ключ: increvolve.7d3f9c.save"]
    
    FileSave --> Backup["Резервная копия save.bak.json<br/>при переходе фаз"]
    WebSave --> JSObject["JavaScriptObject Callback<br/>pagehide / visibilitychange"]
```

---

## 2. Гарантия сохранения в веб-браузерах
Главная проблема веб-игр — закрытие вкладки браузера игроком без предупреждения. В Increvolve эта проблема решена на уровне прямого взаимодействия с JavaScript:
```gdscript
if OS.has_feature("web"):
    _hook_web()
```
* **Событие `visibilitychange`:** При переключении вкладки игра немедленно синхронизирует состояние в `localStorage`.
* **Событие `pagehide`:** При закрытии окна или обновлении страницы срабатывает синхронный сброс буфера сохранения.

---

## 3. Профили и защита от сбоев
* **Профили разработки (`--profile=debug`):** Позволяют запускать параллельные тестовые сессии с изолированными сохранениями в `user://profiles/<name>/`.
* **Автосохранение:** Каждые 30 секунд фонового процесса (`AUTOSAVE_INTERVAL = 30.0`).
* **Дебаунсинг запросов:** Любая покупка в магазине вызывает запрос сохранения с задержкой в 1.0 секунду (`REQUEST_DEBOUNCE`), предотвращая спам записи на диск при частых кликах.
* **Бэкапы:** В момент завершения фазы создается полная резервная копия `write_backup()`, предотвращая потерю прогресса при переходе в новую стадию.
