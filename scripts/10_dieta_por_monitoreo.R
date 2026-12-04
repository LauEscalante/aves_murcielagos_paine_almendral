# 10_dieta_por_monitoreo.R
# Calcula, por monitoreo, el porcentaje de individuos granívoros e insectívoros
# (método U, dentro de la plantación) con su intervalo de confianza del 95 %.
#
# Lee:    datos/procesado/aves_con_dieta.csv  (script 04)
# Guarda: resultados/grupos_dieta_ic_por_monitoreo.csv
#         figuras/07_grupos_dieta_ic.png
# Paquetes: broom
#
# Lo que NO dice: la dieta es la de la especie en general (según EltonTraits),
# no la que se observó en el huerto. Indica potencial de aportar al control de
# plagas, no que lo hagan.

library(tidyverse)
library(here)
library(broom)

# Paleta Okabe-Ito (apta para daltonismo)
okabe_ito <- c(naranjo = "#E69F00", celeste = "#56B4E9", verde = "#009E73",
               amarillo = "#F0E442", azul = "#0072B2", bermellon = "#D55E00",
               rosado = "#CC79A7", negro = "#000000")

aves_dieta <- read_csv(here("datos", "procesado", "aves_con_dieta.csv"),
                       show_col_types = FALSE)

# ---- 1. Proporción por monitoreo (método U) con intervalo de confianza -------------
u <- filter(aves_dieta, metodo == "U")

totales <- u |>
  group_by(monitoreo) |>
  summarise(total = sum(individualCount), .groups = "drop")

conteos <- u |>
  filter(grupo %in% c("Granívora", "Insectívora")) |>
  group_by(monitoreo, grupo) |>
  summarise(n = sum(individualCount), .groups = "drop") |>
  complete(monitoreo, grupo, fill = list(n = 0))

resultados <- conteos |>
  left_join(totales, by = "monitoreo") |>
  mutate(prueba = map2(n, total, \(x, y) prop.test(x, y)),
         tidy   = map(prueba, tidy)) |>
  unnest(tidy) |>
  select(monitoreo, grupo, n, total,
         prop = estimate, ic_inf = conf.low, ic_sup = conf.high)

print(resultados, n = Inf, width = Inf)
write_csv(resultados, here("resultados", "grupos_dieta_ic_por_monitoreo.csv"))

# ---- 2. Figura -------------------------------------------------------------------------
fig_dieta <- resultados |>
  mutate(etiqueta = paste0(monitoreo, "\n(n = ", total, ")")) |>
  ggplot(aes(etiqueta, prop, colour = grupo)) +
  geom_pointrange(aes(ymin = ic_inf, ymax = ic_sup),
                  position = position_dodge(width = 0.5)) +
  scale_colour_manual(values = c("Granívora"   = okabe_ito[["naranjo"]],
                                 "Insectívora" = okabe_ito[["verde"]]),
                      name = "Grupo de dieta") +
  scale_y_continuous(labels = scales::percent, limits = c(0, 1)) +
  labs(title = "Aves granívoras e insectívoras en cada monitoreo",
       x = "Monitoreo (M1 = dic. 2019, M8 = oct. 2020) y número de individuos contados (n)",
       y = "Porcentaje de los individuos del monitoreo",
       caption = "Método U. Barras: intervalo de confianza del 95 % (prop.test). Dieta según EltonTraits (Wilman et al. 2014).") +
  theme_minimal(base_size = 13)

ggsave(here("figuras", "07_grupos_dieta_ic.png"), plot = fig_dieta,
       width = 9, height = 5.5, dpi = 300)
