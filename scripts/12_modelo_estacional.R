# 12_modelo_estacional.R
# ¿Cambia la proporción de aves granívoras entre otoño e invierno?
#
# Diseño: en el método U se visitaron 10 puntos por monitoreo. Nueve fueron los
# mismos en todos (U1 a U6, U8, U9 y U10) y el décimo cambió de lugar: U7 de M1 a
# M4 y U11 de M5 a M8. Las aves de un mismo punto no son independientes. Por eso
# se usa el punto como unidad (modelo mixto y remuestreo por puntos) y no cada ave.
#
# Contraste limpio: M4-M5 (otoño) contra M6-M7 (invierno). Los cuatro
# monitoreos tienen el mismo esfuerzo (50 m, 5 min), así que el cambio de
# método entre M3 y M4 no los confunde.
#
# Lee:    datos/procesado/aves_con_dieta.csv  (script 04)
# Guarda: resultados/modelo_granivoras_estacion.csv
#         resultados/granivoras_otono_invierno_remuestreo.csv
#         figuras/10_rarefaccion_monitoreos.png
#         figuras/11_granivoras_por_punto_estacion.png
# Paquetes: lme4, iNEXT
#
# Lo que NO dice: estación y temperatura van juntas, y la dieta es la de la
# especie en general. El análisis muestra un cambio robusto, no su causa.

library(tidyverse)
library(here)
library(lme4)
library(iNEXT)

set.seed(2026)  # el remuestreo es aleatorio: se fija para poder reproducirlo

aves <- read_csv(here("datos", "procesado", "aves_con_dieta.csv"),
                 show_col_types = FALSE)

# ---- 1. Datos por punto y monitoreo (método U, mismo esfuerzo) -----------------
por_punto <- aves |>
  filter(metodo == "U", monitoreo %in% c("M4", "M5", "M6", "M7")) |>
  mutate(estacion = if_else(monitoreo %in% c("M4", "M5"), "otoño", "invierno"),
         estacion = factor(estacion, levels = c("otoño", "invierno"))) |>
  group_by(estacion, monitoreo, punto) |>
  summarise(total = sum(individualCount),
            granivoras = sum(individualCount[grupo == "Granívora"]),
            .groups = "drop") |>
  filter(total > 0)   # un punto sin aves no aporta a la proporción

# ---- 2. Modelo mixto: proporción de granívoras ~ estación + (1 | punto) --------
ajustar <- function(df) {
  glmer(cbind(granivoras, total - granivoras) ~ estacion + (1 | punto),
        family = binomial, data = df)
}

m_todos   <- ajustar(por_punto)
m_sin_u10 <- ajustar(filter(por_punto, punto != "U10"))  # punto de las palomas

resumen_modelo <- function(m, nombre) {
  est <- fixef(m)["estacioninvierno"]
  se  <- sqrt(diag(vcov(m)))["estacioninvierno"]
  tibble(modelo = nombre,
         razon_de_odds = exp(est),
         ic_inf = exp(est - 1.96 * se),
         ic_sup = exp(est + 1.96 * se),
         p = summary(m)$coefficients["estacioninvierno", "Pr(>|z|)"])
}

tabla_modelo <- bind_rows(resumen_modelo(m_todos, "Todos los puntos"),
                          resumen_modelo(m_sin_u10, "Sin el punto U10"))
print(tabla_modelo)
write_csv(tabla_modelo, here("resultados", "modelo_granivoras_estacion.csv"))

# ---- 3. Remuestreo por puntos: diferencia otoño - invierno ---------------------
# Se vuelven a elegir los puntos con reemplazo, 5000 veces, y se calcula la
# diferencia de proporciones. El intervalo es el 95 % central.
diferencia <- function(df) {
  p <- df |> group_by(estacion) |>
    summarise(prop = sum(granivoras) / sum(total), .groups = "drop")
  p$prop[p$estacion == "otoño"] - p$prop[p$estacion == "invierno"]
}

remuestrear <- function(df, B = 5000) {
  puntos <- unique(df$punto)
  map_dbl(seq_len(B), \(i) {
    elegidos <- sample(puntos, length(puntos), replace = TRUE)
    diferencia(map_dfr(elegidos, \(p) filter(df, punto == p)))
  })
}

resumen_boot <- function(df, nombre) {
  d <- remuestrear(df)
  tibble(analisis = nombre,
         diferencia = diferencia(df),
         ic_inf = quantile(d, 0.025), ic_sup = quantile(d, 0.975))
}

tabla_boot <- bind_rows(resumen_boot(por_punto, "Todos los puntos"),
                        resumen_boot(filter(por_punto, punto != "U10"), "Sin el punto U10"))
print(tabla_boot)
write_csv(tabla_boot, here("resultados", "granivoras_otono_invierno_remuestreo.csv"))

# ---- 4. Riqueza de especies con rarefacción (corrige por esfuerzo) -------------
# Cuántas especies se esperan con el mismo número de individuos en cada
# monitoreo del método U.
#
# riqueza_por_metodo(datos, metodo, q)
#   datos:  la tabla de aves
#   metodo: "U", "E" o "N"
#   q:      orden de Hill (0 = riqueza, 1 = Shannon, 2 = Simpson)
riqueza_por_metodo <- function(datos, metodo, q = 0) {
  stopifnot(metodo %in% c("U", "E", "N"))
  
  por_especie <- datos |>
    filter(.data$metodo == .env$metodo) |>
    group_by(monitoreo, species) |>
    summarise(n = sum(individualCount), .groups = "drop")
  
  # Una lista con un vector de abundancias por monitoreo
  abundancias <- split(por_especie$n, por_especie$monitoreo)
  
  iNEXT(abundancias, q = q, datatype = "abundance")
}

riqueza <- riqueza_por_metodo(aves, "U")
print(riqueza$DataInfo)

# ---- Figura: especies esperadas según individuos contados, un panel por monitoreo ----
datos_rar <- fortify(riqueza, type = 1) |>
  as_tibble()
names(datos_rar) <- tolower(names(datos_rar))
if (!"assemblage" %in% names(datos_rar)) datos_rar <- rename(datos_rar, assemblage = site)

observado <- datos_rar |>
  filter(method == "Observed") |>
  mutate(panel = paste0(assemblage, " (", round(x), " individuos)"))

curva <- datos_rar |>
  filter(method != "Extrapolation") |>
  left_join(select(observado, assemblage, panel), by = "assemblage")

fig_rarefaccion <- ggplot(curva, aes(x, y)) +
  geom_ribbon(aes(ymin = y.lwr, ymax = y.upr), fill = "#0072B2", alpha = 0.2) +
  geom_line(colour = "#0072B2", linewidth = 1) +
  geom_point(data = observado, colour = "#D55E00", size = 3) +
  geom_text(data = observado, aes(label = round(y)),
            colour = "#D55E00", vjust = -1, size = 3.5) +
  facet_wrap(~ panel, nrow = 2) +
  labs(title = "Especies esperadas según el número de individuos contados",
       x = "Número de individuos contados",
       y = "Especies esperadas",
       caption = "Método U. Línea azul: especies esperadas (rarefacción); banda: intervalo de confianza del 95 %.\nPunto naranjo: lo observado en el monitoreo, con su número de especies.") +
  theme_minimal(base_size = 13) +
  theme(strip.text = element_text(face = "bold", hjust = 0))

ggsave(here("figuras", "10_rarefaccion_monitoreos.png"), plot = fig_rarefaccion,
       width = 11, height = 6, dpi = 300)

# ---- 5. Figura: porcentaje de granívoras por punto, otoño e invierno -----------
# Un punto por estación (se suman los dos monitoreos de cada estación). El color
# distingue la estación y el número es la cantidad de aves contadas.
por_punto_estacion <- por_punto |>
  group_by(punto, estacion) |>
  summarise(total = sum(total), granivoras = sum(granivoras), .groups = "drop") |>
  mutate(porcentaje = 100 * granivoras / total)

orden_puntos <- por_punto_estacion |>
  filter(estacion == "otoño") |>
  arrange(porcentaje) |>
  pull(punto)

fig_puntos <- por_punto_estacion |>
  mutate(punto = factor(punto, levels = orden_puntos)) |>
  ggplot(aes(porcentaje, punto)) +
  geom_line(aes(group = punto), colour = "grey70", linewidth = 1) +
  geom_point(aes(colour = estacion), size = 4) +
  geom_text(aes(label = total), vjust = -1.1, size = 3.5) +
  scale_colour_manual(values = c("otoño" = "#E69F00", "invierno" = "#0072B2"),
                      name = "Estación") +
  scale_x_continuous(labels = \(x) paste0(x, " %"), limits = c(0, 100)) +
  labs(title = "Granívoras por punto de muestreo: más en otoño que en invierno",
       x = "Aves granívoras (% de las aves del punto)", y = "Punto de muestreo",
       caption = "Método U, mismo esfuerzo. Otoño: M4 y M5. Invierno: M6 y M7. El número es la cantidad de aves contadas.") +
  theme_minimal(base_size = 13)

ggsave(here("figuras", "11_granivoras_por_punto_estacion.png"), plot = fig_puntos,
       width = 8, height = 5.5, dpi = 300)
