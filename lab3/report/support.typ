#let c-listing(file, name, caption) = {
  let source = read("../measurements/" + file)
  // В модулях измерений закрывающая скобка функции стоит в начале строки.
  let function = source.match(regex("(?ms)^[a-z_ ]+ " + name + "\\(.*?^\\}"))
  assert(function != none, message: "Не найдена функция " + name + " в " + file)
  let code = function.text.replace(regex("(?m)^[ \t]*//.*\n|[ \t]+//.*$"), "")
  figure(
    {
      set text(size: 11.5pt)
      raw(code, lang: "c", block: true)
    },
    caption: caption,
    kind: "listing",
  )
}

#let terminal(body, caption) = figure(
  block(
    width: 100%,
    inset: (x: 7pt, y: 5pt),
    fill: luma(248),
    {
      set text(size: 12pt)
      set par(justify: false, first-line-indent: 0pt, leading: 3.1pt)
      body
    },
  ),
  caption: caption,
  kind: "listing",
)

#let data-table(columns, header, caption: none, ..cells) = figure(
  {
    set text(size: 11.5pt)
    set par(justify: false, first-line-indent: 0pt)
    table(
      columns: columns,
      align: left + horizon,
      stroke: 0.45pt + luma(155),
      inset: (x: 6pt, y: 5pt),
      table.header(..header.map(cell => table.cell(fill: luma(242), strong(cell)))),
      ..cells.pos(),
    )
  },
  caption: caption,
)
