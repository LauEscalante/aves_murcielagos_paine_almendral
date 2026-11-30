# 10_murcielagos.R
# Prepara y resume los registros de murciélagos de El Almendral (Myotis Chile /
# Proyecto GEF Montaña): qué especies aparecen en cada ambiente y dónde se
# registra alimentación.
#
# Fuente: Fernández Latapiat I, Flores Meza S (2021). Registros de murciélagos
# nativos en una plantación de paltos y almendros, comuna de Paine, Región
# Metropolitana de Santiago, Chile. Versión 1.3. Ministerio del Medio Ambiente
# de Chile. https://doi.org/10.15468/fammcc (CC BY 4.0).
# Guardar occurrence.txt del Darwin Core Archive como
# datos/crudo/occurrence_murcielagos.txt (el archivo crudo no se modifica).
#
# Qué NO dice este análisis: cada registro es una especie detectada por sonido
# en una noche y un ambiente (presencia, no abundancia). Que haya alimentación
# en la plantación indica uso del cultivo, no que controlen plagas.

library(tidyverse)
library(here)

# ---- 1. Lectura (los datos crudos no se tocan) ---------------------------------
crudo <- read_tsv(here("datos", "crudo", "occurrence_murcielagos.txt"),
                  col_types = cols(.default = col_character()))

# ---- 2. Validación (estructural, de contenido y de dominio) --------------------
validar_murcielagos <- function(d) {
  especies_validas <- c("Tadarida brasiliensis", "Myotis chiloensis",
                        "Lasiurus varius", "Lasiurus villosissimus",
                        "Histiotus macrotus", "Chiroptera")
  especie <- str_remove(d$scientificName, " \\(.*\\)$")
  
  estructural <- all(especie %in% especies_validas)                 # sin typos
  ambiente_ok <- all(str_detect(d$habitat, "^(Bosque|Plantación|Vegetación mixta)"))
  fecha_ok    <- all(str_sub(d$eventDate, 1, 7) >= "2019-10" &       # dominio
                       str_sub(d$eventDate, 1, 7) <= "2020-10")
  lugar_ok    <- all(d$locality == "Fundo El Almendral")
  unico_ok    <- !anyDuplicated(d$occurrenceID)
  
  cat("Especies válidas (estructural):     ", ifelse(estructural, "OK", "FALLA"), "\n")
  cat("Ambientes conocidos (estructural):  ", ifelse(ambiente_ok, "OK", "FALLA"), "\n")
  cat("Fechas oct 2019 - oct 2020 (dominio):", ifelse(fecha_ok, "OK", "FALLA"), "\n")
  cat("Un solo predio (dominio):           ", ifelse(lugar_ok, "OK", "FALLA"), "\n")
  cat("occurrenceID único (estructural):   ", ifelse(unico_ok, "OK", "FALLA"), "\n")
  invisible(all(estructural, ambiente_ok, fecha_ok, lugar_ok, unico_ok))
}

# Se detiene si algo falla, para no analizar datos que no cumplen lo esperado
stopifnot(validar_murcielagos(crudo))

# ---- 3. Limpieza: columnas que usaremos ----------------------------------------
# occurrenceID tiene la forma MMA:GEFMONT:ALM:<fase>:<punto>, p. ej. ...:LB:BOS_6
murcielagos <- crudo |>
  mutate(
    especie     = str_remove(scientificName, " \\(.*\\)$"),
    fase        = str_split_fixed(occurrenceID, ":", 5)[, 4],
    punto       = str_split_fixed(occurrenceID, ":", 5)[, 5],
    tipo_fase   = if_else(fase == "LB", "Línea base", "Monitoreo mensual"),
    ambiente    = case_when(
      str_detect(habitat, "^Bosque")           ~ "Bosque",
      str_detect(habitat, "^Plantación")       ~ "Plantación de almendros",
      str_detect(habitat, "^Vegetación mixta") ~ "Vegetación mixta"),
    alimentacion = replace_na(str_detect(occurrenceRemarks, "Alimentación"), FALSE),
    mes          = str_sub(eventDate, 1, 7),
    identificada = especie != "Chiroptera"   # "Chiroptera" = sin especie
  ) |>
  select(occurrenceID, tipo_fase, fase, punto, ambiente, mes, eventDate,
         especie, identificada, alimentacion, occurrenceRemarks)

write_csv(murcielagos, here("datos", "procesado", "murcielagos_limpio.csv"))

# ---- 4. ¿Qué especies hay en cada ambiente? (línea base, 3 ambientes) ----------
presencia <- murcielagos |>
  filter(tipo_fase == "Línea base", identificada) |>
  distinct(ambiente, especie) |>
  mutate(presente = 1) |>
  pivot_wider(names_from = ambiente, values_from = presente, values_fill = 0)

print(presencia)
write_csv(presencia, here("resultados", "murcielagos_presencia_por_ambiente.csv"))

# ---- 5. ¿Dónde se registra alimentación? ---------------------------------------
alimentacion <- murcielagos |>
  filter(alimentacion) |>
  count(tipo_fase, ambiente, name = "registros_alimentacion")

print(alimentacion)
write_csv(alimentacion, here("resultados", "murcielagos_alimentacion_por_ambiente.csv"))

# Cuántas veces se identificó cada especie y cuántos registros solo llegan a
# "Chiroptera" (limita lo que se puede comparar entre meses)
print(count(murcielagos, tipo_fase, identificada))

# ---- 6. Unión con las aves ------------------------------------------------------
# Los códigos NO coinciden: las aves usan puntos U/E/N y monitoreos M1-M8; los
# murciélagos usan sitios BOS/MIX/PLA/TBO/TVA y monitoreos MM1-MM7. Se
# comprueba con anti_join() y se une por fecha (misma salida de terreno, con
# una tolerancia de 7 días).
aves <- read_csv(here("datos", "procesado", "aves_paine_ocurrencias_limpio.csv"),
                 show_col_types = FALSE)

# 6.1 ¿Coinciden los puntos? Si todos los sitios de murciélagos quedan "afuera",
#     no se puede unir por punto y monitoreo.
sin_pareja <- anti_join(distinct(murcielagos, punto), distinct(aves, punto), by = "punto")
cat("Sitios de murciélagos sin punto de aves equivalente:", nrow(sin_pareja),
    "de", n_distinct(murcielagos$punto), "\n")

# 6.2 Unión por fecha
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

# Control: cada monitoreo de aves se une como máximo con uno de murciélagos y viceversa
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

# ---- 7. Figura (paleta Okabe-Ito) ----------------------------------------------
fig <- murcielagos |>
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
                               "No detectada" = "grey90")) +
  labs(x = NULL, y = NULL, fill = NULL,
       title = "Murciélagos por ambiente en El Almendral (línea base, oct-nov 2019)",
       caption = "Presencia por ecolocación, no abundancia. Fuente: Fernández Latapiat y Flores Meza (2021).") +
  theme_minimal()

ggsave(here("figuras", "12_murcielagos_por_ambiente.png"), fig,
       width = 8, height = 4.5, dpi = 300)