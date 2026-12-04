#08_hallazgos_exploratorios.R
# Primera exploración de las aves: quién domina la plantación, qué porcentaje
# de los individuos es introducido en cada monitoreo (método U) y cuándo
# aparecen las rapaces.
#
# Lee:    datos/procesado/aves_paine_ocurrencias_limpio.csv  (script 01)
# Guarda: figuras/01_dominancia.png
#         figuras/02_introducidas_por_monitoreo.png
#         figuras/03_rapaces_por_monitoreo.png
#         resultados/introducidas_por_monitoreo_metodo_u.csv
#         resultados/rapaces_por_monitoreo.csv

library(tidyverse)
library(here)

# Paleta Okabe-Ito (apta para daltonismo)
okabe_ito <- c(naranjo = "#E69F00", celeste = "#56B4E9", verde = "#009E73",
               amarillo = "#F0E442", azul = "#0072B2", bermellon = "#D55E00",
               rosado = "#CC79A7", negro = "#000000")

# Tema común para las figuras
tema_proyecto <- function(base_size = 14) {
  theme_bw(base_size = base_size) +
    theme(
      plot.title = element_text(face = "bold", size = base_size + 3, hjust = 0.5),
      axis.title = element_text(face = "bold"),
      axis.text = element_text(color = "black"),
      legend.title = element_text(face = "bold"),
      panel.grid.minor = element_blank()
    )
}
dir.create(here("figuras"), showWarnings = FALSE)
dir.create(here("resultados"), showWarnings = FALSE)

aves <- read_csv(here("datos", "procesado", "aves_paine_ocurrencias_limpio.csv"),
                 show_col_types = FALSE)

# Fecha de cada monitoreo (según eventDate)
meses <- c("ene", "feb", "mar", "abr", "may", "jun",
           "jul", "ago", "sep", "oct", "nov", "dic")

fechas <- aves |>
  mutate(fecha = as.Date(eventDate)) |>
  group_by(monitoreo) |>
  summarise(fecha = min(fecha), .groups = "drop") |>
  mutate(mes_anio = paste(meses[month(fecha)], year(fecha)))

stopifnot(nrow(fechas) == 8)

ordenes_rapaces <- c("Accipitriformes", "Falconiformes", "Strigiformes")

# ---- 1. Quién domina la plantación ------------------------------------------------------
top_especies <- aves |>
  group_by(species, origen) |>
  summarise(individuos = sum(individualCount), .groups = "drop") |>
  slice_max(individuos, n = 10)

fig_dominancia <- ggplot(top_especies,
                         aes(x = individuos,
                             y = fct_reorder(species, individuos),
                             fill = origen)) +
  geom_col() +
  geom_text(aes(label = individuos), hjust = -0.2, size = 3.5) +
  scale_x_continuous(expand = expansion(mult = c(0, 0.1))) +
  scale_fill_manual(values = c(nativa = okabe_ito[["azul"]],
                               introducida = okabe_ito[["bermellon"]]),
                    name = "Origen") +
  labs(title = "Las diez especies de aves más abundantes",
       x = "Individuos registrados (suma de los ocho monitoreos)", y = NULL,
       caption = "Los tres métodos de muestreo juntos. Fuente: Alvarado et al. (2021).") +
  theme_minimal(base_size = 13) +
  theme(axis.text.y = element_text(face = "italic"),
        panel.grid.major.y = element_blank())

ggsave(here("figuras", "01_dominancia.png"), plot = fig_dominancia,
       width = 9, height = 5, dpi = 300)

# ---- 2. Porcentaje de individuos introducidos por monitoreo (método U) --------------------
intro_u <- aves |>
  filter(metodo == "U") |>
  group_by(monitoreo) |>
  summarise(
    individuos = sum(individualCount),
    pct_introducidas = 100 * sum(individualCount[origen == "introducida"]) /
      sum(individualCount),
    .groups = "drop"
  ) |>
  left_join(fechas, by = "monitoreo") |>
  arrange(fecha) |>
  mutate(etiqueta = fct_inorder(
    paste0(monitoreo, "\n", mes_anio, "\n(n = ", individuos, ")")
  ))

fig_introducidas <- ggplot(intro_u, aes(x = etiqueta, y = pct_introducidas, group = 1)) +
  geom_line(colour = okabe_ito[["bermellon"]]) +
  geom_point(colour = okabe_ito[["bermellon"]], size = 3) +
  geom_text(aes(label = paste0(round(pct_introducidas, 0), " %")),
            vjust = -1, size = 3.5) +
  scale_y_continuous(labels = \(x) paste0(x, " %"), limits = c(0, 55)) +
  labs(title = "Aves introducidas en cada monitoreo",
       x = "Monitoreo, fecha y número de individuos contados (n)",
       y = "Individuos introducidos (% del total)",
       caption = "Método U (dentro de la plantación). Fuente: Alvarado et al. (2021).") +
  theme_minimal(base_size = 13)

ggsave(here("figuras", "02_introducidas_por_monitoreo.png"), plot = fig_introducidas,
       width = 10, height = 5, dpi = 300)
write_csv(intro_u, here("resultados", "introducidas_por_monitoreo_metodo_u.csv"))

# ---- 3. Qué rapaces aparecen y cuándo ---------------------------------------------------------
rapaces <- aves |>
  filter(order %in% ordenes_rapaces) |>
  group_by(species, monitoreo) |>
  summarise(individuos = sum(individualCount), .groups = "drop") |>
  complete(species, monitoreo = fechas$monitoreo, fill = list(individuos = 0)) |>
  left_join(fechas, by = "monitoreo") |>
  mutate(species  = fct_reorder(species, individuos, .fun = sum),
         etiqueta = fct_reorder(paste0(monitoreo, "\n", mes_anio), fecha))

fig_rapaces <- ggplot(rapaces, aes(x = etiqueta, y = species, fill = individuos)) +
  geom_tile(colour = "white", linewidth = 1) +
  geom_text(aes(label = if_else(individuos > 0, as.character(individuos), ""),
                colour = individuos >= 5),
            size = 3.5) +
  scale_colour_manual(values = c("FALSE" = "black", "TRUE" = "white"), guide = "none") +
  scale_fill_gradient(low = "#EAF1F8", high = okabe_ito[["azul"]], name = "Individuos") +
  labs(title = "Rapaces registradas en cada monitoreo",
       x = "Monitoreo y fecha", y = NULL,
       caption = "Los tres métodos de muestreo juntos. Casillas vacías: no se registró la especie. Fuente: Alvarado et al. (2021).") +
  theme_minimal(base_size = 13) +
  theme(axis.text.y = element_text(face = "italic"),
        axis.text.x = element_text(size = 10),
        panel.grid = element_blank())

ggsave(here("figuras", "03_rapaces_por_monitoreo.png"), plot = fig_rapaces,
       width = 11, height = 5, dpi = 300)
write_csv(rapaces, here("resultados", "rapaces_por_monitoreo.csv"))
