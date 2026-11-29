#import "@local/poly-report:0.1.0": report, report-outline

#show: report
#show figure.where(kind: "listing"): set block(breakable: false)
#set document(
  title: "Лабораторная работа № 2. Установка и настройка GlusterFS",
  author: "Семенов И. А.",
)

#set page(numbering: none)
#include "tex/pages/title.typ"

#set page(numbering: "1")
#counter(page).update(1)
#report-outline(depth: 2)
#pagebreak()

#include "sections/task.typ"
#pagebreak(weak: true)
#include "sections/implementation.typ"
#pagebreak(weak: true)
#include "sections/results.typ"
#include "sections/conclusion.typ"
#pagebreak()
#include "sections/references.typ"
