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

#let modes = (
  seq: ([Послед.], [1 × 1 × 1]),
  omp1: ([OpenMP], [1 × 1 × 1]),
  omp2: ([OpenMP], [1 × 1 × 2]),
  mpi2: ([MPI], [2 × 1 × 1]),
  mpi4: ([MPI], [2 × 2 × 1]),
  hybrid: ([MPI + OpenMP], [2 × 1 × 2]),
)
#let decimal(value, digits) = {
  let parts = str(calc.round(float(value), digits: digits)).split(".")
  let fraction = parts.at(1, default: "")
  parts.first() + "," + fraction + "0" * (digits - fraction.len())
}

#let samples(rows, mode, field) = {
  let runs = rows.filter(row => row.mode == mode)
  runs.map(row => float(row.at(field))).sorted()
}

#let median(values) = {
  let middle = calc.floor(values.len() / 2)
  (values.at(middle) + values.at(values.len() - middle - 1)) / 2
}

#let trials = csv("/results/timings.csv", row-type: dictionary)
#let summary = csv("/results/summary.csv", row-type: dictionary)
