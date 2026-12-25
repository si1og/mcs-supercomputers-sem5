#import "@local/poly-report:0.1.2": image-figure

#import "../support.typ": data-table, modes, decimal, samples, median, summary

= Сравнение до и после оптимизации

На одном стенде проведены две серии по пять замеров для каждой
из шести конфигураций. В первой серии использован обход по пользователям,
во второй — по строкам матрицы. В отдельном парном эксперименте
порядок запуска версий менялся после каждой пары
(рис.~#ref(<fig:locality>, supplement: none)).

== Полное и вычислительное время

#image-figure(
  image("/results/before-after-runtime.png", width: 100%),
  [Медианы до и после оптимизации. Штриховка показывает исходную версию, отрезки - диапазон пяти прогонов],
) <fig:before-after-runtime>

На рис.~#ref(<fig:before-after-runtime>, supplement: none) показан разброс замеров,
а в таблице~#ref(<tab:versions>, supplement: none) приведены медианы для обеих версий.

#let initial = csv("/results/before-optimization/timings.csv", row-type: dictionary)
#let comparison = summary.map(row => {
  (..modes.at(row.mode),
   decimal(median(samples(initial, row.mode, "compute_s")), 3), decimal(row.compute_s, 3),
   decimal(median(samples(initial, row.mode, "total_s")), 3), decimal(row.total_s, 3))
}).flatten()
#data-table(
  (1.45fr, 1fr, 1fr, 1fr, 1fr, 1fr),
  ([Режим], [Схема], [Матрица до, с], [Матрица после, с], [Полное до, с], [Полное после, с]),
  ..comparison,
  caption: [Медианное время до и после оптимизации во всех режимах],
) <tab:versions>

В гибридном режиме расчёт матрицы ускорился в 4,28 раза, а полное
время сократилось на треть. Оптимизация затрагивает запись элементов
матрицы. В обеих версиях требуется прочитать весь CSV и объединить
частичные матрицы на первом узле.

== Ускорение относительно последовательной версии

#image-figure(
  image("/results/before-after-speedup.png", width: 92%),
  [Ускорение до и после изменения порядка обхода],
) <fig:before-after-speedup>

Для каждой серии ускорение рассчитано относительно последовательной
версии с тем же порядком обхода (рис.~#ref(<fig:before-after-speedup>, supplement: none)).
При обходе по пользователям выигрыш гибридного режима на расчёте
матрицы составил 0,043~с, при обходе по строкам — 0,297~с.
Во втором случае экономия превысила расходы MPI в 0,120~с
(табл.~#ref(<tab:mpi-cost>, supplement: none)).

== Сопоставление этапов обработки

#image-figure(
  image("/results/before-after-stages.png", width: 89%),
  [Медианное время этапов до и после оптимизации],
) <fig:before-after-stages>

При четырёх процессах MPI редукция после оптимизации заняла
в 4,8 раза больше времени, чем расчёт матрицы
(рис.~#ref(<fig:before-after-stages>, supplement: none)). Порядок обхода изменился,
а число и размер объединяемых матриц остались прежними.

В обеих сериях минимальная медиана полного времени получена
при двух потоках OpenMP
(табл.~#ref(<tab:versions>, supplement: none)). На одном узле потоки записывают
результат в общую матрицу без обмена по сети.
