# 06_datos_ausentes.R
# Cuenta los datos ausentes (NA) de cada fuente y los resume en una sola tabla.
# Un NA en occurrenceRemarks es normal (registro sin observaciones). En el clima,
# los NA son días en que la estación no midió.
#
# Lee:    datos/crudo/ y datos/procesado/ (scripts 01 a 04)
# Guarda: resultados/datos_ausentes_resumen.csv
#         figuras/datos_ausentes_*.png (mapa de faltantes de cada fuente)
# Requiere: haber corrido 05_validacion.R

library(tidyverse)
library(here)
library(naniar)

# Cuenta los NA de cada columna y los deja en una tabla con la fuente
contar_na <- function(datos, fuente, etapa) {
  tibble(fuente = fuente,
         etapa = etapa,
         columna = names(datos),
         n_na = map_dbl(datos, \(x) sum(is.na(x))),
         filas = nrow(datos),
         pct_na = round(100 * n_na / filas, 1))
}

aves_crudo        <- read_tsv(here("datos", "crudo", "aves_paine_ocurrencias_raw.tsv"),
                              show_col_types = FALSE)
murcielagos_crudo <- read_tsv(here("datos", "crudo", "occurrence_murcielagos.txt"),
                              col_types = cols(.default = col_character()))
clima             <- read_csv(here("datos", "procesado", "clima_el_milagro_diario.csv"),
                              show_col_types = FALSE)
aves_con_dieta    <- read_csv(here("datos", "procesado", "aves_con_dieta.csv"),
                              show_col_types = FALSE)

resumen <- bind_rows(
  contar_na(aves_crudo, "aves", "crudo"),
  contar_na(murcielagos_crudo, "murcielagos", "crudo"),
  contar_na(clima, "clima", "procesado"),
  contar_na(aves_con_dieta, "aves con dieta", "procesado")
)

# Las columnas 100 % vacías son campos del estándar Darwin Core que la fuente no
# llena: se cuentan aparte. Lo que importa son los NA parciales.
vacias <- resumen |>
  filter(pct_na == 100) |>
  count(fuente, etapa, name = "columnas_vacias")
print(vacias)

parciales <- filter(resumen, n_na > 0, pct_na < 100)
print(parciales, n = Inf, width = Inf)

write_csv(resumen, here("resultados", "datos_ausentes_resumen.csv"))

# Mapa de faltantes: una figura por fuente, solo con las columnas con NA parcial
guardar_mapa <- function(datos, nombre) {
  columnas <- parciales |>
    filter(fuente == nombre) |>
    pull(columna)
  if (length(columnas) == 0) return(invisible(NULL))
  fig <- vis_miss(select(datos, all_of(columnas))) +
    labs(title = paste("Datos ausentes:", nombre))
  ggsave(here("figuras", paste0("datos_ausentes_", str_replace_all(nombre, " ", "_"), ".png")),
         fig, width = 8, height = 5, dpi = 300)
}

guardar_mapa(murcielagos_crudo, "murcielagos")
guardar_mapa(clima, "clima")
