# 06_datos_ausentes.R
# Cuenta los datos ausentes (NA) de cada fuente y los resume en una tabla y en un gráfico.
# Un NA en occurrenceRemarks es normal (registro sin observaciones). En el clima,
# los NA son días en que la estación no midió.
#
# Lee:    datos/crudo/ y datos/procesado/ (scripts 01 a 04)
# Guarda: resultados/datos_ausentes_resumen.csv
#         figuras/datos_ausentes.png (porcentaje de datos ausentes por columna)
# Requiere: haber corrido 05_validacion.R

library(tidyverse)
library(here)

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

# Figura: datos ausentes en el clima (días sin medición) y en el registro de los murciélagos (registros sin especie)
ausentes_fig <- bind_rows(
  parciales |>
    filter(fuente == "clima", columna == "temp_media") |>
    mutate(etiqueta = "Clima: días sin medición"),
  parciales |>
    filter(fuente == "murcielagos", columna == "species") |>
    mutate(etiqueta = "Murciélagos: registros sin especie")
) |>
  mutate(detalle = paste0(n_na, " de ", filas, " (", pct_na, " %)"))

fig_ausentes <- ggplot(ausentes_fig, aes(pct_na, fct_reorder(etiqueta, pct_na))) +
  geom_col(fill = "#0072B2", width = 0.6) +
  geom_text(aes(label = detalle), hjust = -0.1, size = 4) +
  scale_x_continuous(limits = c(0, 40), labels = \(x) paste0(x, " %")) +
  labs(title = "Datos ausentes: clima (INIA) y murciélagos (GBIF)",
       x = "Porcentaje de filas sin dato", y = NULL,
       caption = "Las demás columnas con faltantes y las columnas totalmente vacías están en resultados/datos_ausentes_resumen.csv.") +
  theme_minimal(base_size = 13) +
  theme(panel.grid.major.y = element_blank())

ggsave(here("figuras", "datos_ausentes.png"), plot = fig_ausentes,
       width = 9, height = 3.5, dpi = 300)
