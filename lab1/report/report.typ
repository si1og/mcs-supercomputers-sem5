#import "@local/poly-report:0.1.0": report, report-outline

#show: report
#show figure.where(kind: "listing"): set block(breakable: false)
#set document(title: "Лабораторная работа № 1. Представление дробных чисел в формате bfloat16")

#set page(numbering: none)
#include "tex/pages/title.typ"

#set page(numbering: "1")
#counter(page).update(1)
#report-outline()
#pagebreak()

#include "sections/task.typ"
#include "sections/math.typ"
#include "sections/implementation.typ"
#include "sections/results.typ"
#include "sections/conclusion.typ"
#include "sections/references.typ"
