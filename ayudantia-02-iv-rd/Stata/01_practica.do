* Econometría Aplicada I - Ayudantía 2
* Joaquín Martínez
* práctica: leer las salidas de Stata de MC2E y RD
*
* cómo usarlo: correr un paso a la vez. seleccionar las líneas del paso y
* apretar Ctrl+D (en Mac, Cmd+Shift+D). no hay que cambiar nada para que corra.
* las líneas que parten con * son comentarios y Stata no las ejecuta.
* se necesita internet y Stata 16 o más nuevo.

clear all
set more off


* paso 0. instalar los paquetes de RD (solo los instala si faltan) -------------

capture which rdrobust
if _rc ssc install rdrobust

capture which rddensity
if _rc ssc install rddensity

capture which lpdensity
if _rc ssc install lpdensity


* a) MC2E ----------------------------------------------------------------------
* datos de 50 estados de EE.UU.
*   Y          rent       arriendo mensual, dólares
*   T          hsngval    valor de la vivienda, dólares
*   Z          faminc     ingreso familiar, dólares
*   control    pcturban   % de población urbana


* paso 1. abrir los datos y mirarlos

webuse hsng2, clear
describe rent hsngval faminc pcturban
summarize rent hsngval faminc pcturban


* paso 2. ver en la ayuda cómo se escribe el modelo

help ivregress

* la forma general es
*   ivregress 2sls Y controles (T = Z), opciones
* el control va fuera del paréntesis y Stata lo incluye en las dos etapas


* paso 3. estimar por MC2E y mostrar la primera etapa

ivregress 2sls rent pcturban (hsngval = faminc), first vce(robust)

* mirar primero la tabla de arriba (primera etapa) y después la de abajo (MC2E)
*   primera etapa, faminc     3.184  (0.446)
*   F del encabezado          26.4
*   MC2E, hsngval             0.0032 (0.0007)
*
* para modificar: con otra base, cambiar los nombres de las variables.
* para agregar un control, escribirlo al lado de pcturban


* paso 4. el F del instrumento

* el F del encabezado contrasta faminc y pcturban a la vez. el que importa es este

estat firststage

*   F del instrumento         50.9


* paso 5. verificar que ese F es el t de faminc al cuadrado

regress hsngval faminc pcturban, vce(robust)
display (_b[faminc]/_se[faminc])^2

*   t = 7.13 y t^2 = 50.9
* esto vale porque hay un solo instrumento


* paso 6. comparar con MCO

regress rent hsngval pcturban, vce(robust)

*   MCO, hsngval              0.0015 (0.0005), cerca de la mitad de MC2E


* paso 7 (opcional). las dos etapas a mano, como en el comente 1(d)

regress hsngval faminc pcturban, vce(robust)
predict hsngval_hat, xb
regress rent hsngval_hat pcturban, vce(robust)

*   coeficiente               0.0032, igual que en el paso 3
*   error estándar            0.00066, y en el paso 3 es 0.00074
* si se corre dos veces, predict avisa que hsngval_hat ya existe.
* se arregla con: drop hsngval_hat


* b) RD ------------------------------------------------------------------------
* elecciones al Senado de EE.UU.
*   Y          vote       % de votos del partido en la elección siguiente
*   X          margin     margen de victoria en la elección anterior
*   corte      0          sobre 0 el partido ganó


* paso 8. bajar la base que viene con rdrobust y abrirla

net get rdrobust, from("https://raw.githubusercontent.com/rdpackages/rdrobust/master/stata") replace
use rdrobust_senate.dta, clear
summarize vote margin

* si net get falla (por ejemplo, porque la carpeta no permite guardar), usar
* use "https://raw.githubusercontent.com/rdpackages/rdrobust/master/stata/rdrobust_senate.dta", clear


* paso 9. el gráfico, siempre primero

rdplot vote margin

* para modificar: con nbins(10) hay 10 intervalos a cada lado
* rdplot vote margin, nbins(10)


* paso 10. ver en la ayuda las opciones y qué elige el comando por defecto

help rdrobust

*   c()         corte, por defecto 0
*   h()         ancho de banda, por defecto el óptimo (minimiza el ECM)
*   kernel()    por defecto triangular
*   p()         grado del polinomio, por defecto 1 (una recta)


* paso 11. estimar el efecto

rdrobust vote margin

* dónde mirar en la salida
*   BW est. (h)               17.754
*   Eff. Number of obs.       360 a la izquierda y 323 a la derecha
*   Kernel                    Triangular
*   Order est. (p)            1
*   fila Conventional         7.41 (1.46), este es el efecto
*   fila Robust               p-valor 0.000, intervalo [4.09, 10.92]
*
* para modificar: probar una opción a la vez y comparar
* rdrobust vote margin, h(10)
* rdrobust vote margin, kernel(uniform)
* rdrobust vote margin, p(2)
* con otra base: rdrobust Y X, c(corte)


* paso 12. el signo

* rdrobust siempre calcula derecha menos izquierda.
* con x2 = -margin, los que ganaron quedan a la izquierda del corte

capture drop x2
gen x2 = -margin
rdrobust vote x2

*   fila Conventional         -7.41, mismo tamaño y signo contrario


* paso 13. test de densidad

* H0: la densidad de margin es continua en el corte

rddensity margin, plot graph_opt(xline(0, lpattern(dash)) legend(off) xtitle("margin"))

*   p-valor (fila Robust)     0.38, no se rechaza H0
