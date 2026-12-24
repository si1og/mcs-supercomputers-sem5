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
