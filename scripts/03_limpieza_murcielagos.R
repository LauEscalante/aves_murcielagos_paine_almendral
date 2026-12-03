# 03_limpieza_murcielagos.R
# Limpia los registros de murciélagos de El Almendral (Myotis Chile / Proyecto
# GEF Montaña): saca la especie sin autor, separa el occurrenceID en fase y
# sitio, y marca si el registro indica alimentación.
#
# Lee:    datos/crudo/occurrence_murcielagos.txt
# Guarda: datos/procesado/murcielagos_limpio.csv
#
# Fuente: Fernández Latapiat I, Flores Meza S (2021). Registros de murciélagos
# nativos en una plantación de paltos y almendros, comuna de Paine. Versión 1.3.
# Ministerio del Medio Ambiente de Chile. https://doi.org/10.15468/fammcc
# (CC BY 4.0). El archivo crudo es el occurrence.txt del Darwin Core Archive y
# no se modifica.

library(tidyverse)
library(here)

# ---- 1. Lectura ------------------------------------------------------------------
murcielagos_crudo <- read_tsv(here("datos", "crudo", "occurrence_murcielagos.txt"),
                              col_types = cols(.default = col_character()))

# ---- 2. Limpieza -------------------------------------------------------------------
# occurrenceID tiene la forma MMA:GEFMONT:ALM:<fase>:<sitio>, p. ej. ...:LB:BOS_6
partes <- str_split_fixed(murcielagos_crudo$occurrenceID, ":", 5)

murcielagos <- murcielagos_crudo |>
  mutate(
    especie      = str_remove(scientificName, " \\(.*\\)$"),
    fase         = partes[, 4],
    punto        = partes[, 5],
    tipo_fase    = if_else(fase == "LB", "Línea base", "Monitoreo mensual"),
    ambiente     = case_when(
      str_detect(habitat, "^Bosque")           ~ "Bosque",
      str_detect(habitat, "^Plantación")       ~ "Plantación de almendros",
      str_detect(habitat, "^Vegetación mixta") ~ "Vegetación mixta"),
    alimentacion = replace_na(str_detect(occurrenceRemarks, "Alimentación"), FALSE),
    mes          = str_sub(eventDate, 1, 7),
    identificada = especie != "Chiroptera"    # "Chiroptera" = sin especie
  ) |>
  select(occurrenceID, tipo_fase, fase, punto, ambiente, mes, eventDate,
         especie, identificada, alimentacion, occurrenceRemarks)

# ---- 3. Guardar ----------------------------------------------------------------------
dir.create(here("datos", "procesado"), showWarnings = FALSE)
write_csv(murcielagos, here("datos", "procesado", "murcielagos_limpio.csv"))
