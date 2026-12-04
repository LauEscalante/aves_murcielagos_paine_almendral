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

# ---- 3. Figura: especies e individuos por grupo de dieta y origen (todos los métodos) --
funciones <- aves_dieta |>
  group_by(grupo, origen) |>
  summarise(especies = n_distinct(species),
            individuos = sum(individualCount),
            .groups = "drop") |>
  pivot_longer(c(especies, individuos), names_to = "medida", values_to = "valor") |>
  mutate(medida = factor(medida,
                         levels = c("especies", "individuos"),
                         labels = c("Número de especies", "Número de individuos")))

orden_grupos <- funciones |>
  filter(medida == "Número de individuos") |>
  group_by(grupo) |>
  summarise(total = sum(valor), .groups = "drop") |>
  arrange(total) |>
  pull(grupo)

funciones <- mutate(funciones, grupo = factor(grupo, levels = orden_grupos))

totales_grupo <- funciones |>
  group_by(grupo, medida) |>
  summarise(valor = sum(valor), .groups = "drop")

fig_funciones <- ggplot(funciones, aes(valor, grupo, fill = origen)) +
  geom_col() +
  geom_text(data = totales_grupo, aes(valor, grupo, label = valor),
            hjust = -0.3, size = 3.5, inherit.aes = FALSE) +
  facet_wrap(~ medida, scales = "free_x") +
  scale_x_continuous(expand = expansion(mult = c(0, 0.15))) +
  scale_fill_manual(values = c(nativa = okabe_ito[["azul"]],
                               introducida = okabe_ito[["bermellon"]]),
                    name = "Origen") +
  labs(title = "Qué come cada grupo de aves del huerto",
       x = NULL, y = "Grupo de dieta",
       caption = "Los tres métodos y los ocho monitoreos juntos. Dieta según EltonTraits (Wilman et al. 2014).\nFuente de los registros: Alvarado et al. (2021).") +
  theme_minimal(base_size = 13) +
  theme(strip.text = element_text(face = "bold", hjust = 0),
        panel.grid.major.y = element_blank(),
        legend.position = "bottom")

ggsave(here("figuras", "09_grupos_dieta_especies_individuos.png"),
       plot = fig_funciones, width = 10, height = 5, dpi = 300)
