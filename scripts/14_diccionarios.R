# 14_diccionarios.R
# Genera el diccionario de datos de las tablas procesadas con
# datawizard::data_codebook() y lo guarda aparte (las etiquetas viven solo en
# la memoria de R y se pierden al guardar en CSV). También guarda las
# versiones de R y de los paquetes usados.
#
# Lee:    datos/procesado/aves_con_dieta.csv  (script 04)
#         datos/procesado/clima_el_milagro_diario.csv  (script 02)
#         datos/procesado/murcielagos_limpio.csv  (script 03)
# Guarda: datos/diccionarios/*_diccionario.csv
#         resultados/session_info.txt
# Paquetes: datawizard
#
# El código arma tipos, faltantes y rangos. El significado de cada variable
# (etiqueta, unidad, fuente) está escrito en el README, tabla "Diccionario de
# variables".

library(tidyverse)
library(here)
library(datawizard)

# Una función para todas las tablas (código DRY: no repetir)
guardar_diccionario <- function(ruta_datos, nombre) {
  tabla <- read_csv(here(ruta_datos), show_col_types = FALSE)
  codebook <- data_codebook(tabla)
  write_csv(as_tibble(codebook),
            here("datos", "diccionarios", paste0(nombre, "_diccionario.csv")))
  invisible(codebook)
}

dir.create(here("datos", "diccionarios"), showWarnings = FALSE)

tablas <- tribble(
  ~ruta_datos,                                     ~nombre,
  "datos/procesado/aves_con_dieta.csv",            "aves_con_dieta",
  "datos/procesado/clima_el_milagro_diario.csv",   "clima_el_milagro_diario",
  "datos/procesado/murcielagos_limpio.csv",        "murcielagos_limpio"
)

# Una vez por tabla, con purrr
pwalk(tablas, \(ruta_datos, nombre) guardar_diccionario(ruta_datos, nombre))

# Versiones usadas
writeLines(capture.output(sessionInfo()), here("resultados", "session_info.txt"))
