#import "@local/poly-report:0.1.2": large, latex-size

#set text(size: latex-size.normalsize)
#v(12mm)
#align(center)[
  Министерство науки и высшего образования Российской Федерации \
  Санкт-Петербургский политехнический университет Петра Великого

  #v(4mm)
  Институт компьютерных наук и кибербезопасности \
  Высшая школа технологий искусственного интеллекта \
  Направление: 02.03.01 «Математика и компьютерные науки»
]

#v(27mm)
#align(center, large[
  Курсовая работа \
  По дисциплине: «Архитектура суперкомпьютеров» \
  #v(3mm)
  На тему: \
  «Исследование эффективности параллельных вычислений с использованием MPI и OpenMP»
])

#v(41mm)
#let signature = box(width: 35mm, height: 0.7em, stroke: (bottom: 0.5pt))[]
#grid(
  columns: (1fr, 38mm, auto),
  align: (left, center + horizon, left + horizon),
  row-gutter: 9mm,
  [Выполнил студент \ группы 5130201/40002], signature, [Семенов И. А.],
  [Проверил \ преподаватель], signature, [Чуватов М. В.],
)

#v(17.5mm)
#align(right)[«#box(width: 9mm, height: 0.7em, stroke: (bottom: 0.5pt))[]» #signature 2026 г.]
#v(1fr)
#align(center)[Санкт-Петербург \ 2026]
#v(-7mm)
