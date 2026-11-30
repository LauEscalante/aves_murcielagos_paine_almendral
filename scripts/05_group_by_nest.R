# 05_group_by_nest.R
install.packages("tidytext")
library(tidyverse)
library(broom)
library(tidytext)
library(here)

col_nativa      <- "#0072B2"
col_introducida <- "#D55E00"

aves <- read_csv(here("datos", "processed", "aves_paine_ocurrencias_limpio.csv"))

# Paso 1: filtro método U y anido por monitoreo (una fila por monitoreo)
by_monitoreo <- aves |>
  filter(metodo == "U") |>
  nest(.by = monitoreo)
by_monitoreo


# Paso 2: aplico prop.test a cada monitoreo
by_monitoreo_prop <- by_monitoreo |>
  mutate(
    intro  = map_dbl(data, \(x) sum(x$individualCount[x$origen == "introducida"])),
    total  = map_dbl(data, \(x) sum(x$individualCount)),
    prueba = map2(intro, total, \(a, b) prop.test(a, b))
  )
by_monitoreo_prop

# Paso 3: extraigo los resultados con tidy
models <- by_monitoreo_prop |>
  mutate(tidy = map(prueba, tidy),
         prop = map_dbl(tidy, "estimate"))

resultados_ic <- models |>
  select(monitoreo, intro, total, tidy) |>
  unnest(tidy) |>
  select(monitoreo, intro, total, estimate, conf.low, conf.high)
resultados_ic

write_csv(resultados_ic,
          here("resultados", "introducidas_ic_por_monitoreo.csv"))

# Paso 4: porcentaje de introducidas con IC del 95 %
models |>
  select(monitoreo, total, tidy) |>
  unnest(tidy) |>
  mutate(etiqueta = paste0(monitoreo, "\n(n = ", total, ")")) |>
  ggplot(aes(etiqueta, 100 * estimate)) +
  geom_pointrange(aes(ymin = 100 * conf.low, ymax = 100 * conf.high),
                  color = col_introducida) +
  scale_y_continuous(labels = \(x) paste0(x, " %"), limits = c(0, 60)) +
  labs(title = "Aves introducidas por monitoreo, con IC del 95 %",
       x = "Monitoreo y número de individuos (n)",
       y = "Individuos introducidos\n(% del total del monitoreo)") +
  theme_classic(14)

ggsave(here("figuras", "05_introducidas_ic.png"),
       width = 8, height = 4.5, dpi = 300)

# Paso 5: especies más abundantes de cada monitoreo
models |>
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
  scale_fill_manual(values = c(nativa = col_nativa, introducida = col_introducida)) +
  labs(title = "Especies más abundantes por monitoreo (método U)",
       x = "Individuos registrados",
       y = "Especie",
       fill = "Origen") +
  theme_bw(12)

ggsave(here("figuras", "06_especies_por_monitoreo.png"),
       width = 11, height = 6, dpi = 300)

