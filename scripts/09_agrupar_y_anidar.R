# 09_group_by_nest.R
# Calcula, para cada monitoreo, la proporción de aves introducidas (método U)
# con su intervalo de confianza. Usa nest() para tener una fila por monitoreo,
# map() para aplicar prop.test() a cada una y broom::tidy() para ordenar los
# resultados.
#
# Lee:    datos/procesado/aves_paine_ocurrencias_limpio.csv  (script 01)
# Guarda: resultados/introducidas_ic_por_monitoreo.csv
#         figuras/05_introducidas_ic.png
#         figuras/06_especies_por_monitoreo.png
# Paquetes: broom, tidytext

library(tidyverse)
library(broom)
library(tidytext)
library(here)

# Paleta Okabe-Ito (apta para daltonismo)
okabe_ito <- c(naranjo = "#E69F00", celeste = "#56B4E9", verde = "#009E73",
               amarillo = "#F0E442", azul = "#0072B2", bermellon = "#D55E00",
               rosado = "#CC79A7", negro = "#000000")

aves <- read_csv(here("datos", "procesado", "aves_paine_ocurrencias_limpio.csv"),
                 show_col_types = FALSE)

# ---- 1. Una fila por monitoreo (método U) --------------------------------------------------
por_monitoreo <- aves |>
  filter(metodo == "U") |>
  nest(.by = monitoreo)

# ---- 2. prop.test a cada monitoreo -----------------------------------------------------------
por_monitoreo_prop <- por_monitoreo |>
  mutate(
    intro  = map_dbl(data, \(x) sum(x$individualCount[x$origen == "introducida"])),
    total  = map_dbl(data, \(x) sum(x$individualCount)),
    prueba = map2(intro, total, \(a, b) prop.test(a, b))
  )

# ---- 3. Resultados ordenados con tidy ----------------------------------------------------------
modelos <- por_monitoreo_prop |>
  mutate(tidy = map(prueba, tidy),
         prop = map_dbl(tidy, "estimate"))

resultados_ic <- modelos |>
  select(monitoreo, intro, total, tidy) |>
  unnest(tidy) |>
  select(monitoreo, intro, total, estimate, conf.low, conf.high)

print(resultados_ic, width = Inf)
write_csv(resultados_ic, here("resultados", "introducidas_ic_por_monitoreo.csv"))

# ---- 4. Porcentaje de introducidas con IC del 95 % ----------------------------------------------
fig_introducidas <- modelos |>
  select(monitoreo, total, tidy) |>
  unnest(tidy) |>
  mutate(etiqueta = paste0(monitoreo, "\n(n = ", total, ")")) |>
  ggplot(aes(etiqueta, 100 * estimate)) +
  geom_pointrange(aes(ymin = 100 * conf.low, ymax = 100 * conf.high),
                  color = okabe_ito[["bermellon"]]) +
  scale_y_continuous(labels = \(x) paste0(x, " %"), limits = c(0, 60)) +
  labs(title = "Aves introducidas por monitoreo, con IC del 95 %",
       x = "Monitoreo y número de individuos (n)",
       y = "Individuos introducidos\n(% del total del monitoreo)") +
  theme_classic(14)

ggsave(here("figuras", "05_introducidas_ic.png"), fig_introducidas,
       width = 8, height = 4.5, dpi = 300)

# ---- 5. Especies más abundantes de cada monitoreo --------------------------------------------------
fig_especies <- modelos |>
  ungroup() |>
  mutate(panel = paste0(monitoreo, " (", round(100 * prop), " % introd.)")) |>
  unnest(data) |>
  group_by(panel, species, origen) |>
  summarise(ind = sum(individualCount), .groups = "drop") |>
  group_by(panel) |>
  slice_max(ind, n = 5, with_ties = FALSE) |>
  ggplot(aes(ind, reorder_within(species, ind, panel), fill = origen)) +
  geom_col() +
  scale_y_reordered() +
  facet_wrap(vars(panel), scales = "free_y", ncol = 4) +
  scale_fill_manual(values = c(nativa = okabe_ito[["azul"]],
                               introducida = okabe_ito[["bermellon"]])) +
  labs(title = "Especies más abundantes por monitoreo (método U)",
       x = "Individuos registrados", y = "Especie", fill = "Origen") +
  theme_bw(12)

ggsave(here("figuras", "06_especies_por_monitoreo.png"), fig_especies,
       width = 11, height = 6, dpi = 300)