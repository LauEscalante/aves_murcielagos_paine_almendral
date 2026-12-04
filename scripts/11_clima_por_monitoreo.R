# 11_clima_por_monitoreo.R
# Resume el clima de los 30 días previos a cada monitoreo y lo compara, monitoreo
# por monitoreo, con el porcentaje de aves granívoras.
#
# Lee:    datos/procesado/clima_el_milagro_diario.csv  (script 02)
#         datos/procesado/aves_paine_ocurrencias_limpio.csv  (script 01)
#         resultados/grupos_dieta_ic_por_monitoreo.csv  (script 10)
# Guarda: resultados/clima_30_dias_previos_por_monitoreo.csv
#         figuras/08_granivoras_y_temperatura.png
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

# ---- 2. Figura: aves granívoras y temperatura en cada monitoreo ---------------------
# Dos paneles con el mismo eje de monitoreos, cada uno con su unidad.
meses <- c("ene", "feb", "mar", "abr", "may", "jun",
           "jul", "ago", "sep", "oct", "nov", "dic")

granivoras <- read_csv(here("resultados", "grupos_dieta_ic_por_monitoreo.csv"),
                       show_col_types = FALSE) |>
  filter(grupo == "Granívora") |>
  transmute(monitoreo,
            panel = "Aves granívoras (% de los individuos)",
            valor = 100 * prop, ic_inf = 100 * ic_inf, ic_sup = 100 * ic_sup)

temperatura <- clima_mon |>
  transmute(monitoreo,
            panel = "Temperatura media de los 30 días previos (°C)",
            valor = temp_media, ic_inf = NA_real_, ic_sup = NA_real_)

paneles <- bind_rows(granivoras, temperatura) |>
  left_join(select(fechas, monitoreo, fecha_mon), by = "monitoreo") |>
  mutate(panel = factor(panel, levels = c("Aves granívoras (% de los individuos)",
                                          "Temperatura media de los 30 días previos (°C)")),
         etiqueta = fct_reorder(paste0(monitoreo, "\n", meses[month(fecha_mon)], " ",
                                       year(fecha_mon)), fecha_mon))

fig_granivoras_temperatura <- ggplot(paneles, aes(etiqueta, valor)) +
  geom_line(aes(group = 1), colour = "grey60") +
  geom_linerange(data = filter(paneles, !is.na(ic_inf)),
                 aes(ymin = ic_inf, ymax = ic_sup), colour = "#E69F00") +
  geom_point(aes(colour = panel), size = 3) +
  scale_colour_manual(values = c("#E69F00", "#0072B2"), guide = "none") +
  facet_wrap(~ panel, ncol = 1, scales = "free_y") +
  labs(title = "Granívoras y temperatura bajan juntas hacia el invierno",
       x = "Monitoreo y fecha", y = NULL,
       caption = "Granívoras: método U, con intervalo de confianza del 95 %. Temperatura: estación El Milagro (Buin), INIA.\nQue ambas bajen juntas no prueba que una cause la otra.") +
  theme_minimal(base_size = 13) +
  theme(strip.text = element_text(face = "bold", hjust = 0))

ggsave(here("figuras", "08_granivoras_y_temperatura.png"),
       plot = fig_granivoras_temperatura, width = 9, height = 6, dpi = 300)
