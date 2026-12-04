# 07_eventos.R
# Incorpora la tabla de eventos (122 monitoreos realizados) y la une con las
# observaciones, para distinguir un cero real de un evento sin registros y
# describir el esfuerzo de muestreo por método y monitoreo.
#
# Lee:    datos/crudo/aves_paine_eventos_raw.tsv
#         datos/procesado/aves_paine_ocurrencias_limpio.csv  (script 01)
# Guarda: resultados/eventos_sin_aves.csv
#         resultados/esfuerzo_por_metodo_monitoreo.csv
#         figuras/04_esfuerzo_muestreo.png
#
# Fuente: Alvarado et al. (2021), archivo fuente (source archive) del IPT.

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

# ---- 1. Lectura ------------------------------------------------------------------
eventos_crudo <- read_tsv(here("datos", "crudo", "aves_paine_eventos_raw.tsv"),
                          col_types = cols(.default = col_character()))
aves <- read_csv(here("datos", "procesado", "aves_paine_ocurrencias_limpio.csv"),
                 show_col_types = FALSE)

stopifnot(nrow(eventos_crudo) == 122,
          n_distinct(eventos_crudo$eventID) == 122)

# ---- 2. Separar el eventID: MMA:GEFMONT:ALM:E1:M2 -> punto = E1, monitoreo = M2 ---
eventos <- eventos_crudo |>
  select(eventID, samplingProtocol, sampleSizeValue, sampleSizeUnit,
         samplingEffort, eventDate, eventRemarks) |>
  separate(eventID,
           into = c("org", "proyecto", "predio", "punto", "monitoreo"),
           sep = ":", remove = FALSE) |>
  select(-org, -proyecto, -predio) |>
  mutate(metodo = str_sub(punto, 1, 1),
         fecha  = as.Date(eventDate, format = "%Y/%m/%d"))

stopifnot(all(eventos$metodo %in% c("U", "E", "N")), !anyNA(eventos$fecha))

# ---- 3. Unir con las observaciones por punto y monitoreo -------------------------------
registros_por_evento <- aves |>
  group_by(punto, monitoreo) |>
  summarise(registros = n(), individuos = sum(individualCount), .groups = "drop")

# Toda observación debe pertenecer a un evento de la tabla
stopifnot(nrow(anti_join(registros_por_evento, eventos,
                         by = c("punto", "monitoreo"))) == 0)

eventos_aves <- eventos |>
  left_join(registros_por_evento, by = c("punto", "monitoreo")) |>
  mutate(con_aves = !is.na(registros))

# Los registros de todos los eventos deben sumar las 407 observaciones
stopifnot(sum(eventos_aves$registros, na.rm = TRUE) == nrow(aves))

# ---- 4. Eventos sin ninguna observación (anti_join) -------------------------------------
eventos_sin_aves <- eventos |>
  anti_join(registros_por_evento, by = c("punto", "monitoreo")) |>
  select(eventID, punto, monitoreo, metodo, fecha, eventRemarks)

print(eventos_sin_aves)
write_csv(eventos_sin_aves, here("resultados", "eventos_sin_aves.csv"))

# ---- 5. Esfuerzo de muestreo por método y monitoreo ---------------------------------------
esfuerzo <- eventos_aves |>
  group_by(metodo, monitoreo) |>
  summarise(
    eventos = n(),
    eventos_con_aves = sum(con_aves),
    tamano_muestra = paste(unique(paste(sampleSizeValue, sampleSizeUnit)), collapse = " / "),
    tiempo = paste(unique(samplingEffort), collapse = " / "),
    .groups = "drop"
  )

print(esfuerzo, n = Inf, width = Inf)
write_csv(esfuerzo, here("resultados", "esfuerzo_por_metodo_monitoreo.csv"))

# ---- 6. Figura: cuántos eventos de muestreo hubo por método y monitoreo ------------------
# Cada barra es un método; el número encima es la cantidad de eventos realizados.
esfuerzo_fig <- esfuerzo |>
  mutate(metodo_et = factor(metodo,
                            levels = c("N", "E", "U"),
                            labels = c("N: nocturno (playback)",
                                       "E: borde con el bosque",
                                       "U: dentro de la plantación")))

fig_esfuerzo <- ggplot(esfuerzo_fig, aes(x = monitoreo, y = eventos, fill = metodo_et)) +
  geom_col(position = position_dodge2(preserve = "single"), width = 0.8) +
  geom_text(aes(label = eventos),
            position = position_dodge2(width = 0.8, preserve = "single"),
            vjust = -0.4, size = 3.5) +
  scale_y_continuous(expand = expansion(mult = c(0, 0.12))) +
  scale_fill_manual(values = c("N: nocturno (playback)"        = okabe_ito[["celeste"]],
                               "E: borde con el bosque"        = okabe_ito[["naranjo"]],
                               "U: dentro de la plantación"    = okabe_ito[["verde"]]),
                    name = "Método de muestreo") +
  labs(title = "Eventos de muestreo realizados en cada monitoreo",
       x = "Monitoreo (M1 = dic. 2019, M8 = oct. 2020)",
       y = "Número de eventos de muestreo",
       caption = "Un evento es una visita a un punto con un método. Falta una barra cuando ese método no se usó en ese monitoreo.\nFuente: Alvarado et al. (2021).") +
  theme_minimal(base_size = 13) +
  theme(panel.grid.major.x = element_blank())

ggsave(here("figuras", "04_esfuerzo_muestreo.png"), plot = fig_esfuerzo,
       width = 10, height = 5, dpi = 300)
