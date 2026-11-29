#import "../support.typ": terminal, data-table

= Результаты работы

== Состояние стенда и размещение файлов

Перед испытаниями команда `gluster pool list` подтвердила, что все серверы
доверенного пула подключены. Фактический вывод приведён в
листинге~#ref(<lst:pool-state>, supplement: none).

#terminal(
  ```text
  $ sudo gluster pool list
  UUID                                  Hostname   State
  6d2b9e53-e232-4386-b7a9-379516b395ed  server03   Connected
  d482eda0-792b-4a6b-b33b-f49488e06eff  server02   Connected
  101aacc3-e217-4f89-8c12-84dbf614fde5  localhost  Connected
  ```,
  [Итоговое состояние доверенного пула],
) <lst:pool-state>

После запуска серверов все пять томов доступны на клиенте. Результат проверки
их ёмкости приведён в листинге~#ref(<lst:client-capacity>, supplement: none)
и обобщён в таблице~#ref(<tab:capacity>, supplement: none).

#terminal(
  ```text
  $ df -h --output=source,size,used,avail,pcent,target \
      /mnt/repvol /mnt/distvol /mnt/arbvol /mnt/shardvol /mnt/ecvol
  Filesystem          Size  Used  Avail  Use%  Mounted on
  server01:/repvol    4.0G  159M  3.8G    4%  /mnt/repvol
  server01:/distvol   8.9G  393M  8.5G    5%  /mnt/distvol
  server01:/arbvol    3.0G  136M  2.9G    5%  /mnt/arbvol
  server01:/shardvol  8.9G  385M  8.5G    5%  /mnt/shardvol
  server01:/ecvol     5.9G  257M  5.7G    5%  /mnt/ecvol
  ```,
  [Ёмкость томов на клиенте],
) <lst:client-capacity>

Разница между
расчётной и отображаемой ёмкостью связана с использованием части
пространства файловыми системами и служебными структурами.

#data-table(
  (1fr, 1.2fr, 1.3fr),
  ([Том], [Расчётная, ГиБ], [По `df -h`, ГиБ]),
  [`repvol`], [4], [4,0],
  [`distvol`], [9], [8,9],
  [`arbvol`], [3], [3,0],
  [`shardvol`], [9], [8,9],
  [`ecvol`], [6], [5,9],
  caption: [Логическая ёмкость томов с точки зрения клиента],
) <tab:capacity>

Распределённые тома `distvol` и `shardvol` используют суммарную ёмкость
трёх бриков. Для `repvol` три копии занимают место на трёх устройствах,
а клиенту доступна ёмкость одного. В `arbvol` полезное содержимое
хранится на двух бриках в виде копий. Для `ecvol` одна треть исходной
ёмкости группы отводится под избыточность.

В `distvol` через клиент созданы файлы заданного размера. Для записи
10 000 000 байт использовалась команда из листинга~#ref(<lst:dd>, supplement: none).
При просмотре каталогов бриков получены результаты из
таблицы~#ref(<tab:distribution>, supplement: none).

#terminal(
  ```bash
  sudo dd if=/dev/urandom of=/mnt/distvol/file-10mb \
    bs=100KB count=100 conv=excl,fsync status=progress
  ```,
  [Создание тестового файла на клиенте],
) <lst:dd>

#data-table(
  (1.55fr, 1fr, 1fr),
  ([Файл], [Размер, байт], [Сервер]),
  [`demo-4mb.bin`], [4 000 000], [`server03`],
  [`demo-8mb.bin`], [8 000 000], [`server03`],
  [`demo-10mb.bin`], [10 000 000], [`server03`],
  [`file-10mb`], [10 000 000], [`server01`],
  caption: [Размещение файлов распределённого тома],
) <tab:distribution>

На клиенте четыре файла видны в одном каталоге. Два файла одинакового
размера размещены на разных серверах. Для нового файла GlusterFS
вычисляет хеш имени и выбирает брик по диапазону хешей каталога.
Три имени в данном опыте соответствовали одному брику. Корневой каталог
брика `server02` в этой выборке остался пустым.

== Репликация, арбитр, дисперсия и шардинг

При проверке репликации отключался `server03`. В состоянии тома
`repvol` два брика оставались онлайн, а брик на отключённом сервере
перешёл в состояние offline. После возврата узла и восстановления
служб `gluster volume status` показала три работающих брика, а
`gluster volume heal repvol info` - статус `Connected` и ноль записей
в очереди на каждом из них. Фрагменты вывода приведены в
листинге~#ref(<lst:repvol-health>, supplement: none). Механизм self-heal
восстанавливает пропущенные изменения с актуальных реплик
#link(<src:replication>)[[3]].

#terminal(
  ```text
  $ sudo gluster volume status repvol
  Gluster process          TCP Port  Online  Pid
  Brick server01:.../repvol    49180       Y  1300
  Brick server02:.../repvol    49158       Y  1307
  Brick server03:.../repvol    49188       Y  1309

  $ sudo gluster volume heal repvol info
  Brick server01:.../repvol  Status: Connected  Number of entries: 0
  Brick server02:.../repvol  Status: Connected  Number of entries: 0
  Brick server03:.../repvol  Status: Connected  Number of entries: 0
  ```,
  [Сокращённый вывод проверки состояния repvol],
) <lst:repvol-health>

Для проверки `arbvol` и `ecvol` сопоставлены логические размеры
клиентских файлов и размеры файлов в каталогах бриков. Данные
для двух примеров приведены в таблице~#ref(<tab:pieces>, supplement: none).

#data-table(
  (1.6fr, 1fr, 1fr, 1fr, 1fr),
  ([Файл], [Клиент], [`server01`], [`server02`], [`server03`]),
  [`arb-file-4mb-1`], [4 000 000], [4 000 000], [4 000 000], [0],
  [`ec-file-4mb-1`], [4 000 000], [2 000 384], [2 000 384], [2 000 384],
  caption: [Размеры файла и его представлений на бриках, байт],
) <tab:pieces>

На двух бриках `arbvol` наблюдаются полные копии файла. На арбитре
его запись имеет нулевой размер. Арбитр хранит имена и метаданные,
необходимые для определения согласованного состояния группы.
У `ecvol` на каждом брике находится закодированный фрагмент.
Схема 2+1 позволяет восстановить содержимое по двум из трёх
фрагментов. Значение 2 000 384 байта в таблице представляет
фактический размер фрагмента, измеренный на стенде.

В `shardvol` файл `shard-file-8mb-4` имеет логический размер
8 000 000 байт. На `server01` исходный файл занимает 4 194 304 байта,
а в служебном каталоге `.shard` на `server02` находится фрагмент на
3 805 696 байт. Сумма размеров равна размеру, который видит клиент.
Шардинг делит большой файл на части фиксированного размера и
позволяет размещать их на разных бриках. Каждая часть в этой схеме
хранится в одном экземпляре.

== Квотирование каталога

На томе `repvol` включено квотирование. Для каталога
`/quota-demo` настроен жёсткий лимит `10MB`. Путь в
`gluster volume quota` задаётся от корня тома. Лимит на весь том
задаётся для пути `/`. При наличии нескольких вложенных квот запись
учитывает свободное место по каждому ограничению #link(<src:quota>)[[5]].

#terminal(
  ```bash
  sudo gluster volume quota repvol enable
  sudo gluster volume quota repvol limit-usage /quota-demo 10MB
  sudo gluster volume quota repvol list /quota-demo

  # На клиенте
  df -B1 /mnt/repvol /mnt/repvol/quota-demo
  ```,
  [Настройка и проверка квоты каталога],
)

Итоговые значения ограничения и занятого пространства приведены в
листинге~#ref(<lst:quota-state>, supplement: none).

#terminal(
  ```text
  $ sudo gluster volume quota repvol list /quota-demo
  Path         Hard-limit  Used   Available  Hard-limit exceeded?
  /quota-demo  10.0MB      7.6MB  2.4MB      No

  $ df -B1 --output=size,used,avail,pcent,target /mnt/repvol/quota-demo
  1B-blocks  Used     Avail    Use%  Mounted on
  10485760   7999488  2486272   77%  /mnt/repvol
  ```,
  [Результат проверки квоты каталога],
) <lst:quota-state>

В каталоге находятся два файла по 4 000 000 байт. Для
`/mnt/repvol/quota-demo` команда `df -B1` показала общий лимит
10 485 760 байт, занятое пространство 7 999 488 байт и доступный остаток
2 486 272 байта. Для корня того же тома было доступно более 4 млрд байт.
Таким образом, остаток в каталоге определяется его квотой, и для
ещё одного файла на 4 000 000 байт места по квоте недостаточно.

== Снапшоты и восстановление после перезагрузки

Перед созданием снимка в каталоге `snapshot-demo` был записан
`before.txt`. После снимка создан `after-snapshot.txt`. Снимок
создаётся средствами LVM с динамическим выделением пространства.
Исходный том и снимок используют
общие блоки, пока изменения не приводят к выделению новых блоков.
Снимок охватывает все брики тома #link(<src:snapshots>)[[4]].

При восстановлении клиентское монтирование снято, `repvol` остановлен
и запущен после операции `snapshot restore`. Последовательность
серверных команд приведена в листинге~#ref(<lst:restore>, supplement: none).

#terminal(
  ```bash
  sudo gluster snapshot create lab2-snap repvol no-timestamp
  sudo gluster snapshot list repvol
  sudo gluster snapshot info lab2-snap

  # После записи второго файла и снятия клиентского монтирования
  sudo gluster volume stop repvol
  sudo gluster snapshot restore lab2-snap
  sudo gluster volume start repvol
  ```,
  [Создание, просмотр и восстановление снимка repvol],
) <lst:restore>

После восстановления на клиенте в каталоге `snapshot-demo` виден
только `before.txt` размером 21 байт, что подтверждает
листинг~#ref(<lst:snapshot-result>, supplement: none).

#terminal(
  ```text
  $ ls -lh /mnt/repvol/snapshot-demo
  total 512
  -rw-r--r--. 1 root root 21 Nov 23 13:51 before.txt
  ```,
  [Содержимое каталога после восстановления снимка],
) <lst:snapshot-result>

На исходных локальных томах
в `/bricks/rep/repvol/snapshot-demo` остались оба файла. Текущие брики
`repvol` размещены в файловых системах восстановленных LVM-снимков.

При первой перезагрузке после восстановления `glusterd` не смог
смонтировать брики `repvol`. В журнале зафиксировано, что отсутствует
монтирование родительского снимка, на который ссылается `origin_path`.
Исходный логический том и логический том снимка сохранились на каждом сервере.

На всех узлах созданы systemd-юниты монтирования родительского
снимка и добавлена зависимость `RequiresMountsFor` для `glusterd`.
Родительская XFS монтируется только для чтения с параметрами
`ro,nouuid,norecovery`. Затем `glusterd` находит устройство
и монтирует восстановленный брик. При следующей проверке запущенных
машин все три службы `glusterd` работали, оба уровня снимков были
смонтированы на каждом сервере, а все пять томов на клиенте были доступны.
