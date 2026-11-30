# 08_clima.R
# Resume el clima de los 30 días previos a cada monitoreo con datos diarios de
# la estación El Milagro (Buin), Red Agrometeorológica de INIA.
#
# Fuente: INIA, www.agrometeorologia.cl. Los datos son una colaboración entre INIA
# y las instituciones con convenio con INIA (hay que citarlo en el informe).
# Descarga: CONSULTAR DATOS > El Milagro, Buin > Desde 2019 Hasta 2020 > frecuencia
# "Día" > Excel. Guardar el archivo como datos/crudo/clima_inia_el_milagro_diario.xlsx
#
# Limitaciones: la estación está en Buin, cerca pero no dentro del predio, y son
# solo 8 monitoreos. Es un análisis exploratorio; no sirve para afirmar causas.

library(tidyverse)
library(here)
library(readxl)

# ---- 1. Lectura y limpieza -----------------------------------------------------
# Las primeras 5 filas son encabezado del sitio y las últimas son notas de uso.
clima_diario <- read_excel(here("datos", "crudo", "clima_inia_el_milagro_diario.xlsx"),
                           skip = 5) |>
  select(fecha = 1, temp_media = 2, temp_min = 3, temp_max = 4, lluvia = 5) |>
  mutate(fecha = suppressWarnings(as.Date(fecha, format = "%d-%m-%Y"))) |>
  filter(!is.na(fecha)) |>
  mutate(across(c(temp_media, temp_min, temp_max, lluvia), as.numeric))

# Control: una fila por día, de 2019-01-01 a 2020-12-31 (731 días)
stopifnot(nrow(clima_diario) == 731, !anyDuplicated(clima_diario$fecha))
cat("Días sin dato de temperatura:", sum(is.na(clima_diario$temp_media)), "\n")

write_csv(clima_diario, here("datos", "procesado", "clima_el_milagro_diario.csv"))

# ---- 2. Resumen de los 30 días previos a cada monitoreo ------------------------
aves <- read_csv(here("datos", "procesado", "aves_paine_ocurrencias_limpio.csv"),
                 show_col_types = FALSE)

fechas <- aves |>
  distinct(monitoreo, eventDate) |>
  mutate(fecha_mon = as.Date(eventDate)) |>
  arrange(fecha_mon)

clima_mon <- fechas |>
  mutate(clima = map(fecha_mon, \(f) {
    clima_diario |>
      filter(fecha > f - 30, fecha <= f) |>
      summarise(dias_con_dato = sum(!is.na(temp_media)),
                dias_con_dato_lluvia = sum(!is.na(lluvia)),
                temp_media    = mean(temp_media, na.rm = TRUE),
                lluvia_total  = sum(lluvia, na.rm = TRUE))
  })) |>
  unnest(clima)

print(clima_mon, width = Inf)
write_csv(clima_mon, here("resultados", "clima_30_dias_previos_por_monitoreo.csv"))

# ---- 3. Figura: temperatura y lluvia diaria con los monitoreos marcados --------
# Un panel por variable, cada uno con su propia unidad (formato largo + facet_wrap)
clima_largo <- clima_diario |>
  select(fecha, temp_media, lluvia) |>
  pivot_longer(c(temp_media, lluvia), names_to = "variable", values_to = "valor") |>
  mutate(variable = recode(variable,
                           temp_media = "Temperatura media (°C)",
                           lluvia     = "Lluvia diaria (mm)"))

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