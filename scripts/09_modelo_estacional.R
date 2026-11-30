# 09_modelo_estacional.R
# ¿Cambia la proporción de aves granívoras entre otoño e invierno?
#
# Diseño: los mismos 10 puntos del método U se visitaron en cada monitoreo, así
# que las aves de un mismo punto no son independientes. Por eso se usa el punto
# como unidad (modelo mixto y remuestreo por puntos) y no cada ave.
#
# Contraste limpio: M4-M5 (otoño) contra M6-M7 (invierno). Los cuatro
# monitoreos tienen el mismo esfuerzo (50 m, 5 min), así que el cambio de
# método entre M3 y M4 no los confunde.
#
# Requiere haber corrido 07_rasgos_dieta.R (usa datos/procesado/aves_con_dieta.csv).
# Paquetes: install.packages(c("lme4", "iNEXT"))
#
# Lo que NO dice: estación y temperatura van juntas, y la dieta es la de la
# especie en general. El análisis muestra un cambio robusto, no su causa.

library(tidyverse)
library(here)
library(lme4)

set.seed(2026)  # el remuestreo es aleatorio: se fija para poder reproducirlo

aves <- read_csv(here("datos", "procesado", "aves_con_dieta.csv"))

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

m_todos  <- ajustar(por_punto)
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
# Se vuelven a elegir 10 puntos con reemplazo, 5000 veces, y se calcula la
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
# monitoreo del método U. Si falta el paquete, se avisa y se sigue.
# Función propuesta en el foro de la semana 5: riqueza_por_metodo(datos, metodo).
# Argumentos: datos (la tabla de aves), metodo ("U", "E" o "N") y q (orden de
# Hill: 0 = riqueza, 1 = Shannon, 2 = Simpson).
riqueza_por_metodo <- function(datos, metodo, q = 0) {
  stopifnot(metodo %in% c("U", "E", "N"))
  
  por_especie <- datos |>
    filter(.data$metodo == .env$metodo) |>
    group_by(monitoreo, species) |>
    summarise(n = sum(individualCount), .groups = "drop")
  
  # Una lista con un vector de abundancias por monitoreo
  abundancias <- split(por_especie$n, por_especie$monitoreo)
  
  iNEXT::iNEXT(abundancias, q = q, datatype = "abundance")
}

if (requireNamespace("iNEXT", quietly = TRUE)) {
  riqueza <- riqueza_por_metodo(aves, "U")
  print(riqueza$DataInfo)
  okabe_ito <- c("#000000", "#E69F00", "#56B4E9", "#009E73",
                 "#F0E442", "#0072B2", "#D55E00", "#CC79A7")
  
  fig_rarefaccion <- iNEXT::ggiNEXT(riqueza, type = 1) +
    scale_shape_manual(values = 1:8) +
    scale_colour_manual(values = okabe_ito) +
    scale_fill_manual(values = okabe_ito) +
    labs(x = "Número de individuos", y = "Especies esperadas") +
    theme_minimal()
  
  ggsave(here("figuras", "10_rarefaccion_monitoreos.png"), fig_rarefaccion,
         width = 8, height = 5, dpi = 300)
} else {
  message("Falta el paquete iNEXT: install.packages('iNEXT'). Se omite la rarefacción.")
}

# ---- 5. Figura: proporción por punto, otoño vs invierno ------------------------
fig <- por_punto |>
  mutate(prop = granivoras / total) |>
  ggplot(aes(estacion, prop)) +
  geom_line(aes(group = punto), colour = "grey70") +
  geom_point(aes(size = total), colour = "#E69F00", alpha = 0.8) +
  scale_y_continuous(labels = scales::percent) +
  labs(x = NULL, y = "Granívoras (% de las aves del punto)", size = "Aves en el punto",
       title = "Granívoras por punto, otoño (M4-M5) e invierno (M6-M7)",
       caption = "Método U, mismo esfuerzo. Cada punto es un punto de muestreo en un monitoreo.") +
  theme_minimal()

ggsave(here("figuras", "11_granivoras_por_punto_estacion.png"), fig,
       width = 7, height = 5, dpi = 300)