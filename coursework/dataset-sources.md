# Датасет Steam для курсовой

Для расчёта сходства игр используется `DanrayHT/steam_data_with_playtime`. Основной вход — пары «пользователь — игра» с накопленным временем игры `playtime_forever`. Справочник игр связывается по `game_id` и нужен для вывода названий. Например, у Sid Meier’s Civilization V идентификатор `8930`. [Карточка датасета](https://huggingface.co/datasets/DanrayHT/steam_data_with_playtime), [Civilization V в Steam Store](https://store.steampowered.com/app/8930/Civilization_V/).

## Файлы

Зафиксирована ревизия `9e581cf7dafeabee0a5cc83f42f26a30752833f0` на Hugging Face.

| Локальный путь | Размер, байт | Поля | Загрузка |
|---|---:|---|---|
| `data/user_final.csv` | 162 649 124 | `user_id`, `game_id`, `playtime_2weeks`, `playtime_forever` | [Скачать CSV](https://huggingface.co/datasets/DanrayHT/steam_data_with_playtime/resolve/9e581cf7dafeabee0a5cc83f42f26a30752833f0/user_final.csv) |
| `data/game_info.csv` | 475 568 | `game_id`, `last_30d_avg`, `name`, `review`, `tags` | [Скачать CSV](https://huggingface.co/datasets/DanrayHT/steam_data_with_playtime/resolve/9e581cf7dafeabee0a5cc83f42f26a30752833f0/game_info.csv) |

У CSV разные схемы. Из-за этого общий предпросмотр Hugging Face завершается ошибкой. Для обработки файлы читаются по отдельности. В карточке обработанного набора указана лицензия MIT, в карточке исходного — GPL v3.0. [Обработанный набор на зафиксированной ревизии](https://huggingface.co/datasets/DanrayHT/steam_data_with_playtime/blob/9e581cf7dafeabee0a5cc83f42f26a30752833f0/README.md), [карточка исходного набора](https://huggingface.co/datasets/steamgamerecommender/data_files_public/blob/main/README.md).

Контрольные суммы SHA-256 для этих файлов.

```text
900dabbff2dfa970c7a067eca6222e4b96cc2691e25bfd2851e3bba86d780c8c  data/user_final.csv
f636d3b60eb3d182b25f10b08ce645f75467e4a2bb5e8abeb91ae8ed5c053880  data/game_info.csv
```

## Проверка скачанных файлов

| Показатель | Значение |
|---|---:|
| Строки `user_final.csv` без заголовка | 8 570 235 |
| Уникальные пользователи | 79 306 |
| Уникальные игры | 4 891 |
| Уникальные пары «пользователь — игра» | 8 320 949 |
| Пары с повторными записями | 241 884 |
| Повторные пары с различающимися значениями времени | 2 305 |
| Строки `game_info.csv` без заголовка | 4 891 |
| Пользователи, у которых есть запись о Civilization V | 10 365 |
| Строки с нулевым `playtime_forever` | 3 362 940 |
| Строки, где `playtime_2weeks` превышает `playtime_forever` | 136 |

Все четыре поля основного CSV читаются как целые числа без пропусков. Для каждой игры есть запись в справочнике. Записи одного пользователя иногда идут в нескольких блоках файла, поэтому перед разбиением между MPI-процессами нужно сгруппировать строки по `user_id`. Для вычисления сходства нужно определить единое правило свёртки повторных пар во всех режимах.

## Происхождение данных

1. Исходный набор содержит записи о владении играми и времени игры, сведения об играх и связи дружбы. Авторы начали сбор с публичного профиля и переходили по графу друзей. Такая выборка смещена в пользу доступных профилей из связанных сообществ. Идентификаторы пользователей заменены последовательными номерами. [Исходный набор Steam Game Ownership and User Friendships](https://huggingface.co/datasets/steamgamerecommender/data_files_public).
2. DanrayHT объединил четыре части таблицы игровой активности и отобрал игры, для которых смог получить данные Steam Charts. В справочник добавлено среднее количество одновременных игроков за последние 30 дней на момент сбора. [Код обработки](https://github.com/DanrayHT/Scrape-steam-data), [Steam Charts](https://steamcharts.com/).
3. На втором этапе автор добавил названия, сводки отзывов и теги из Steam Store. После двух этапов в карточке заявлено 4 891 игра в справочнике. Поле `last_30d_avg` описывает игру в целом, а `playtime_forever` — время конкретного пользователя. [Описание пайплайна в карточке датасета](https://huggingface.co/datasets/DanrayHT/steam_data_with_playtime/blob/9e581cf7dafeabee0a5cc83f42f26a30752833f0/README.md).

Постановка и алгоритм описаны в [конспекте по датасету](supercomputers-dataset.md) и [задании к курсовой](task-pretty.md).
