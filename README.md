# Linux-Gaming-Stutter-Fix
Решение проблемы микро-фризов и деградации FPS в играх на Linux (Flatpak Steam + KDE Plasma + Wayland + amdgpu APU)
---

## 📌 TL;DR

Если у вас **через 30-40 минут игры** начинаются микро-фризы, FPS падает, GPU загружается только на 50-60% вместо 90-100%, а frametime квантуется (например, 11 мс и 68 мс) — **корень проблемы в Flatpak-версии Steam**.

**Решение:**
1. Установите **нативный (RPM/DEB) Steam** вместо Flatpak
2. Удалите переменную `KWIN_DRM_NO_DIRECT_SCANOUT=1` из `/etc/environment`
3. Перенесите игры в библиотеку нативного Steam

---

## 🔍 Симптомы проблемы

- ✅ Игра идёт плавно первые **20-40 минут**
- ❌ Затем начинаются **микро-фризы и джиттер**
- ❌ GPU загружается на **50-60%** вместо 90-100%
- ❌ Frametime **квантуется**: быстрые кадры (~11 мс) чередуются с долгими (~68 мс)
- ❌ Проблема **не уходит** после перезагрузки уровня/смены локации
- ❌ Лечится **только полным перезапуском** игры
- ❌ Повторяется в **разных играх** (Dark Souls 3, CS2, REPO и др.)
- ❌ Наблюдается как в **Proton-играх**, так и в **нативных Linux-играх**

---

## 💻 Тестовая среда

| Компонент | Значение |
|-----------|----------|
| **Ноутбук** | Honor MagicBook |
| **CPU** | AMD Ryzen 5 5600H |
| **GPU** | AMD Radeon Vega 7 (встроенная) |
| **RAM** | 16 GB |
| **OS** | Fedora KDE Plasma |
| **Display Server** | Wayland |
| **Проблемный Steam** | Flatpak (`com.valvesoftware.Steam`) |

> Проблема актуальна для **APU-систем** (встроенная графика AMD) с **512 MB VRAM carveout** в BIOS.

---

## 🎯 Корневая причина

### 1. Flatpak-песочница Steam

Flatpak-версия Steam работает в изолированной среде (sandbox), что создаёт несколько проблем:

- **`xdg-desktop-portal`** спамит ошибками `Could not get pidns for pid` — нарушение коммуникации между игрой и хост-системой
- **Fossilize** (шейдерный кэш) работает нестабильно внутри песочницы
- **`steamwebhelper`** (CEF-браузер внутри Steam) вызывает утечки ресурсов
- **Дополнительные слои абстракции** при работе с GPU и файловой системой

### 2. `KWIN_DRM_NO_DIRECT_SCANOUT=1`

Эта переменная окружения **принудительно отключает Direct Scanout** — механизм, при котором полноэкранная игра отдаёт кадры напрямую на дисплей, минуя композитор KWin.

**Без Direct Scanout:**
- KWin вынужден **копировать каждый кадр** игры через себя
- Добавляется **задержка** и **лишняя нагрузка** на GPU
- На APU с ограниченным VRAM это критично

### 3. Истощение GPU-буферов

Через 30-40 минут накапливаются события (компилация шейдеров, порталы, сбор телеметрии), которые в связке с Flatpak-изоляцией приводят к:
- Блокировке потока презентации (`dxvk-frame`)
- Разрушению конвейера CPU→GPU
- Простою GPU в ожидании команд

---

## ✅ Решение

### Шаг 1: Удалите Flatpak Steam

```bash
flatpak uninstall com.valvesoftware.Steam
```

### Шаг 2: Установите нативный Steam

**Fedora:**
```bash
sudo dnf install https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm
sudo dnf install steam
```

**Ubuntu/Debian:**
```bash
sudo apt install steam
```

**Arch:**
```bash
sudo pacman -S steam
```

### Шаг 3: Удалите `KWIN_DRM_NO_DIRECT_SCANOUT`

Проверьте наличие переменной:
```bash
grep -rn "KWIN_DRM" /etc/environment ~/.config/plasma-workspace/env /etc/profile.d 2>/dev/null
```

Удалите её:
```bash
sudo sed -i '/KWIN_DRM/d' /etc/environment
```

**Перезагрузитесь** или выполните полный логаут/логин.

### Шаг 4: Перенесите игры

1. Откройте **нативный Steam**
2. **Steam → Настройки → Хранилище (Storage)**
3. Нажмите **"+" (добавить диск)**
4. Укажите путь к папке с играми (если остались от Flatpak):
   ```
   ~/.var/app/com.valvesoftware.Steam/.local/share/Steam/steamapps/
   ```
5. Steam просканирует папку и подхватит все игры

### Шаг 5: Проверьте результат

Запустите игру и играйте **более 40 минут**. Джиттер должен исчезнуть.

---

## ❌ Что НЕ помогло (не тратьте время)

Следующие действия были проверены и **не решили проблему**:

| Действие | Результат |
|----------|-----------|
| 🔄 Смена версий Proton (Experimental, 11.0, 9.0) | Без изменений |
| 🖥️ Gamescope (fullscreen, FSR) | Без изменений |
| 📺 Переключение разрешения (540p → 1080p) | Без изменений |
| 🔒 Отключение vsync (`dxgi.syncInterval=0`) | Без изменений |
| 🎨 Отключение оверлея Steam и Fossilize | Без изменений |
| 🧠 Тюнинг памяти (swappiness, min_free_kbytes, THP=never) | Без изменений |
| 📉 Откат ядра (7.3.8 → 7.3.4) | Без изменений |
| 🕐 Проверка TSC/clocksource | Стабильно, не причина |
| 🌡️ Контроль температур и PPT | В норме (55-65°C) |
| ⚙️ Lock GPU clocks на 1800 MHz | Без изменений |
| 📊 cgroup CPU quotas | Не ограничены |
| 🔊 Перезапуск PipeWire | Без изменений |
| 🎮 Отключение геймпада/bluetooth | Без изменений |

---

## 🔬 Диагностика

Если хотите убедиться, что проблема именно эта, используйте скрипты мониторинга.

### Быстрая проверка в момент лага

```bash
#!/bin/bash
# Сохранить как ~/gpu-check.sh

pid=$(pgrep -x DarkSoulsIII.ex | head -1)  # Замените на ваш процесс
[ -z "$pid" ] && pid=$(pgrep -x cs2 | head -1)

echo "=== PID: $pid ==="
echo "--- GPU global ---"
cat /sys/class/drm/card1/device/gpu_busy_percent

echo "--- Поток презентации ---"
ft=$(for t in /proc/$pid/task/*; do
  [ "$(cat $t/comm 2>/dev/null)" = "dxvk-frame" ] && basename $t
done)
[ -n "$ft" ] && echo "dxvk-frame tid=$ft state=$(cat /proc/$pid/task/$ft/wchan)"

echo "--- Flatpak или native? ---"
cat /proc/$pid/cgroup | grep -q flatpak && echo "⚠️  FLATPAK" || echo "✅ NATIVE"
```
### дополнительный скрипт тестер 
запуск: ``` sudo nice -n 10 bash ~/Загрузки/diag.sh```
# Flatpak-ошибки порталов
xdg-desktop-portal: Realtime error: Could not get pidns for pid

# Поток dxvk-frame припаркован (не работает)
dxvk-frame: 40/40 futex_do_wait

# KWin без Direct Scanout
KWIN environment variables: QList("KWIN_DRM_NO_DIRECT_SCANOUT=1")
```

---

## 📚 Полезные ссылки

- [Flatpak Steam Wiki](https://github.com/flathub/com.valvesoftware.Steam/wiki)
- [KDE Wayland Known Issues](https://community.kde.org/Plasma/Wayland_Showstoppers)
- [AMDGPU Linux Driver](https://docs.kernel.org/gpu/amdgpu/)
- [DXVK Documentation](https://github.com/doitsujin/dxvk)

---

## 🤝 Вклад в проект

Если вы столкнулись с похожей проблемой и нашли дополнительные нюансы:

1. **Fork** репозитория
2. Создайте **Issue** с описанием вашей конфигурации и симптомов
3. Отправьте **Pull Request** с дополнениями

Особенно интересны отчёты с:
- 🟢 NVIDIA + Wayland
- 🟢 Intel iGPU
- 🟢 X11 вместо Wayland
- 🟢 Дискретные AMD GPU (не APU)

---

## 📄 Лицензия

Этот документ распространяется под лицензией **CC BY 4.0** — используйте, делитесь, дополняйте.

---

## 💬 От автора

Проблема была найдена после **многочасовой диагностики** с анализом:
- `strace` системных вызовов
- `perf` профайлинга
- GPU fdinfo и fence tracking
- vmstat, PSI (Pressure Stall Information)
- cgroup throttling
- Clocksource stability

**Главный вывод:** Flatpak — отличная технология для изоляции, но для **игр с длительными сессиями** и **прямым доступом к GPU** она создаёт слишком много накладных расходов. Нативный Steam + правильно настроенный KWin = плавный гейминг на Linux. 🐧🎮

---

*Если этот гайд помог вам — поставьте ⭐ звезду репозиторию! Это поможет другим найти решение.*****
