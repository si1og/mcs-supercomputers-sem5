#import "@local/poly-report:0.1.2": report, report-outline

#show: report
#set document(
  title: "Параллельное вычисление сходства игр Steam с использованием MPI и OpenMP",
  author: "Семенов И. А.",
)

#set page(numbering: none)
#include "title.typ"
#pagebreak()

#set page(numbering: "1")
#counter(page).update(1)
#heading(numbering: none, outlined: false)[Реферат]

В работе исследуется производительность последовательного, многопоточного
и распределённого расчёта сходства игр по времени активности пользователей
Steam. Исходный набор содержит 8~570~235 записей о 79~306 пользователях
и 4~891 игре. Сходство определяется по матрице Грама и косинусной нормировке.

На двух виртуальных машинах с двумя виртуальными ядрами на каждой
испытаны шесть конфигураций. Для каждой выполнено пять замеров.
Во всех прогонах матрица совпала с последовательным эталоном.
Для повышения локальности обход по пользователям заменён вычислением
по строкам матрицы. В парном эксперименте на двух потоках OpenMP
медианное время вычисления снизилось с 0,547 до 0,235~с. В основной
серии оптимизированный OpenMP с двумя потоками дал ускорение полного
времени в 1,19 раза относительно последовательного варианта. Для
распределённых конфигураций отдельно оценены затраты на раздачу данных
и редукцию.

*Ключевые слова:* параллельные вычисления, MPI, OpenMP, матрица Грама,
косинусное сходство, игровая активность, ускорение.

#pagebreak()
#report-outline(depth: 2)
#pagebreak()
#include "sections/task.typ"
#pagebreak(weak: true)
#include "sections/method.typ"
#pagebreak(weak: true)
#include "sections/implementation.typ"
#pagebreak(weak: true)
#include "sections/results.typ"
#pagebreak(weak: true)
#include "sections/optimization-comparison.typ"
#pagebreak(weak: true)
#include "sections/conclusion.typ"
#pagebreak(weak: true)
#include "sections/references.typ"
