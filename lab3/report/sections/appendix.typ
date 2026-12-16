#heading(numbering: none)[Приложение. Исходный код программы] <app:source>

#let source(path, lang: "c", size: 9.9pt, breaks: ()) = {
  let lines = read("../../" + path).trim(at: end).split("\n")
  let first = 0
  for last in breaks + (lines.len(),) {
    if first > 0 { pagebreak(weak: true) }
    block(sticky: true)[
      *#raw(path)*#if first > 0 [ (продолжение)]
    ]
    set text(size: size)
    raw(lines.slice(first, last).join("\n").trim(at: end), lang: lang, block: true)
    first = last
  }
}

#source("cache.c")
#source("measurements/benchmark.h")

#pagebreak(weak: true)
#source("measurements/benchmark.c", breaks: (68,))

#pagebreak(weak: true)
#source("measurements/page_size.c", size: 8.7pt)

#pagebreak(weak: true)
#source("measurements/line_stride.c")
#source("measurements/working_set.c")
#source("measurements/l1_associativity.c")

#pagebreak(weak: true)
#metadata(none) <app:plots>
#source("plot-cache.py", lang: "python", breaks: (69, 133))

#pagebreak(weak: true)
#source("watch-cache.py", lang: "python")
#source("run-acer.sh", lang: "bash")
