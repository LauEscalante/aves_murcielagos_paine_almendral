# 04_limpieza_dieta.R
# Une las aves de El Almendral con sus rasgos de dieta (EltonTraits 1.0) y las
# clasifica en grupos de dieta.
#
# Lee:    datos/procesado/aves_paine_ocurrencias_limpio.csv  (script 01)
#         datos/crudo/BirdFuncDat.txt
# Guarda: datos/procesado/aves_con_dieta.csv
#         resultados/grupos_dieta_sensibilidad_umbral.csv
#
# Fuente: Wilman et al. (2014) EltonTraits 1.0, Ecology 95:2027.
# https://esapubs.org/archive/ecol/E095/178/ (archivo BirdFuncDat.txt).
# El archivo no está en el repositorio: hay que descargarlo y guardarlo en
# datos/crudo/ antes de correr este script.
#
# Lo que NO dice: la dieta es la de la especie en general (según la
# literatura), no la que se observó en el huerto. Indica potencial de aportar
# al control de plagas, no que lo hagan.

library(tidyverse)
library(here)

# ---- 1. Lectura ----------------------------------------------------------------
aves <- read_csv(here("datos", "procesado", "aves_paine_ocurrencias_limpio.csv"),
                 show_col_types = FALSE)

# Los nombres de EltonTraits se pasan a español al leer la tabla
elton <- read_tsv(here("datos", "crudo", "BirdFuncDat.txt"),
                  guess_max = 10000, show_col_types = FALSE) |>
  select(nombre_elton        = Scientific,
         nombre_ingles       = English,
         dieta_invertebrados = `Diet-Inv`,
         dieta_vertebrados   = `Diet-Vend`,
         dieta_carrona       = `Diet-Scav`,
         dieta_frutos        = `Diet-Fruit`,
         dieta_nectar        = `Diet-Nect`,
         dieta_semillas      = `Diet-Seed`,
         dieta_certeza       = `Diet-Certainty`)

# ---- 2. Nombres: EltonTraits usa una taxonomía más antigua -----------------------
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

# Si alguna especie no encuentra sus rasgos, se detiene aquí
sin_rasgos <- anti_join(aves, elton, by = "nombre_elton")
stopifnot(nrow(sin_rasgos) == 0)

aves_dieta <- left_join(aves, elton, by = "nombre_elton")

# ---- 3. Grupos de dieta ------------------------------------------------------------
# Regla: el primer grupo cuyo porcentaje de dieta alcanza el umbral.
# El orden importa: una especie con 50 % de insectos y 50 % de frutos queda
# como insectívora. Por eso también se guarda la sensibilidad al umbral.
clasificar <- function(df, umbral = 50) {
  df |>
    mutate(grupo = case_when(
      dieta_carrona >= umbral                  ~ "Carroñera",
      dieta_vertebrados >= umbral              ~ "Depredadora de vertebrados",
      dieta_invertebrados >= umbral            ~ "Insectívora",
      dieta_semillas >= umbral                 ~ "Granívora",
      dieta_frutos + dieta_nectar >= umbral    ~ "Frugívora/nectarívora",
      TRUE                                     ~ "Mixta"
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

# ---- 4. Guardar ------------------------------------------------------------------------
dir.create(here("datos", "procesado"), showWarnings = FALSE)
dir.create(here("resultados"), showWarnings = FALSE)
write_csv(aves_dieta, here("datos", "procesado", "aves_con_dieta.csv"))
write_csv(sensibilidad, here("resultados", "grupos_dieta_sensibilidad_umbral.csv"))

