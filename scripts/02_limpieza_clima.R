# 02_limpieza_clima.R
# Limpia el clima diario de la estación El Milagro (Buin), Red Agrometeorológica
# de INIA: deja una fila por día con temperatura media, mínima y máxima, y lluvia.
#
# Lee:    datos/crudo/clima_inia_el_milagro_diario.xlsx
# Guarda: datos/procesado/clima_el_milagro_diario.csv
#
# Fuente: INIA, www.agrometeorologia.cl. Descarga: CONSULTAR DATOS > El Milagro,
# Buin > Desde 2019 Hasta 2020 > frecuencia "Día" > Excel.
# El Excel trae 5 filas de encabezado del sitio y notas de uso al final, que se
# descartan aquí. El archivo crudo no se modifica.

library(tidyverse)
library(here)
library(readxl)

# ---- 1. Lectura y limpieza ----------------------------------------------------
clima_diario <- read_excel(here("datos", "crudo", "clima_inia_el_milagro_diario.xlsx"),
                           skip = 5) |>
  select(fecha = 1, temp_media = 2, temp_min = 3, temp_max = 4, lluvia = 5) |>
  mutate(fecha = suppressWarnings(as.Date(fecha, format = "%d-%m-%Y"))) |>
  filter(!is.na(fecha)) |>     # se descartan las filas de encabezado y de notas
  mutate(across(c(temp_media, temp_min, temp_max, lluvia), as.numeric))

# ---- 2. Guardar -----------------------------------------------------------------
dir.create(here("datos", "procesado"), showWarnings = FALSE)
write_csv(clima_diario, here("datos", "procesado", "clima_el_milagro_diario.csv"))