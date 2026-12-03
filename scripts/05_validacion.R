# 05_validacion.R
# Valida las cuatro fuentes de datos (aves, clima, murciélagos y dieta) en dos
# momentos: los datos crudos, antes de limpiar, y los datos procesados, después
# de limpiar. Cada criterio es de uno de tres tipos:
#   - estructural: columnas, tipos, filas, duplicados
#   - contenido: faltantes y consistencia entre columnas
#   - dominio: valores dentro de lo esperable (rangos, categorías, fechas)
#
# Lee:    datos/crudo/ y datos/procesado/ (scripts 01 a 04)
# Guarda: nada. Si algún criterio falla con los datos reales, el script se
#         detiene con un error para no analizar datos que no cumplen lo esperado.

library(tidyverse)
library(here)
library(readxl)

# Imprime una línea por criterio y devuelve TRUE o FALSE
reportar <- function(criterio, tipo, ok) {
  ok <- isTRUE(ok)
  cat(sprintf("%-60s (%s): %s\n", criterio, tipo, ifelse(ok, "OK", "FALLA")))
  ok
}

# ---- 1. Aves ------------------------------------------------------------------------
validar_aves_crudo <- function(d) {
  cat("\nAVES, datos crudos\n")
  all(c(
    reportar("Están las columnas esperadas", "estructural",
             all(c("gbifID", "occurrenceID", "order", "family", "species",
                   "individualCount", "establishmentMeans", "eventDate") %in% names(d))),
    reportar("gbifID único", "estructural", !anyDuplicated(d$gbifID)),
    reportar("occurrenceID único y con el formato esperado", "estructural",
             !anyDuplicated(d$occurrenceID) &&
               all(str_detect(d$occurrenceID, "^MMA:GEFMONT:ALM:[UEN][0-9]+:M[1-8]_[0-9]+$"))),
    reportar("individualCount entero >= 1, sin NA", "contenido",
             all(!is.na(d$individualCount) & d$individualCount >= 1 &
                   d$individualCount == round(d$individualCount))),
    reportar("establishmentMeans es native o introduced, sin NA", "contenido",
             all(d$establishmentMeans %in% c("native", "introduced"))),
    reportar("species sin NA", "contenido", !anyNA(d$species)),
    reportar("Fechas entre diciembre de 2019 y octubre de 2020", "dominio",
             all(as.Date(d$eventDate) >= as.Date("2019-12-01") &
                   as.Date(d$eventDate) <= as.Date("2020-10-31")))
  ))
}

validar_aves <- function(datos, n_crudo = nrow(datos)) {
  cat("\nAVES, datos procesados\n")
  nocturnas <- datos$metodo %in% "N"   # según la tabla de eventos, N solo en M5, M7 y M8
  all(c(
    reportar("individualCount es numérico", "estructural", is.numeric(datos$individualCount)),
    reportar("Método U, E o N, sin NA", "contenido", all(datos$metodo %in% c("U", "E", "N"))),
    reportar("Monitoreo M1 a M8, sin NA", "contenido", all(datos$monitoreo %in% paste0("M", 1:8))),
    reportar("individualCount entero >= 1, sin NA", "contenido",
             all(!is.na(datos$individualCount) & datos$individualCount >= 1 &
                   datos$individualCount == round(datos$individualCount))),
    reportar("El método coincide con la letra del punto", "contenido",
             all(datos$metodo == str_sub(datos$punto, 1, 1))),
    reportar("El origen coincide con establishmentMeans", "contenido",
             all(datos$origen == if_else(datos$establishmentMeans == "native",
                                         "nativa", "introducida"))),
    reportar("La limpieza no perdió filas", "contenido", nrow(datos) == n_crudo),
    reportar("N solo en M5, M7 y M8", "coherencia",
             all(datos$monitoreo[nocturnas] %in% c("M5", "M7", "M8")))
  ))
}

# ---- 2. Clima -------------------------------------------------------------------------
cols_clima <- c("temp_media", "temp_min", "temp_max", "lluvia")

# Misma lectura que en 02_limpieza_clima.R, pero sin convertir a número, para
# poder detectar texto inesperado
leer_clima_crudo <- function() {
  read_excel(here("datos", "crudo", "clima_inia_el_milagro_diario.xlsx"), skip = 5) |>
    select(fecha = 1, temp_media = 2, temp_min = 3, temp_max = 4, lluvia = 5) |>
    mutate(fecha = suppressWarnings(as.Date(fecha, format = "%d-%m-%Y"))) |>
    filter(!is.na(fecha)) |>
    mutate(across(all_of(cols_clima), as.character))
}

es_numero <- function(x) {
  n <- suppressWarnings(as.numeric(x))
  sum(is.na(n)) == sum(is.na(x))
}

validar_clima_crudo <- function(d) {
  cat("\nCLIMA, datos crudos\n")
  all(c(
    reportar("731 filas con fecha válida (2019 y 2020 completos)", "estructural", nrow(d) == 731),
    reportar("Sin fechas repetidas", "estructural", !anyDuplicated(d$fecha)),
    reportar("Las 4 variables son números, sin texto inesperado", "contenido",
             all(map_lgl(d[cols_clima], es_numero))),
    reportar("Fechas entre 2019-01-01 y 2020-12-31", "dominio",
             min(d$fecha) == as.Date("2019-01-01") & max(d$fecha) == as.Date("2020-12-31"))
  ))
}

validar_clima <- function(d, n_crudo = nrow(d)) {
  cat("\nCLIMA, datos procesados\n")
  all(c(
    reportar("Están las 5 columnas esperadas", "estructural",
             all(c("fecha", cols_clima) %in% names(d))),
    reportar("Las variables de clima son numéricas", "estructural",
             all(map_lgl(d[cols_clima], is.numeric))),
    reportar("Fechas consecutivas, sin saltos", "estructural",
             all(diff(sort(d$fecha)) == 1)),
    reportar("La limpieza no perdió filas", "contenido", nrow(d) == n_crudo),
    reportar("Menos de 5 % de días sin temperatura", "contenido",
             mean(is.na(d$temp_media)) < 0.05),
    reportar("Mínima <= media <= máxima", "contenido",
             all(d$temp_min <= d$temp_media & d$temp_media <= d$temp_max, na.rm = TRUE)),
    reportar("Temperaturas entre -10 y 45 °C", "dominio",
             all(d$temp_min >= -10 & d$temp_max <= 45, na.rm = TRUE)),
    reportar("Lluvia diaria entre 0 y 150 mm", "dominio",
             all(d$lluvia >= 0 & d$lluvia <= 150, na.rm = TRUE))
  ))
}

# ---- 3. Murciélagos ----------------------------------------------------------------------
especies_validas <- c("Tadarida brasiliensis", "Myotis chiloensis",
                      "Lasiurus varius", "Lasiurus villosissimus",
                      "Histiotus macrotus", "Chiroptera")
ambientes_validos <- c("Bosque", "Plantación de almendros", "Vegetación mixta")

validar_murcielagos_crudo <- function(d) {
  cat("\nMURCIÉLAGOS, datos crudos\n")
  especie <- str_remove(d$scientificName, " \\(.*\\)$")
  fecha_mes <- str_sub(d$eventDate, 1, 7)
  all(c(
    reportar("Están las columnas esperadas", "estructural",
             all(c("occurrenceID", "scientificName", "habitat", "eventDate",
                   "locality", "occurrenceRemarks") %in% names(d))),
    reportar("occurrenceID único", "estructural", !anyDuplicated(d$occurrenceID)),
    reportar("Sin NA en ID, especie, ambiente y fecha", "contenido",
             !anyNA(d[c("occurrenceID", "scientificName", "habitat", "eventDate")])),
    reportar("Especies dentro de la lista esperada", "dominio", all(especie %in% especies_validas)),
    reportar("Ambientes conocidos", "dominio",
             all(str_detect(d$habitat, "^(Bosque|Plantación|Vegetación mixta)"))),
    reportar("Fechas entre octubre de 2019 y octubre de 2020", "dominio",
             all(fecha_mes >= "2019-10" & fecha_mes <= "2020-10")),
    reportar("Un solo predio (Fundo El Almendral)", "dominio",
             all(d$locality == "Fundo El Almendral"))
  ))
}

validar_murcielagos <- function(d, n_crudo = nrow(d)) {
  cat("\nMURCIÉLAGOS, datos procesados\n")
  all(c(
    reportar("occurrenceID único", "estructural", !anyDuplicated(d$occurrenceID)),
    reportar("Sin NA en las columnas clave", "estructural",
             !anyNA(d[c("occurrenceID", "tipo_fase", "ambiente", "especie", "mes")])),
    reportar("tipo_fase es Línea base o Monitoreo mensual", "estructural",
             all(d$tipo_fase %in% c("Línea base", "Monitoreo mensual"))),
    reportar("La limpieza no perdió filas", "contenido", nrow(d) == n_crudo),
    reportar("alimentacion es lógica y sin NA", "contenido",
             is.logical(d$alimentacion) && !anyNA(d$alimentacion)),
    reportar("identificada coincide con especie (Chiroptera = sin especie)", "contenido",
             all(d$identificada == (d$especie != "Chiroptera"))),
    reportar("Especies dentro de la lista esperada", "dominio", all(d$especie %in% especies_validas)),
    reportar("Ambientes dentro de los 3 conocidos", "dominio", all(d$ambiente %in% ambientes_validos)),
    reportar("Fechas entre octubre de 2019 y octubre de 2020", "dominio",
             all(d$mes >= "2019-10" & d$mes <= "2020-10"))
  ))
}

# ---- 4. Dieta ------------------------------------------------------------------------------
cols_dieta_crudo <- c("Diet-Inv", "Diet-Vend", "Diet-Vect", "Diet-Vfish", "Diet-Vunk",
                      "Diet-Scav", "Diet-Fruit", "Diet-Nect", "Diet-Seed", "Diet-PlantO")
cols_dieta <- c("dieta_invertebrados", "dieta_vertebrados", "dieta_carrona",
                "dieta_frutos", "dieta_nectar", "dieta_semillas")
grupos_validos <- c("Carroñera", "Depredadora de vertebrados", "Insectívora",
                    "Granívora", "Frugívora/nectarívora", "Mixta")

validar_dieta_crudo <- function(d) {
  cat("\nDIETA (EltonTraits), datos crudos\n")
  all(c(
    reportar("Están las columnas esperadas", "estructural",
             all(c("Scientific", "English", cols_dieta_crudo, "Diet-Certainty") %in% names(d))),
    reportar("Las columnas de dieta son numéricas", "estructural",
             all(map_lgl(d[cols_dieta_crudo], is.numeric))),
    reportar("Más de 99 % de las especies suman 100 % de dieta", "contenido",
             mean(round(rowSums(d[cols_dieta_crudo])) == 100, na.rm = TRUE) > 0.99),
    reportar("Porcentajes de dieta entre 0 y 100", "dominio",
             all(d[cols_dieta_crudo] >= 0 & d[cols_dieta_crudo] <= 100, na.rm = TRUE))
  ))
}

validar_dieta <- function(d, n_crudo = nrow(d)) {
  cat("\nDIETA, datos procesados (aves con dieta)\n")
  all(c(
    reportar("Las 6 columnas de dieta son numéricas", "estructural",
             all(map_lgl(d[cols_dieta], is.numeric))),
    reportar("Ninguna ave quedó sin rasgos de dieta", "contenido", !anyNA(d[cols_dieta])),
    reportar("La unión no cambió el número de filas", "contenido", nrow(d) == n_crudo),
    reportar("Todas las aves tienen un grupo de dieta válido", "contenido",
             all(d$grupo %in% grupos_validos)),
    reportar("Porcentajes de dieta entre 0 y 100", "dominio",
             all(d[cols_dieta] >= 0 & d[cols_dieta] <= 100)),
    reportar("Las 6 columnas suman 100 % o menos", "dominio",
             all(rowSums(d[cols_dieta]) <= 100.5))
  ))
}

# ---- 5. Lectura y validación de los datos reales ----------------------------------------------
aves_crudo        <- read_tsv(here("datos", "crudo", "aves_paine_ocurrencias_raw.tsv"),
                              show_col_types = FALSE)
aves              <- read_csv(here("datos", "procesado", "aves_paine_ocurrencias_limpio.csv"),
                              show_col_types = FALSE)
clima_crudo       <- leer_clima_crudo()
clima             <- read_csv(here("datos", "procesado", "clima_el_milagro_diario.csv"),
                              show_col_types = FALSE)
murcielagos_crudo <- read_tsv(here("datos", "crudo", "occurrence_murcielagos.txt"),
                              col_types = cols(.default = col_character()))
murcielagos       <- read_csv(here("datos", "procesado", "murcielagos_limpio.csv"),
                              show_col_types = FALSE)
dieta_crudo       <- read_tsv(here("datos", "crudo", "BirdFuncDat.txt"),
                              guess_max = 10000, show_col_types = FALSE)
aves_con_dieta    <- read_csv(here("datos", "procesado", "aves_con_dieta.csv"),
                              show_col_types = FALSE)

resultados <- c(
  aves_crudo   = validar_aves_crudo(aves_crudo),
  aves         = validar_aves(aves, n_crudo = nrow(aves_crudo)),
  clima_crudo  = validar_clima_crudo(clima_crudo),
  clima        = validar_clima(clima, n_crudo = nrow(clima_crudo)),
  mur_crudo    = validar_murcielagos_crudo(murcielagos_crudo),
  murcielagos  = validar_murcielagos(murcielagos, n_crudo = nrow(murcielagos_crudo)),
  dieta_crudo  = validar_dieta_crudo(dieta_crudo),
  dieta        = validar_dieta(aves_con_dieta, n_crudo = nrow(aves))
)

# ---- 6. Prueba de la función con errores puestos a propósito (en una copia) ----------------------
cat("\nPRUEBA: aves con errores puestos a propósito (deben aparecer FALLA)\n")
aves_con_errores <- aves
aves_con_errores$metodo[1] <- "X"             # método que no existe
aves_con_errores$individualCount[2] <- 0      # conteo fuera de rango
fila_n <- which(aves_con_errores$metodo == "N")[1]
aves_con_errores$monitoreo[fila_n] <- "M1"    # nocturna en un monitoreo sin muestreo N
invisible(validar_aves(aves_con_errores, n_crudo = nrow(aves_crudo)))

# ---- 7. Resultado final --------------------------------------------------------------------------
cat("\nResumen por fuente y etapa:\n")
print(resultados)
stopifnot("Algún criterio de validación falla con los datos reales" = all(resultados))
cat("Todos los criterios se cumplen.\n")
