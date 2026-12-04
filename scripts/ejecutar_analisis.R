# ejecutar_analisis.R
# Ejecuta en orden todos los scripts del análisis, del 01 al 14.
#
# Uso: abrir el proyecto (archivo .Rproj) y ejecutar este archivo completo.
# Requiere: datos/crudo/BirdFuncDat.txt (EltonTraits, ver README).
# Si la validación (05) falla, el flujo se detiene con un error.

library(here)

scripts <- c(
  "01_limpieza_aves.R",
  "02_limpieza_clima.R",
  "03_limpieza_murcielagos.R",
  "04_limpieza_dieta.R",
  "05_validacion.R",
  "06_datos_ausentes.R",
  "07_eventos.R",
  "08_hallazgos_exploratorios.R",
  "09_agrupar_y_anidar.R",
  "10_dieta_por_monitoreo.R",
  "11_clima_por_monitoreo.R",
  "12_modelo_estacional.R",
  "13_murcielagos.R",
  "14_diccionarios.R"
)

for (script in scripts) {
  message("Ejecutando ", script)
  source(here("scripts", script), local = new.env())
}
