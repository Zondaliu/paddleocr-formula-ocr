# Example transcriptions

Each PNG was rendered specifically for this project. The code blocks preserve the text returned by PaddleOCR-VL 1.6. Compare the image with the transcription before using the LaTeX.

## State update

![State update](./01-index.png)

~~~latex
\[x_{k+1}=A x_{k}+B u_{k}\]
~~~

The indices on x and u and the k+1 term match the source.

## Transfer function

![Transfer function](./02-fraction.png)

~~~latex
\[G(s)={\frac{3s+2}{s^{2}+4s+5}}\]
~~~

The numerator and quadratic denominator retain their grouping.

## Definite integral

![Definite integral](./03-integral.png)

~~~latex
\[\int_{0}^{1}t^{2}d t={\textstyle{\frac{1}{3}}}\]
~~~

The limits, exponent and fraction match the source. The model inserted a typographical style command.

## State transition matrix

![State transition matrix](./04-matrix.png)

~~~latex
\[\boldsymbol{A}=\left[\begin{array}{l l}{1}&{h}\\ {0}&{1}\end{array}\right]\]
~~~

Both rows and all four entries match. The input uses a regular italic A. The model added bold styling.
