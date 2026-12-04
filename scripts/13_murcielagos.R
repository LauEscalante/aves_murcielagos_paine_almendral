# 13_murcielagos.R
# Resume los registros de murciélagos de El Almendral (Myotis Chile / Proyecto
# GEF Montaña): qué especies aparecen en cada ambiente, dónde se registra
# alimentación y cómo se relacionan las fechas con los monitoreos de aves.
#
# Lee:    datos/procesado/murcielagos_limpio.csv  (script 03)
#         datos/procesado/aves_paine_ocurrencias_limpio.csv  (script 01)
# Guarda: resultados/murcielagos_presencia_por_ambiente.csv
#         resultados/murcielagos_alimentacion_por_ambiente.csv
#         resultados/union_aves_murcielagos_por_fecha.csv
#         figuras/12_murcielagos_por_ambiente.png
#
# Fuente: Fernández Latapiat I, Flores Meza S (2021). Registros de murciélagos
# nativos en una plantación de paltos y almendros, comuna de Paine. Versión 1.3.
# Ministerio del Medio Ambiente de Chile. https://doi.org/10.15468/fammcc
# (CC BY 4.0).
#
# Lo que NO dice: cada registro es una especie detectada por sonido en una
# noche y un ambiente (presencia, no abundancia). Que haya alimentación en la
# plantación indica uso del cultivo, no que controlen plagas.

library(tidyverse)
library(here)

murcielagos <- read_csv(here("datos", "procesado", "murcielagos_limpio.csv"),
                        show_col_types = FALSE)
aves <- read_csv(here("datos", "procesado", "aves_paine_ocurrencias_limpio.csv"),
                 show_col_types = FALSE)

# ---- 1. ¿Qué especies hay en cada ambiente? (línea base, 3 ambientes) --------------
presencia <- murcielagos |>
  filter(tipo_fase == "Línea base", identificada) |>
  distinct(ambiente, especie) |>
  mutate(presente = 1) |>
  pivot_wider(names_from = ambiente, values_from = presente, values_fill = 0)

print(presencia, width = Inf)
write_csv(presencia, here("resultados", "murcielagos_presencia_por_ambiente.csv"))

# ---- 2. ¿Dónde se registra alimentación? --------------------------------------------
alimentacion <- murcielagos |>
  filter(alimentacion) |>
  count(tipo_fase, ambiente, name = "registros_alimentacion")

print(alimentacion)
write_csv(alimentacion, here("resultados", "murcielagos_alimentacion_por_ambiente.csv"))

# Cuántos registros llegan a especie y cuántos solo a "Chiroptera" (limita lo
# que se puede comparar entre meses)
print(count(murcielagos, tipo_fase, identificada))

# ---- 3. Unión con las aves ------------------------------------------------------------
# Los códigos NO coinciden: las aves usan puntos U/E/N y monitoreos M1-M8; los
# murciélagos usan sitios BOS/MIX/PLA/TBO/TVA y monitoreos MM1-MM7. Se
# comprueba con anti_join() y se une por fecha (misma salida de terreno, con
# una tolerancia de 7 días).

# Sitios de murciélagos sin punto de aves equivalente
sin_pareja <- anti_join(distinct(murcielagos, punto), distinct(aves, punto), by = "punto")
print(tibble(sitios_sin_pareja = nrow(sin_pareja),
             sitios_total      = n_distinct(murcielagos$punto)))

# Unión por fecha
fechas_aves <- aves |>
  distinct(monitoreo, eventDate) |>
  mutate(fecha_ave = as.Date(eventDate)) |>
  select(monitoreo, fecha_ave)

mensuales <- murcielagos |>
  filter(tipo_fase == "Monitoreo mensual") |>
  mutate(fecha_mur = as.Date(eventDate))

fechas_mur <- mensuales |>
  distinct(monitoreo_mur = fase, fecha_mur)

pares <- cross_join(fechas_aves, fechas_mur) |>
  mutate(dias_de_diferencia = as.numeric(fecha_mur - fecha_ave)) |>
  filter(abs(dias_de_diferencia) <= 7)

# Cada monitoreo de aves se une como máximo con uno de murciélagos y viceversa
stopifnot(!anyDuplicated(pares$monitoreo), !anyDuplicated(pares$monitoreo_mur))

actividad_mur <- mensuales |>
  group_by(monitoreo_mur = fase) |>
  summarise(registros = n(),
            con_alimentacion = sum(alimentacion), .groups = "drop")

union_aves_mur <- fechas_aves |>
  left_join(select(pares, monitoreo, monitoreo_mur, dias_de_diferencia), by = "monitoreo") |>
  left_join(actividad_mur, by = "monitoreo_mur")   # NA = no hubo monitoreo de murciélagos

print(union_aves_mur)
write_csv(union_aves_mur, here("resultados", "union_aves_murcielagos_por_fecha.csv"))

# ---- 4. Figura (paleta Okabe-Ito) ---------------------------------------------------------
fig_murcielagos <- murcielagos |>
  filter(tipo_fase == "Línea base", identificada) |>
  distinct(ambiente, especie, alimentacion) |>
  group_by(ambiente, especie) |>
  summarise(se_alimenta = any(alimentacion), .groups = "drop") |>
  mutate(estado = if_else(se_alimenta, "Presente y alimentándose", "Presente")) |>
  complete(ambiente, especie, fill = list(estado = "No detectada")) |>
  ggplot(aes(ambiente, reorder(especie, desc(especie)), fill = estado)) +
  geom_tile(colour = "white", linewidth = 1) +
  scale_fill_manual(values = c("Presente y alimentándose" = "#009E73",
                               "Presente" = "#56B4E9",
                               "No detectada" = "grey90"),
                    name = "Estado") +
  labs(title = "Murciélagos por ambiente en El Almendral",
       x = "Ambiente", y = NULL,
       caption = "Línea base, octubre y noviembre de 2019. Presencia por ecolocación, no abundancia.\nFuente: Fernández Latapiat y Flores Meza (2021).") +
  theme_minimal(base_size = 13) +
  theme(axis.text.y = element_text(face = "italic"),
        panel.grid = element_blank())

ggsave(here("figuras", "12_murcielagos_por_ambiente.png"), plot = fig_murcielagos,
       width = 9, height = 5, dpi = 300)
