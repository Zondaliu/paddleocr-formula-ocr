# Example transcriptions

I wanted to turn the formulas boxed in my lecture slides into editable LaTeX for a separate set of study notes. These examples show what my local PaddleOCR-VL 1.6 server returned.

## Sample PDF

The extractor found two yellow formula boxes on page 1. I ran OCR on both crops. [Boxed formulas PDF](boxed-formulas.pdf)

`boxed-formulas_p0001_b01.png`

~~~latex
\[x_{k+1}=A\,x_{k}+B\,u_{k}\]
~~~

`boxed-formulas_p0001_b02.png`

~~~latex
\[E_{k}=\tfrac{1}{2}m\,v^{2}\]
~~~

## Standalone PNGs

### State update

![State update](./01-index.png)

~~~latex
\[x_{k+1}=A x_{k}+B u_{k}\]
~~~

### Transfer function

![Transfer function](./02-fraction.png)

~~~latex
\[G(s)={\frac{3s+2}{s^{2}+4s+5}}\]
~~~

### Definite integral

![Definite integral](./03-integral.png)

~~~latex
\[\int_{0}^{1}t^{2}d t={\textstyle{\frac{1}{3}}}\]
~~~

The model added `\textstyle` to the fraction.

### State transition matrix

![State transition matrix](./04-matrix.png)

~~~latex
\[\boldsymbol{A}=\left[\begin{array}{l l}{1}&{h}\\ {0}&{1}\end{array}\right]\]
~~~

The input uses an italic *A*. The model added `\boldsymbol`.
