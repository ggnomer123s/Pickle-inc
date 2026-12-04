# Ресурсы Art & Interface 2.1

| Ресурс | Путь | Назначение и происхождение |
| --- | --- | --- |
| 4 панорамы | `assets/art/{cucumber-garden,tomato-garden,workshop,market-square}.webp` | Оригинальные иллюстрации Pickle Inc., созданные с ImageGen и подготовленные для интерфейса. |
| 8 портретов | `assets/art/portrait-*.webp` | Оригинальная серия ImageGen. Используется на рынке и в коллекции. |
| 12 предметов | `assets/art/{cucumber,tomato,jar,barrel,seed,fertilizer,bottle,herbs,spade,chest,letter,pot}.png` | Оригинальная серия ImageGen. Фон удалён, предметы приведены к одному масштабу. |
| 250 сортов | `assets/art/cultivars.webp`, `assets/art/cultivars.json` | Атлас спрайтов из двух исходных форм. У сортов различаются пропорции, угол, узор поверхности и цвет. |
| 2 векторных знака | `assets/art/mark.svg`, `assets/ui/bell.svg` | Оригинальный знак игры и иконка уведомлений. |
| 2 шрифта | `assets/fonts/NotoSans-Regular.ttf`, `assets/fonts/NotoSerif-Bold.ttf` | Noto Project, SIL Open Font License 1.1. Текст лицензии и атрибуция в `assets/fonts/NOTO-LICENSE.txt`. |
| 8 аудиоресурсов | `assets/audio/{chest0,win0,level0,page0,market_air,kitchen_air,tomato_score,town_score}.ogg` | 4 коротких эффекта, 2 слоя окружения и 2 музыкальные композиции. Синтезированы для игры, внешних записей нет. |

Оригинальные изображения и аудио созданы для Pickle Inc. Чужие игровые
ресурсы не использовались. `tools/build_art_atlas.py` заново собирает
атлас сортов из уже включённых исходных спрайтов. `tools/render_audio.py`
содержит параметры синтеза.

Камера загружает панорамы и портреты по требованию. Размер атласа
1536 × 1536, кадры сортов 96 × 96. Кадр хранится один раз на сорт,
а стадии роста собираются динамически. Glow и частицы ограничены
настройкой качества. Экспорт APK исключает скрипты тестов и визуальные кадры.
