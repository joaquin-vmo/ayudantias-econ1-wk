* Econometría Aplicada I - Ayudantía 2
* Joaquín Martínez
* práctica en Stata: MC2E y RD
*
* se corre un paso a la vez: seleccionar las líneas y apretar Ctrl+D (Mac: Cmd+Shift+D)

clear all
set more off

* instala los paquetes de RD si faltan (necesita internet)
capture which rdrobust
if _rc ssc install rdrobust
capture which rddensity
if _rc ssc install rddensity
capture which lpdensity
if _rc ssc install lpdensity


* ==============================================================================
* a) MC2E
* ==============================================================================
* pregunta: ¿cuánto sube el arriendo cuando sube el valor de la vivienda?
* datos: 50 estados de EE.UU.
*   Y = rent (arriendo)           T = hsngval (valor de la vivienda)
*   Z = faminc (ingreso)          control = pcturban (% urbano)


* MC2E, paso 1. abrir los datos y ver promedios, mínimos y máximos -------------
webuse hsng2, clear
summarize rent hsngval faminc pcturban


* MC2E, paso 2. estimar por MC2E -----------------------------------------------
* se escribe: ivregress 2sls Y control (T = Z)
* first muestra la primera etapa y vce(robust) usa errores robustos
help ivregress
ivregress 2sls rent pcturban (hsngval = faminc), first vce(robust)

* salen dos tablas
* la primera es la primera etapa. faminc = 3.18: con 1 dólar más de ingreso,
*   la vivienda vale 3.18 dólares más
* la segunda es MC2E. hsngval = 0.0032: si la vivienda vale 1000 dólares más,
*   el arriendo sube 3.2 dólares al mes
* pcturban está en las dos, porque el control va en ambas etapas


* MC2E, paso 3. ver si el instrumento es fuerte --------------------------------
estat firststage

* F = 50.9, mayor que 10
* no es el F de 26.4 que sale sobre la primera etapa. ese contrasta faminc y
*   pcturban juntos, y acá interesa solo el instrumento


* MC2E, paso 4. comprobar que ese F es el t de faminc al cuadrado --------------
* _b[faminc] es el coeficiente y _se[faminc] su error estándar
regress hsngval faminc pcturban, vce(robust)
display (_b[faminc]/_se[faminc])^2

* da 50.9, igual que en el paso 3. coinciden porque hay un solo instrumento


* MC2E, paso 5. comparar con MCO -----------------------------------------------
regress rent hsngval pcturban, vce(robust)

* hsngval = 0.0015, cerca de la mitad que con MC2E (0.0032)


* MC2E, paso 6. opcional: hacer MC2E a mano, como en el comente 1(d) -----------
* predict guarda el hsngval que predice la primera etapa
regress hsngval faminc pcturban, vce(robust)
capture drop hsngval_hat
predict hsngval_hat, xb
regress rent hsngval_hat pcturban, vce(robust)

* el coeficiente es el mismo del paso 2 (0.0032)
* el error estándar no: 0.00066 a mano y 0.00074 con ivregress. el correcto es
*   el de ivregress


* ==============================================================================
* b) RD
* ==============================================================================
* pregunta: ¿ganar una elección ayuda al partido en la siguiente?
* datos: elecciones al Senado de EE.UU.
*   Y = vote (% de votos en la elección siguiente)
*   X = margin (margen de victoria en la anterior). corte en 0: sobre 0 ganó


* RD, paso 1. bajar los datos y abrirlos ---------------------------------------
net get rdrobust, from("https://raw.githubusercontent.com/rdpackages/rdrobust/master/stata") replace
use rdrobust_senate.dta, clear

* si da error, borrar el * de la línea siguiente y correrla
* use "https://raw.githubusercontent.com/rdpackages/rdrobust/master/stata/rdrobust_senate.dta", clear


* RD, paso 2. graficar, siempre antes de estimar -------------------------------
rdplot vote margin

* cada punto es el promedio de vote en un intervalo de margin
* el salto entre las dos curvas en 0 es lo que queremos estimar


* RD, paso 3. estimar el salto -------------------------------------------------
* se escribe: rdrobust Y X
help rdrobust
rdrobust vote margin

* qué eligió el comando por nosotros
*   corte                       0
*   Kernel                      Triangular
*   Order est. (p)              1, una recta a cada lado
*   BW est. (h)                 17.754, el que minimiza el ECM
*   Eff. Number of obs.         360 a la izquierda y 323 a la derecha
* el resultado
*   Conventional                7.41: ganar suma 7.41 puntos de votos
*   Robust                      p-valor 0.000 e intervalo [4.09, 10.92]
* se reporta el efecto de Conventional con el p-valor y el intervalo de Robust


* RD, paso 4. cambiar una opción a la vez y comparar con el paso 3 -------------
rdrobust vote margin, h(10)
rdrobust vote margin, kernel(uniform)
rdrobust vote margin, p(2)

* h() es el ancho de banda, kernel() los pesos y p() el grado del polinomio
* Conventional da 7.98, 7.20 y 8.05. cambia poco, así que el resultado no depende
*   de una sola opción
* si el corte no fuera 0, se agrega c(), por ejemplo c(475)


* RD, paso 5. ver qué pasa con el signo ----------------------------------------
* x2 es margin al revés, así que los que ganaron quedan a la izquierda
capture drop x2
gen x2 = -margin
rdrobust vote x2

* da -7.41: mismo tamaño y signo contrario
* rdrobust siempre calcula derecha menos izquierda. si los tratados están a la
*   izquierda del corte, hay que cambiarle el signo


* RD, paso 6. test de densidad: ver si hay manipulación ------------------------
* H0: la densidad de margin es continua en el corte
rddensity margin, plot graph_opt(xline(0, lpattern(dash)) legend(off) xtitle("margin"))

* p-valor = 0.38 en la fila Robust. no se rechaza H0
* no hay evidencia de manipulación, pero eso no demuestra que no exista
