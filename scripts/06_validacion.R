# Mini diccionario y validación de datos (Actividad 10) ----------------------
# Datos: ocurrencias de aves de El Almendral (Paine), ya limpias.

# Cargar librerías -----------------------------------------------------------
paquetes <- c("tidyverse", "here")
faltan <- paquetes[!vapply(paquetes, requireNamespace, logical(1), quietly = TRUE)]
if (length(faltan) > 0) stop("Faltan paquetes: ", paste(faltan, collapse = ", "),
                             ". Instálalos con install.packages().")

library(tidyverse)
library(here)

# Cargar datos ---------------------------------------------------------------
aves <- read.csv(here("datos", "processed", "aves_paine_ocurrencias_limpio.csv"),
                 stringsAsFactors = FALSE)

# 1. Mini diccionario (3 variables) ------------------------------------------
diccionario <- tribble(
  ~variable,         ~tipo,         ~valores_esperados,                      ~na_permitido,
  "metodo",          "categórica",  "U, E, N",                               "no",
  "monitoreo",       "categórica",  "M1 a M8 (N solo en M5, M7 y M8)",       "no",
  "individualCount", "numérica",    "enteros ≥ 1",                           "no"
)

print(diccionario)

# 2. Función de validación 
validar_aves <- function(datos) {
  # Estructural: la variable numérica debe estar guardada como número
  tipo_ok <- is.numeric(datos$individualCount)
  
  # Contenido: método de muestreo válido (los NA no se permiten)
  metodo_ok <- all(datos$metodo %in% c("U", "E", "N"))
  
  # Contenido: monitoreo entre M1 y M8 (los NA no se permiten)
  monitoreo_ok <- all(datos$monitoreo %in% paste0("M", 1:8))
  
  # Contenido: número de individuos entero, mayor o igual a 1, sin NA
  conteo_ok <- all(!is.na(datos$individualCount) &
                     datos$individualCount >= 1 &
                     datos$individualCount == round(datos$individualCount))
  # Coherencia: según la tabla de eventos, las rapaces nocturnas (N)
  # solo se muestrearon en M5, M7 y M8
  nocturnas <- datos$metodo %in% "N"
  coherencia_ok <- all(datos$monitoreo[nocturnas] %in% c("M5", "M7", "M8"))
  
  marca <- function(x) ifelse(isTRUE(x), "OK", "FALLA")
  
  cat("Tipo numérico de individualCount (estructural):", marca(tipo_ok),       "\n")
  cat("Método U, E o N, sin NA (contenido):           ", marca(metodo_ok),     "\n")
  cat("Monitoreo M1 a M8, sin NA (contenido):         ", marca(monitoreo_ok),  "\n")
  cat("individualCount entero >= 1, sin NA (contenido):", marca(conteo_ok),    "\n")
  cat("N solo en M5, M7 y M8 (coherencia):            ", marca(coherencia_ok), "\n")
}

# 3. Aplicar la función a los datos reales 
validar_aves(aves)

# 4. Probar la función con errores puestos a propósito (en una copia) 
aves_con_errores <- aves
aves_con_errores$metodo[1] <- "X"             # método que no existe
aves_con_errores$individualCount[2] <- 0      # conteo fuera de rango
fila_n <- which(aves_con_errores$metodo == "N")[1]
aves_con_errores$monitoreo[fila_n] <- "M1"    # nocturna en un monitoreo sin muestreo N

validar_aves(aves_con_errores)

