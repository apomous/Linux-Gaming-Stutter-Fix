<div align="center">

# 🎮 Linux Gaming Stutter Fix

**Игры превращаются в слайд-шоу через ~30–40 минут после запуска, и помогает только перезапуск игры.**
Как это выглядело, как я это диагностировал и что у меня помогло (Fedora KDE + AMD APU).

![Fedora](https://img.shields.io/badge/Fedora-45-51A2DA?logo=fedora&logoColor=white)
![KDE Plasma](https://img.shields.io/badge/KDE%20Plasma-6.8%20(Wayland)-1D99F3?logo=kde&logoColor=white)
![AMD](https://img.shields.io/badge/AMD-Ryzen%205%205600H%20%2B%20Vega%207-ED1C24?logo=amd&logoColor=white)
![Status](https://img.shields.io/badge/статус-обходной%20путь%20найден%20(тестирую)-yellow)

🇬🇧 [Read in English](README.md)

</div>

---

> [!TIP]
> **Кратко:** если игры в Steam на Linux лагают через ~30–40 минут и у тебя **Steam во Flatpak**, попробуй **нативный пакет Steam**. У меня это полностью убрало проблему (сессия 155+ минут без лага).

## 🔍 Симптомы

- Начинается **через ~30–40 минут после запуска процесса игры** (не после матча или уровня). В CS2 было ~30 минут каждый раз.
- Счётчик FPS в норме, но время кадра **чередуется между ~11 мс и ~68 мс** (видно через `DXVK_HUD=fps,frametimes,gpuload`).
- Загрузка GPU по данным самой игры падает примерно вдвое (например, 80–95 % → 20–65 %), а общая загрузка GPU остаётся высокой.
- Это не температура (CPU Tctl ≤ ~68 °C, GPU edge ≤ ~62 °C), не частоты (SCLK 1800 МГц), не ОЗУ и не своп.
- Весь рабочий стол может дёргаться, пока курсор плавный. Перезапуск `plasmashell` лечит стол, **но не игру**.
- Помогает только **перезапуск игры**, на следующие ~30–40 минут.
- Наблюдалось в Dark Souls III (Proton Experimental и 11.0), CS2 (нативно, без Proton), Far Cry 5 и REPO. Всё запускалось из **Flatpak**-версии Steam.

## 💻 Тестовая машина

| | |
|---|---|
| ОС | Fedora 45, ядро 7.3.8 |
| Рабочий стол | KDE Plasma 6.8, Wayland |
| CPU / GPU | Ryzen 5 5600H, встроенная Radeon Vega 7 (512 МБ UMA) |
| Mesa | 26.2.8 |
| Экран | 1080p, внешний монитор 240 Гц |

## ✅ Решение: нативный Steam вместо Flatpak

> [!IMPORTANT]
> Это сработало у меня на одной машине. Почему песочница Flatpak так делает, я не знаю. См. [Статус](#-статус).

1. Подключи RPM Fusion и поставь Steam:
   ```bash
   sudo dnf install \
     https://mirrors.rpmfusion.org/free/fedora/rpmfusion-free-release-$(rpm -E %fedora).noarch.rpm \
     https://mirrors.rpmfusion.org/nonfree/fedora/rpmfusion-nonfree-release-$(rpm -E %fedora).noarch.rpm
   sudo dnf install steam
   ```
2. Перенеси игры: добавь старую папку библиотеки в **Steam → Настройки → Хранилище** или скопируй:
   ```bash
   # только пример, поправь пути; не запускай оба Steam на одной библиотеке одновременно
   rsync -a ~/.var/app/com.valvesoftware.Steam/.local/share/Steam/steamapps/ ~/.local/share/Steam/steamapps/
   ```
3. Сохрани всё важное, **потом** удали Flatpak-версию:
   ```bash
   flatpak uninstall --delete-data com.valvesoftware.Steam
   ```

## ❌ Что НЕ помогло

| Пробовал | Результат |
|---|---|
| Выключить своп, `vm.swappiness`, настройка zram | без изменений |
| Уровень питания GPU `high`, `ppfeaturemask`, `gttsize` | без изменений |
| `tsc=reliable`, источник времени TSC/HPET | без изменений (лаг и с тем, и с другим) |
| Разрешить тиринг, менять размер и режим окна | без изменений |
| Перезапуск `plasmashell` | лечит только рабочий стол |
| gamescope, `gamemoderun`, Proton Experimental → 11.0 | без изменений |
| Остановить прожорливый прокси-ядро (xray) | лаг слабее, **но это не причина** |

Не проверено как надо: старое ядро (то, на которое я загрузился, оказалось той же версии).

## 🛠️ Диагностика

[`diag.sh`](diag.sh) пишет состояние системы и процессов каждые несколько секунд и по запросу делает подробный снимок.

```bash
sudo nice -n 10 bash diag.sh        # запусти сразу после старта игры
# нажми Enter в момент начала лага, Ctrl+C для остановки
```

Результат в `~/diag/<дата>/`:

- `fast.log`: доля CPU / GPU игры, ожидание в очереди, доля GPU у KWin, VRAM / GTT, частоты, давление, топ процессов по CPU
- `heavy.log`: CPU по потокам, состояния ожидания потоков, кто грузит GPU, fences, датчики, строки ядра и журнала
- `info.txt`: ядро, версии, своп, окружение игры (`LD_PRELOAD`, DXVK, переменные Proton)

## 📌 Статус

- [x] Dark Souls III на нативном Steam: 155+ мин без лага
- [ ] CS2 на нативном Steam: 40+ мин
- [ ] Воспроизведено на второй машине
- [ ] Найдена причина внутри песочницы Flatpak

## 🤝 Участие

Видел то же самое? Открой issue: дистрибутив, окружение, GPU, как установлен Steam и (лучше всего) `fast.log` около момента начала лага.

## ⚠️ Отказ от ответственности

Одна машина, один пользователь, без гарантий. Команды, удаляющие данные, помечены, читай их перед запуском.
