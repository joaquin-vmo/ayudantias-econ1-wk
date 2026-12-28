# Econometría Aplicada I - Ayudantía 2
# Joaquín Martínez
# replica Stata/01_analisis.do y guarda las tablas en ../output/tablas

library(haven)
library(fixest)
library(rdrobust)
library(rddensity)

# lineas: filas (contando el encabezado) que llevan una línea debajo
a_latex <- function(tabla, archivo, alineacion, lineas = 1) {
  filas <- c(paste(names(tabla), collapse = " & "), apply(tabla, 1, paste, collapse = " & "))
  filas <- paste(filas, "\\\\")
  filas[lineas] <- paste0(filas[lineas], "\n\\midrule")
  writeLines(c(paste0("\\begin{tabular}{", alineacion, "}"), "\\toprule", filas,
               "\\bottomrule", "\\end{tabular}"),
             file.path("../output/tablas", archivo))
}

# número con d decimales y el signo menos de latex
num <- function(x, d) sub("^-(.*)$", "$-\\1$", sprintf(paste0("%.", d, "f"), x))


# mc2e ------------------------------------------------------------------------

# 50 estados de ee.uu. y = rent, t = hsngval, z = faminc, control = pcturban
casas <- zap_labels(read_dta("https://www.stata-press.com/data/r17/hsng2.dta"))
summary(casas[c("rent", "hsngval", "faminc", "pcturban")])

# primera etapa. el F del encabezado contrasta faminc y pcturban a la vez
etapa1 <- feols(hsngval ~ faminc + pcturban, casas, vcov = "hetero")
etapa1
wald(etapa1, c("faminc", "pcturban"))

# F del instrumento, igual al t^2 de faminc porque hay un solo instrumento
wald(etapa1, "faminc")
tstat(etapa1)["faminc"]^2

# mc2e. la fórmula es y ~ controles | endógena ~ instrumento
# K.adj = FALSE para tener los mismos errores estándar que ivregress
# el F que imprime (17.5) no es robusto, el que va es el 50.9 de arriba
mc2e <- feols(rent ~ pcturban | hsngval ~ faminc, casas, vcov = "hetero", ssc = ssc(K.adj = FALSE))
mc2e

# mco
mco <- feols(rent ~ hsngval + pcturban, casas, vcov = "hetero")
mco

# dos etapas a mano: mismo coeficiente, errores estándar incorrectos
casas$hsngval_hat <- fitted(etapa1)
a_mano <- feols(rent ~ hsngval_hat + pcturban, casas, vcov = "hetero")
a_mano

modelos <- list(mc2e, mco, a_mano)
casa <- c("fit_hsngval", "hsngval", "hsngval_hat")
celda <- function(f, d) mapply(function(m, v) num(f(m)[v], d), modelos, casa)
arriendo <- data.frame(rbind(
  c("Dependiente", "\\texttt{hsngval}", rep("\\texttt{rent}", 3)),
  c("\\texttt{faminc}", num(coef(etapa1)["faminc"], 3), "", "", ""),
  c("", sprintf("(%.3f)", se(etapa1)["faminc"]), "", "", ""),
  c("\\texttt{hsngval}", "", celda(coef, 5)),
  c("", "", sprintf("(%s)", celda(se, 5))),
  c("\\texttt{pcturban}", num(coef(etapa1)["pcturban"], 1),
    num(sapply(modelos, function(m) coef(m)["pcturban"]), 3)),
  c("", sprintf("(%.1f)", se(etapa1)["pcturban"]),
    sprintf("(%.3f)", sapply(modelos, function(m) se(m)["pcturban"]))),
  c("Estados", nobs(etapa1), sapply(modelos, nobs))))
names(arriendo) <- c("", "Primera etapa", "MC2E", "MCO", "A mano")
arriendo
a_latex(arriendo, "p_mc2e.tex", "lcccc", lineas = c(2, 8))


# rd --------------------------------------------------------------------------

# senado de ee.uu. y = vote, x = margin, corte en 0. la base viene con rdrobust
data(rdrobust_RDsenate)
senado <- rdrobust_RDsenate
summary(senado[c("vote", "margin")])

# gráfico
rdplot(senado$vote, senado$margin, x.label = "margin", y.label = "vote", title = "")

# por defecto: corte 0, kernel triangular, recta a cada lado y h que minimiza el ecm
# para cambiarlo: c = , kernel = , p = , h =
rd1 <- rdrobust(senado$vote, senado$margin)
summary(rd1)

# con x2 los que ganaron quedan a la izquierda y el signo se invierte
senado$x2 <- -senado$margin
rd2 <- rdrobust(senado$vote, senado$x2)
summary(rd2)

rds <- list(rd1, rd2)
efecto <- data.frame(
  c("Efecto (fila Conventional)", "", "$p$-valor (fila Robust)", "Intervalo al 95\\,\\% (fila Robust)",
    "Ancho de banda $h$", "Observaciones efectivas, izquierda", "Observaciones efectivas, derecha",
    "Kernel", "Grado del polinomio"),
  sapply(rds, function(r) c(num(r$coef["Conventional", ], 2), sprintf("(%.2f)", r$se["Conventional", ]),
                            sprintf("%.3f", r$pv["Robust", ]),
                            sprintf("[%s]", paste(num(r$ci["Robust", ], 2), collapse = ", ")),
                            sprintf("%.3f", r$bws["h", 1]), r$N_h, r$kernel, r$p)))
names(efecto) <- c("", "Con \\texttt{margin}", "Con \\texttt{x2}")
efecto
a_latex(efecto, "p_rd.tex", "lcc", lineas = c(1, 5))

# test de densidad. h0: la densidad de margin es continua en el corte
densidad <- rddensity(senado$margin)
summary(densidad)
grafico <- rdplotdensity(densidad, senado$margin, xlabel = "margin")
