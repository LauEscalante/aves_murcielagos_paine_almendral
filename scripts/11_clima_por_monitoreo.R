# 11_clima_por_monitoreo.R
# Resume el clima de los 30 días previos a cada monitoreo y grafica la
# temperatura y la lluvia diaria con la fecha de cada monitoreo marcada.
#
# Lee:    datos/procesado/clima_el_milagro_diario.csv  (script 02)
#         datos/procesado/aves_paine_ocurrencias_limpio.csv  (script 01)
# Guarda: resultados/clima_30_dias_previos_por_monitoreo.csv
#         figuras/08_clima_monitoreos.png
#
# Fuente del clima: INIA, www.agrometeorologia.cl (estación El Milagro, Buin).
# Los datos son una colaboración entre INIA y las instituciones con convenio
# con INIA, y hay que citarlo en el informe.
#
# Limitaciones: la estación está en Buin, cerca pero no dentro del predio, y
# son solo 8 monitoreos. Es un análisis exploratorio; no sirve para afirmar
# causas.

library(tidyverse)
library(here)

clima_diario <- read_csv(here("datos", "procesado", "clima_el_milagro_diario.csv"),
                         show_col_types = FALSE)
aves <- read_csv(here("datos", "procesado", "aves_paine_ocurrencias_limpio.csv"),
                 show_col_types = FALSE)

# ---- 1. Resumen de los 30 días previos a cada monitoreo ---------------------------
fechas <- aves |>
  distinct(monitoreo, eventDate) |>
  mutate(fecha_mon = as.Date(eventDate)) |>
  arrange(fecha_mon)

clima_mon <- fechas |>
  mutate(clima = map(fecha_mon, \(f) {
    clima_diario |>
      filter(fecha > f - 30, fecha <= f) |>
      summarise(dias_con_dato        = sum(!is.na(temp_media)),
                dias_con_dato_lluvia = sum(!is.na(lluvia)),
                temp_media           = mean(temp_media, na.rm = TRUE),
                lluvia_total         = sum(lluvia, na.rm = TRUE))
  })) |>
  unnest(clima)

print(clima_mon, width = Inf)
write_csv(clima_mon, here("resultados", "clima_30_dias_previos_por_monitoreo.csv"))

# ---- 2. Figura: temperatura y lluvia diaria con los monitoreos marcados --------------
# Un panel por variable, cada uno con su propia unidad (formato largo + facet_wrap)
clima_largo <- clima_diario |>
  select(fecha, temp_media, lluvia) |>
  pivot_longer(c(temp_media, lluvia), names_to = "variable", values_to = "valor") |>
  mutate(variable = if_else(variable == "temp_media",
                            "Temperatura media (°C)", "Lluvia diaria (mm)"))

fig_clima <- ggplot(clima_largo, aes(fecha, valor)) +
  geom_line(colour = "#0072B2", linewidth = 0.4) +
  geom_vline(data = fechas, aes(xintercept = fecha_mon),
             linetype = "dashed", colour = "grey40") +
  facet_wrap(~ variable, ncol = 1, scales = "free_y") +
  coord_cartesian(xlim = as.Date(c("2019-11-01", "2020-10-31"))) +
  labs(x = NULL, y = NULL,
       title = "Clima de la zona y fecha de cada monitoreo (líneas punteadas)",
       caption = "Fuente: Red Agrometeorológica de INIA, estación El Milagro (Buin).") +
  theme_minimal()

ggsave(here("figuras", "08_clima_monitoreos.png"), fig_clima,
       width = 8, height = 4.5, dpi = 300)