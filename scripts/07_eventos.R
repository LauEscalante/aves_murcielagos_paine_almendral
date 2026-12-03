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
  theme_bw(base_size = base_size, base_family = "serif") +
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

# ---- 6. Figura: eventos de muestreo por método y monitoreo ---------------------------------
esfuerzo_fig <- esfuerzo |>
  complete(metodo, monitoreo = paste0("M", 1:8)) |>
  mutate(
    etiqueta = if_else(is.na(eventos), "", paste0(eventos_con_aves, "/", eventos)),
    metodo_et = case_when(
      metodo == "U" ~ "U: dentro de la plantación",
      metodo == "E" ~ "E: borde con el bosque",
      metodo == "N" ~ "N: nocturno (playback)"
    )
  )

fig_esfuerzo <- ggplot(esfuerzo_fig, aes(x = monitoreo, y = metodo_et, fill = eventos)) +
  geom_tile(colour = "white", linewidth = 1) +
  geom_text(aes(label = etiqueta, colour = !is.na(eventos) & eventos >= 6),
            size = 4.5, family = "serif") +
  scale_colour_manual(values = c("FALSE" = "black", "TRUE" = "white"), guide = "none") +
  scale_fill_gradient(low = "white", high = okabe_ito[["azul"]], na.value = "grey90",
                      name = "Eventos") +
  labs(title = "Eventos de muestreo por método y monitoreo",
       x = "Monitoreo", y = "Método") +
  tema_proyecto() +
  theme(panel.grid = element_blank())

ggsave(here("figuras", "04_esfuerzo_muestreo.png"),
       fig_esfuerzo, width = 9, height = 4.5, dpi = 300)

