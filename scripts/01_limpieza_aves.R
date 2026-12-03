# 01_limpieza_aves.R
# Limpia los registros crudos de aves de El Almendral (GBIF): conserva las
# columnas que usamos, separa el occurrenceID en punto, monitoreo y número de
# registro, y agrega el método de muestreo y el origen en español.
#
# Lee:    datos/crudo/aves_paine_ocurrencias_raw.tsv
# Guarda: datos/procesado/aves_paine_ocurrencias_limpio.csv
#
# Los nombres de columna de GBIF (Darwin Core) se mantienen en inglés a
# propósito; las columnas que agregamos están en español. El archivo crudo
# no se modifica.

library(tidyverse)
library(here)

# ---- 1. Lectura -------------------------------------------------------------
aves_crudo <- read_tsv(here("datos", "crudo", "aves_paine_ocurrencias_raw.tsv"),
                       show_col_types = FALSE)

# ---- 2. Limpieza -------------------------------------------------------------
# occurrenceID tiene la forma MMA:GEFMONT:ALM:<punto>:<monitoreo>_<registro>,
# por ejemplo MMA:GEFMONT:ALM:U5:M5_4
partes <- str_split_fixed(aves_crudo$occurrenceID, ":", 5)

aves <- aves_crudo |>
  mutate(
    punto      = partes[, 4],
    monitoreo  = str_extract(partes[, 5], "^M\\d+"),
    n_registro = as.integer(str_extract(partes[, 5], "(?<=_)\\d+")),
    metodo     = str_sub(punto, 1, 1),   # la letra del punto es el método: U, E o N
    origen     = if_else(establishmentMeans == "native", "nativa", "introducida")
  ) |>
  select(gbifID, punto, monitoreo, n_registro, order, family, species,
         individualCount, establishmentMeans, eventDate, metodo, origen)

# ---- 3. Guardar ---------------------------------------------------------------
dir.create(here("datos", "procesado"), showWarnings = FALSE)
write_csv(aves, here("datos", "procesado", "aves_paine_ocurrencias_limpio.csv"))
