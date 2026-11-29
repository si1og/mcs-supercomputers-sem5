#pagebreak()

= Результаты работы

Для проверки прямого и обратного преобразования использовано число $11,55$.
Программа сформировала представление

$
  11,55_10 arrow.r
  underbrace(0, "знак") quad
  underbrace(10000010, "экспонента") quad
  underbrace(0111001, "мантисса").
$

Результат прямого и обратного преобразований приведён в
листинге~#ref(<lst:conversion-example>, supplement: none).

#figure(
  {
    set text(size: 8pt)
    raw(read("../listings/conversion-example.txt"), block: true)
  },
  caption: [Преобразование числа $11,55$ в формат bfloat16 и обратно],
  kind: "listing",
  supplement: [Листинг],
) <lst:conversion-example>

При декодировании получено значение $11,5625$. Абсолютная ошибка равна
$0,0125$ и обусловлена округлением семибитной мантиссы.

#pagebreak()
