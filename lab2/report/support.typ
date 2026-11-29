#let terminal(body, caption) = figure(
  block(
    width: 100%,
    inset: (x: 7pt, y: 5pt),
    fill: luma(248),
    {
      set text(size: 9.4pt)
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
