#import "@local/poly-report:0.1.2": code-listing
#import "../support.typ": data-table

#let dataset = read("/src/dataset.cpp")
#let similarity = read("/src/similarity.cpp")

// Выбирать фрагмент по границам кода, чтобы не зависеть от номеров строк.
#let fragment(source, first, last) = {
  let lines = source.split("\n")
  let first-line = lines.position(line => line.trim().starts-with(first))
  assert(first-line != none, message: "Не найдено начало листинга: " + first)
  let rest = lines.slice(first-line)
  let end = rest.position(line => line.trim() == last)
  assert(end != none, message: "Не найден конец листинга: " + last)
  let indent = rest.first().match(regex("^ *")).text
  rest.slice(0, end + 1).map(line => line.trim(indent, at: start, repeat: false)).join("\n")
}

#let snippet(source, caption, lang: "cpp") = block(width: 100%, breakable: false)[
  #show raw.where(block: true): set text(size: 10.5pt)
  #code-listing(source, caption, lang: lang)
]

= Реализация программы

Программа написана на C++17. Класс `CsvDatasetLoader` загружает CSV,
а `SimilarityProcessor` вычисляет матрицу Грама и сходство игр.
Функция `main` выбирает метод по первому аргументу командной строки.

#data-table(
  (0.8fr, 1fr, 2.4fr),
  ([Флаг], [Метод], [Распределение работы]),
  [`--seq`], [`sequential`], [Один поток обходит все строки матрицы.],
  [`--omp`], [`openMp`], [Потоки одного процесса делят строки матрицы.],
  [`--mpi`], [`mpi`], [Процессы получают группы пользователей и вычисляют частичные матрицы в один поток.],
  [`--hybrid`], [`hybrid`], [В каждом процессе MPI потоки OpenMP делят строки частичной матрицы.],
  caption: [Выбор режима вычислений],
) <tab:modes>

== Сборка и запуск

Зависимости программы и скрипта построения графиков приведены
в таблице~#ref(<tab:libraries>, supplement: none).

#data-table(
  (1fr, 2.3fr),
  ([Библиотека], [Применение]),
  [Стандартная библиотека C++17], [Чтение CSV, разбор чисел, сортировка, работа с массивами и замер времени.],
  [OpenMP (`libgomp`)], [Параллельные циклы и определение числа потоков #link(<src:openmp>, "[4]").],
  [Open MPI (`libmpi`)], [Распределение данных между процессами и суммирование матриц #link(<src:scatter>, "[5]"), #link(<src:reduce>, "[6]").],
  [Matplotlib], [Построение графиков по замерам в `plot.py`.],
  caption: [Библиотеки и их назначение],
) <tab:libraries>

На `mpi01` из каталога проекта собирается один исполняемый файл
для всех режимов. Обёртка `mpicxx` подключает MPI, а параметр
`-fopenmp` включает поддержку директив OpenMP.

#let build = "mpi_dir=/usr/lib64/mpi/gcc/openmpi5
mkdir -p build
\"$mpi_dir/bin/mpicxx\" -O3 -std=c++17 -fopenmp \\
  src/main.cpp src/dataset.cpp src/similarity.cpp \\
  -Wl,-rpath,\"$mpi_dir/lib64\" -o build/similarity"
#snippet(build, [Сборка программы на узле mpi01], lang: "bash") <lst:build>

Для распределённых запусков файл `build/similarity` копируется на
`mpi02` по тому же абсолютному пути. Входной CSV размещается на
`mpi01`. Второй узел получает данные через MPI.

Обёртка `mpi-run` вызывает `mpirun` со списком узлов и настройками
внутренней сети. Команды ниже выполняются из каталога проекта.

#snippet(
  "input=~/coursework-mpi/data/user_final.csv
bin=\"$PWD/build/similarity\"
mpi=~/coursework-mpi/mpi-run

\"$bin\" --seq \"$input\" save reference.bin
OMP_NUM_THREADS=2 \"$bin\" --omp \"$input\" check reference.bin

export OMP_NUM_THREADS=1
\"$mpi\" -n 2 --map-by ppr:1:node -x OMP_NUM_THREADS \\
  \"$bin\" --mpi \"$input\" check reference.bin

export OMP_NUM_THREADS=2
\"$mpi\" -n 2 --map-by ppr:1:node:PE=2 -x OMP_NUM_THREADS \\
  \"$bin\" --hybrid \"$input\" check reference.bin",
  [Запуск четырёх режимов с проверкой матрицы],
  lang: "bash",
) <lst:run>

Аргумент `save` сохраняет треугольник матрицы в двоичном файле.
При запуске с `check` программа сверяет все целочисленные элементы
и длину файла с последовательным эталоном. Проверка выполняется
после остановки таймера.

Для повторения всей серии скрипт `benchmark.sh` принимает путь к CSV,
имя нового каталога результатов и число повторов.

#snippet(
  "./scripts/benchmark.sh \"$input\" experiment 5",
  [Запуск шести конфигураций с пятью повторами],
  lang: "bash",
) <lst:bench>

В файле `timings.csv` сохраняются замеры отдельных этапов,
в `top10.csv` - идентификаторы игр и оценки сходства.

== Загрузка и подготовка данных

Загрузчик проверяет заголовок и разбирает четыре поля CSV.
После чтения каждого числа через `std::from_chars` проверяется
разделитель полей или конец строки.

#let load-loop = dataset.match(regex("(?ms)^  while \\(std::getline.*?^  \\}")).text
#snippet(
  load-loop.replace(regex("(?m)^  "), ""),
  [Чтение строк CSV и проверка числовых полей],
) <lst:load>

Из строки сохраняются идентификаторы пользователя и игры и время
`playtime_forever`. После сортировки по пользователю и игре повторы
попадают в одну группу. Загрузчик выбирает максимальное время
внутри группы.

#snippet(
  fragment(dataset, "const auto game = rows[i].game;", "} while (i < rows.size() && rows[i].user == user && rows[i].game == game);"),
  [Сведение повторов одной пары к максимальному времени],
) <lst:duplicates>

Для хранения ненулевых элементов $A$ нужны два массива.
В `entries` старшие 32 бита записи содержат индекс игры, младшие -
время. Плотные индексы игр лежат в диапазоне от 0 до 4~890.

В массиве `ends` хранится позиция за последней записью пользователя.
Начало его диапазона совпадает с концом предыдущего. Для первого
пользователя отсчёт начинается с нуля.

== Накопление строки матрицы Грама

Для $i <= j$ значение $G_(j i)$ хранится по смещению
$frac(j (j + 1), 2) + i$ в одномерном массиве. Треугольник матрицы
из 4~891 игры занимает 91,3~МиБ. Самая длинная строка содержит
4~891 элемент и занимает около 38,2~КиБ.

Функция `indexRows` группирует вклады пользователей по индексу игры
$j$. Для каждой записи она запоминает диапазон от первой игры
пользователя до игры $j$ включительно.

#let kernel = similarity.match(regex("(?ms)^void accumulateRow\\(.*?^\\}")).text
#snippet(kernel, [Накопление строки матрицы Грама], lang: "cpp") <lst:kernel>

Последняя запись диапазона задаёт множитель $A_(u j)$.
Внутренний цикл умножает его на все $A_(u i)$ с $i <= j$.
Слагаемые формулы~(#ref(<eq:gram>, supplement: none)) накапливаются
в пределах одной строки. При $i = j$ в диагональный элемент
добавляется квадрат времени.

== Последовательный режим

Метод `sequential` вызывает `computeSequential`. После построения
индекса один поток последовательно заполняет треугольник матрицы.

#snippet(
  similarity.match(regex("(?ms)^Matrix computeSequential\\(.*?^\\}")).text,
  [Последовательный обход строк],
) <lst:seq>

== Распределение строк между потоками OpenMP

Метод `openMp` передаёт расчёт функции `computeOpenMp`. Потоки
получают блоки по восемь строк. Поток, закончивший блок, берёт
следующий #link(<src:openmp>, "[4]").

#snippet(
  fragment(similarity, "#pragma omp parallel", "return matrix;"),
  [Распределение строк общей матрицы между потоками],
) <lst:omp>

Строки разной длины требуют разного числа обновлений. Динамическая
выдача блоков позволяет перераспределять работу между потоками.
Каждый поток обновляет только свои строки общей матрицы.

== Распределение данных между процессами MPI

Нулевой ранг читает CSV на `mpi01` и сообщает число игр всем процессам
через `MPI_Bcast`. Для деления пользователей функция `distribute`
строит префиксные суммы нагрузки $w_u$ по формуле~(#ref(<eq:work>, supplement: none)).
Границы выбираются двоичным поиском по долям суммарной работы.

Все записи одного пользователя получает один процесс. Сначала
`MPI_Scatter` сообщает число пользователей, число записей и смещение блока.
Два вызова `MPI_Scatterv` передают концы диапазонов и записи
со временем игры #link(<src:scatter>, "[5]").

#snippet(
  fragment(similarity, "std::array<int, 3> shape", "return local;"),
  [Передача пользовательских блоков переменной длины],
) <lst:distribute>

Из полученных границ вычитается начальное смещение блока.
В локальном буфере отсчёт начинается с нуля.

== Вычисление в режимах MPI и MPI + OpenMP

В режиме `--mpi` метод `mpi` передаёт в `distributed` значение
`threaded = false`. Каждый процесс рассчитывает свой вклад
по последовательному алгоритму.

В режиме `--hybrid` метод `hybrid` передаёт `threaded = true`.
В каждом процессе строки матрицы распределяются между потоками OpenMP.
К коллективным операциям MPI обращается только основной поток.
Поэтому при инициализации запрашивается режим `MPI_THREAD_FUNNELED`.

#snippet(
  fragment(similarity, "if (threaded) {", "result.computeTime = secondsSince(stage);"),
  [Выбор локального алгоритма для MPI и MPI + OpenMP],
) <lst:hybrid>

После барьера каждый процесс передаёт свой треугольник матрицы
в редукцию. Операция `MPI_SUM` складывает матрицы по формуле~(#ref(<eq:reduce>, supplement: none))
#link(<src:reduce>, "[6]").

#snippet(
  fragment(similarity.split("Calculation SimilarityProcessor::distributed").last(),
           "if (rank == 0) {", "result.reduceTime = secondsSince(stage);"),
  [Объединение частичных матриц на нулевом ранге],
) <lst:reduce>

== Получение и проверка результата

На нулевом ранге метод `topGames` выбирает игру Civilization V
с идентификатором 8930. Для каждой другой игры с ненулевой нормой
он вычисляет косинусное сходство по формуле~(#ref(<eq:cosine>, supplement: none)).

#snippet(
  fragment(similarity, "if (game != query && norm != 0)", "}"),
  [Расчёт косинусного сходства для пары игр],
) <lst:score>

Функция `std::partial_sort` отбирает десять максимальных оценок.
При равенстве оценок первой идёт игра с меньшим идентификатором.
