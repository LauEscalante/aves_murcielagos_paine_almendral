# 07_rasgos_dieta.R
# Une las aves de El Almendral con sus rasgos de dieta (EltonTraits 1.0) y
# calcula, por monitoreo, la proporción de individuos de cada grupo de dieta
# (método U, dentro de la plantación) con su intervalo de confianza.
#
# Fuente de los rasgos: Wilman et al. (2014) EltonTraits 1.0, Ecology 95:2027.
# https://esapubs.org/archive/ecol/E095/178/  (archivo BirdFuncDat.txt)
# Guardar BirdFuncDat.txt en datos/crudo/ antes de correr este script.
#
# Lo que NO dice este análisis: la dieta es de la especie en general (según la
# literatura), no de lo que comen estas aves en el huerto. Indica potencial de
# aportar al control de plagas, no que lo hagan.

library(tidyverse)
library(here)
library(broom)

# ---- 1. Datos ---------------------------------------------------------------
aves <- read_csv(here("datos", "procesado", "aves_paine_ocurrencias_limpio.csv"))

elton <- read_tsv(here("datos", "crudo", "BirdFuncDat.txt"), guess_max = 10000) |>
  select(Scientific, English,
         inv = `Diet-Inv`, vend = `Diet-Vend`, scav = `Diet-Scav`,
         fruit = `Diet-Fruit`, nect = `Diet-Nect`, seed = `Diet-Seed`,
         certeza = `Diet-Certainty`)

# ---- 2. Nombres: EltonTraits usa una taxonomía más antigua -------------------
# Estas 8 especies de nuestros datos figuran con otro nombre científico.
sinonimos <- tribble(
  ~species,                 ~nombre_elton,
  "Geranoaetus polyosoma",  "Buteo polyosoma",
  "Glaucidium nana",        "Glaucidium nanum",
  "Leistes loyca",          "Sturnella loyca",
  "Pseudasthenes humicola", "Asthenes humicola",
  "Pyrope pyrope",          "Xolmis pyrope",
  "Rhopospina fruticeti",   "Phrygilus fruticeti",
  "Spinus barbatus",        "Carduelis barbata",
  "Tachycineta leucopyga",  "Tachycineta meyeni"
)

aves <- aves |>
  left_join(sinonimos, by = "species") |>
  mutate(nombre_elton = coalesce(nombre_elton, species))

# Control: ninguna especie debe quedar sin rasgos
sin_rasgos <- aves |> anti_join(elton, by = c("nombre_elton" = "Scientific"))
stopifnot(nrow(sin_rasgos) == 0)

aves_dieta <- aves |>
  left_join(elton, by = c("nombre_elton" = "Scientific"))

# ---- 3. Grupos de dieta ------------------------------------------------------
# Regla: el primer grupo cuyo porcentaje de dieta alcanza el umbral.
# El orden importa: una especie con 50 % insectos y 50 % frutos queda como
# insectívora. Por eso se muestra también la sensibilidad al umbral.
clasificar <- function(df, umbral = 50) {
  df |>
    mutate(grupo = case_when(
      scav >= umbral             ~ "Carroñera",
      vend >= umbral             ~ "Depredadora de vertebrados",
      inv  >= umbral             ~ "Insectívora",
      seed >= umbral             ~ "Granívora",
      fruit + nect >= umbral     ~ "Frugívora/nectarívora",
      TRUE                       ~ "Mixta"
    ))
}

aves_dieta <- clasificar(aves_dieta, umbral = 50)

# Sensibilidad: ¿cambia mucho el reparto si el umbral es más exigente?
sensibilidad <- map_dfr(c(50, 60, 70), \(u) {
  clasificar(aves_dieta, u) |>
    group_by(grupo) |>
    summarise(especies = n_distinct(species),
              individuos = sum(individualCount), .groups = "drop") |>
    mutate(umbral = u)
})
print(sensibilidad)

write_csv(aves_dieta, here("datos", "procesado", "aves_con_dieta.csv"))
write_csv(sensibilidad, here("resultados", "grupos_dieta_sensibilidad_umbral.csv"))

# ---- 4. Proporción por monitoreo (método U) con IC ---------------------------
u <- aves_dieta |> filter(metodo == "U")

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

print(resultados, n = Inf)
write_csv(resultados, here("resultados", "grupos_dieta_ic_por_monitoreo.csv"))

# ---- 5. Figura (paleta Okabe-Ito) ---------------------------------------------
fig <- ggplot(resultados, aes(monitoreo, prop, colour = grupo)) +
  geom_pointrange(aes(ymin = ic_inf, ymax = ic_sup),
                  position = position_dodge(width = 0.5)) +
  scale_colour_manual(values = c("Granívora" = "#E69F00",
                                 "Insectívora" = "#009E73")) +
  scale_y_continuous(labels = scales::percent, limits = c(0, 1)) +
  labs(x = "Monitoreo", y = "Porcentaje de los individuos",
       colour = "Grupo de dieta",
       title = "Aves granívoras e insectívoras por monitoreo (método U)",
       caption = "Barras: intervalo de confianza del 95 % (prop.test). Dieta según EltonTraits.") +
  theme_minimal()

ggsave(here("figuras", "07_grupos_dieta_ic.png"), fig,
       width = 8, height = 5, dpi = 300)