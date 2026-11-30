# ==============================================================================
# Script: 04_eventos.R
# Objetivo: incorporar la tabla de eventos (122 monitoreos realizados) y unirla
#           con las observaciones para distinguir un cero real de un evento sin
#           registros, y para describir el esfuerzo de muestreo
# Fuente: Alvarado et al. (2021), archivo fuente (source archive) del IPT
# ==============================================================================

paquetes <- c("tidyverse", "here")
faltan <- paquetes[!vapply(paquetes, requireNamespace, logical(1), quietly = TRUE)]
if (length(faltan) > 0) stop("Faltan paquetes: ", paste(faltan, collapse = ", "),
                             ". Instalalos con install.packages().")

library(tidyverse)
library(here)

dir.create(here("figuras"), showWarnings = FALSE)
dir.create(here("resultados"), showWarnings = FALSE)

# Paleta Okabe-Ito -------------------------------------------------------------
azul <- "#0072B2"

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

# 1. Importar la tabla de eventos y las observaciones limpias ------------------
eventos_crudo <- read_tsv(here("datos", "raw", "aves_paine_eventos_raw.tsv"),
                          col_types = cols(.default = col_character()))
aves <- read_csv(here("datos", "processed", "aves_paine_ocurrencias_limpio.csv"),
                 show_col_types = FALSE)

stopifnot(
  nrow(eventos_crudo) == 122,
  n_distinct(eventos_crudo$eventID) == 122
)

# 2. Separar el eventID: MMA:GEFMONT:ALM:E1:M2 -> punto = E1, monitoreo = M2 ----
eventos <- eventos_crudo |>
  select(eventID, samplingProtocol, sampleSizeValue, sampleSizeUnit,
         samplingEffort, eventDate, eventRemarks) |>
  separate(eventID,
           into = c("org", "proyecto", "predio", "punto", "monitoreo"),
           sep = ":", remove = FALSE) |>
  select(-org, -proyecto, -predio) |>
  mutate(
    metodo = str_sub(punto, 1, 1),
    fecha = as.Date(eventDate, format = "%Y/%m/%d")
  )

stopifnot(all(eventos$metodo %in% c("U", "E", "N")), !anyNA(eventos$fecha))

# 3. Unir con las observaciones por punto y monitoreo --------------------------
registros_por_evento <- aves |>
  group_by(punto, monitoreo) |>
  summarise(registros = n(), individuos = sum(individualCount), .groups = "drop")

# Toda observacion debe pertenecer a un evento de la tabla
stopifnot(nrow(anti_join(registros_por_evento, eventos,
                         by = c("punto", "monitoreo"))) == 0)

eventos_aves <- eventos |>
  left_join(registros_por_evento, by = c("punto", "monitoreo")) |>
  mutate(con_aves = !is.na(registros))

# Los registros de todos los eventos deben sumar las 407 observaciones
stopifnot(sum(eventos_aves$registros, na.rm = TRUE) == nrow(aves))

# 4. Eventos sin ninguna observacion (anti_join) -------------------------------
eventos_sin_aves <- eventos |>
  anti_join(registros_por_evento, by = c("punto", "monitoreo")) |>
  select(eventID, punto, monitoreo, metodo, fecha, eventRemarks)

print(eventos_sin_aves)
write_csv(eventos_sin_aves, here("resultados", "eventos_sin_aves.csv"))

# 5. Esfuerzo de muestreo por metodo y monitoreo -------------------------------
esfuerzo <- eventos_aves |>
  group_by(metodo, monitoreo) |>
  summarise(
    eventos = n(),
    eventos_con_aves = sum(con_aves),
    tamano_muestra = paste(unique(paste(sampleSizeValue, sampleSizeUnit)), collapse = " / "),
    tiempo = paste(unique(samplingEffort), collapse = " / "),
    .groups = "drop"
  )

print(esfuerzo, n = Inf)
write_csv(esfuerzo, here("resultados", "esfuerzo_por_metodo_monitoreo.csv"))

# 6. Figura: eventos de muestreo por metodo y monitoreo -------------------------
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
  scale_fill_gradient(low = "white", high = azul, na.value = "grey90",
                      name = "Eventos") +
  labs(
    title = "Eventos de muestreo por método y monitoreo",
    x = "Monitoreo", y = "Método"
  ) +
  tema_proyecto() +
  theme(panel.grid = element_blank())

print(fig_esfuerzo)
ggsave(here("figuras", "04_esfuerzo_muestreo.png"),
       fig_esfuerzo, width = 9, height = 4.5, dpi = 300)
eventos |> select(eventID, punto, monitoreo, metodo) |> head(10)