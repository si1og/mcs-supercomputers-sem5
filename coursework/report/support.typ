#let data-table(columns, header, caption: none, ..cells) = figure(
  {
    set text(size: 11.5pt)
    set par(justify: false, first-line-indent: 0pt)
    table(
      columns: columns,
      align: left + horizon,
      stroke: 0.45pt + luma(155),
      inset: (x: 5pt, y: 4pt),
      table.header(..header.map(cell => table.cell(fill: luma(242), strong(cell)))),
      ..cells.pos(),
    )
  },
  caption: caption,
)
