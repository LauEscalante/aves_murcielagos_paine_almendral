# aves_paine_almendral

Proyecto final del curso *Visualización de datos medioambientales con R* (AGP3141, UC Chile).

**Aves y murciélagos en un huerto de Paine: qué cambia con las estaciones y quién cumple cada función.** Análisis reproducible de datos públicos de un predio de paltos y almendros (El Almendral, Paine, Región Metropolitana, Chile), con un informe narrativo en Quarto para público general.

- **Informe:** `informe/informe.qmd` (HTML: `informe/informe.html`)
- **Página web:** pendiente (GitHub Pages)
- **DOI del repositorio (Zenodo):** pendiente

**Los datos son reales y no fueron generados por mí ni por IA.** Pertenecen a sus autores y se usan con fines académicos.

## Índice

1. [Pregunta y hallazgos](#pregunta-y-hallazgos)
2. [Cómo reproducir el análisis](#cómo-reproducir-el-análisis)
3. [Estructura del proyecto](#estructura-del-proyecto)
4. [Scripts](#scripts)
5. [Pilares de reproducibilidad](#pilares-de-reproducibilidad)
6. [Validación de los datos](#validación-de-los-datos)
7. [Fuentes de los datos y licencias](#fuentes-de-los-datos-y-licencias)
8. [Diccionario de variables](#diccionario-de-variables)
9. [Decisiones sobre los datos](#decisiones-sobre-los-datos)
10. [Uso de IA](#uso-de-ia)

## Pregunta y hallazgos

**¿Cómo cambia la comunidad de aves del huerto a lo largo del año, y qué aves y murciélagos podrían aportar al control de plagas?**

1. **Las aves cambian con la estación.** Con los monitoreos de igual esfuerzo (M4 a M7), las aves granívoras bajan de cerca de 60 % en otoño a cerca de 19 % en invierno. El cambio se mantiene sin el punto U10, donde se registraron todas las palomas, y se comprobó con un modelo mixto y con remuestreo por puntos.
2. **Cada función la cumplen aves distintas.** Las 18 especies insectívoras son todas nativas, y las dos especies introducidas comen sobre todo semillas.
3. **Los murciélagos usan la plantación para alimentarse.** Tres de las cuatro especies identificadas en la línea base aparecen en los almendros. Son registros de presencia, no de abundancia.

Límites: no hay datos de plagas ni de presas, la dieta es la de cada especie en general (EltonTraits), y el cambio de otoño a invierno no tiene causa demostrada, porque estación y temperatura van juntas. Están detallados en el informe.

## Cómo reproducir el análisis

1. Clonar o descargar el repositorio y abrir `aves_paine_almendral.Rproj` en RStudio (así las rutas relativas con `here()` funcionan).
2. Restaurar el entorno de paquetes con `renv`: en la consola de R, `renv::restore()`.
3. Descargar `BirdFuncDat.txt` (EltonTraits 1.0) desde <https://esapubs.org/archive/ecol/E095/178/> y guardarlo en `datos/crudo/`. No está en el repositorio.
4. Comprobar que en `datos/crudo/` estén estos archivos (los demás vienen en el repositorio):
   - `aves_paine_ocurrencias_raw.tsv` y `aves_paine_eventos_raw.tsv` (aves, GBIF)
   - `occurrence_murcielagos.txt` (murciélagos, GBIF)
   - `clima_inia_el_milagro_diario.xlsx` (clima, INIA)
   - `BirdFuncDat.txt` (dieta, EltonTraits)
5. Ejecutar en orden los scripts de `scripts/`, del `01` al `11` (ver la lista abajo).
6. Instalar Quarto (versión 1.4 o superior) y renderizar el informe: `quarto render informe/informe.qmd`.

Versiones de R y de los paquetes: `renv.lock` y `resultados/session_info.txt`. El remuestreo usa `set.seed(2026)`, por lo que los resultados se repiten.

## Estructura del proyecto

```
aves_paine_almendral/
├── datos/
│   ├── crudo/          tablas originales, sin modificar
│   ├── procesado/      tablas generadas por los scripts
│   └── diccionarios/   diccionario de datos generado con datawizard
├── scripts/            scripts de R numerados en orden de ejecución
├── resultados/         tablas de resultados generadas por los scripts
├── figuras/            gráficos generados en el análisis
├── informe/            informe en Quarto (informe.qmd) y bibliografía
├── renv/ y renv.lock   entorno de paquetes
└── aves_paine_almendral.Rproj
```

## Scripts

| Script | Qué hace |
|---|---|
| `01_limpieza.R` | Lectura, chequeos y limpieza de los datos crudos de aves |
| `02_datos_ausentes.R` | Resumen y visualización de datos ausentes |
| `03_hallazgos.R` | Primera versión de tres figuras (dominancia, introducidas por monitoreo, rapaces). Quedó del primer borrador y no se usa en el informe final |
| `04_eventos.R` | Separa el `eventID`, une la tabla de eventos con las ocurrencias (`left_join` y `anti_join`) y grafica el esfuerzo de muestreo |
| `05_group_by_nest.R` | Agrupa por monitoreo con `nest()` y `map()`, calcula `prop.test()` y grafica la proporción de introducidas con su intervalo de confianza |
| `06_validacion.R` | Validación de la tabla limpia de aves (`validar_aves()`) |
| `07_rasgos_dieta.R` | Une las aves con los rasgos de dieta de EltonTraits, las clasifica en grupos y calcula la proporción por monitoreo con su intervalo de confianza |
| `08_clima.R` | Lee el clima diario de la estación El Milagro (INIA) y resume los 30 días previos a cada monitoreo |
| `09_modelo_estacional.R` | Modelo mixto y remuestreo por puntos para granívoras entre otoño e invierno, y rarefacción de especies |
| `10_murcielagos.R` | Valida y limpia los registros de murciélagos, y los une con los monitoreos de aves por fecha |
| `11_diccionarios.R` | Genera el diccionario de datos de las tablas procesadas |

Los números de las figuras en `figuras/` no siempre coinciden con los del script que las genera.

## Validación de los datos

| Tabla | Dónde | Qué se comprueba |
|---|---|---|
| Aves, limpia | `06_validacion.R` | Validación estructural y de contenido de la tabla limpia (`validar_aves()`) |
| Rasgos de dieta | `07_rasgos_dieta.R` | Ninguna especie queda sin rasgos (`anti_join()` y `stopifnot()`) |
| Clima | `08_clima.R` | 731 días, sin fechas repetidas, y se cuentan los días sin dato |
| Murciélagos | `10_murcielagos.R` | Especies válidas, ambientes conocidos, fechas entre octubre de 2019 y octubre de 2020, un solo predio y `occurrenceID` único |
| Unión aves y murciélagos | `10_murcielagos.R` | Cada monitoreo se une con uno solo (`stopifnot()`). Los códigos de punto no coinciden (`anti_join()`), por eso la unión es por fecha, con 7 días de tolerancia |

## Fuentes de los datos y licencias

- **Aves.** Alvarado Orellana S A, Santander Zapata F J, Figueroa Rojas R A, Flores Meza S P (2021). *Monitoreo de aves rapaces y no rapaces en una plantación de paltos y almendros, comuna de Paine, Región Metropolitana de Santiago, Chile.* Versión 1.3. Ministerio del Medio Ambiente de Chile. <https://doi.org/10.15468/33myh9> (GBIF, CC BY 4.0). Consultoría realizada por la Unión de Ornitólogos de Chile (UNORCH), Proyecto GEF Montaña.
- **Murciélagos.** Fernández Latapiat I, Flores Meza S (2021). *Registros de murciélagos nativos en una plantación de paltos y almendros, comuna de Paine, Región Metropolitana de Santiago, Chile.* Versión 1.3. Ministerio del Medio Ambiente de Chile. <https://doi.org/10.15468/fammcc> (GBIF, CC BY 4.0).
- **Dieta.** Wilman H, Belmaker J, Simpson J, de la Rosa C, Rivadeneira M M, Jetz W (2014). EltonTraits 1.0: Species-level foraging attributes of the world's birds and mammals. *Ecology* 95: 2027. <https://doi.org/10.1890/13-1917.1>. El archivo no se incluye en el repositorio.
- **Clima.** Instituto de Investigaciones Agropecuarias (INIA), Red Agrometeorológica de INIA, estación El Milagro, Buin. <https://www.agrometeorologia.cl>. Datos diarios de temperatura y lluvia de 2019 y 2020. La estación está a unos 12 km del predio y se usa solo como contexto.

Datos de las aves: 407 registros de 38 especies (816 individuos) en 8 monitoreos (M1 a M8, entre diciembre de 2019 y octubre de 2020), con tres métodos de muestreo: U (aves no rapaces diurnas dentro de la plantación), E (rapaces diurnas en el borde plantación-bosque) y N (rapaces nocturnas con playback). El esfuerzo de muestreo cambió durante el estudio (en U, de 200 m y 10 minutos a 50 m y 5 minutos desde M4), por lo que las comparaciones se hacen dentro de un mismo método y, entre estaciones, con M4 a M7.

## Diccionario de variables

Los diccionarios generados automáticamente (tipos, valores faltantes y rangos) están en `datos/diccionarios/`. El significado de cada variable es el siguiente.

**Aves con dieta** (`datos/procesado/aves_con_dieta.csv`)

| Variable | Descripción |
|---|---|
| `gbifID` | Identificador del registro en GBIF |
| `punto` | Punto de muestreo (la letra es el método: U, E o N) |
| `monitoreo` | Campaña de monitoreo, M1 a M8 |
| `n_registro` | Número del registro dentro del punto y monitoreo |
| `order`, `family`, `species` | Orden, familia y especie |
| `individualCount` | Número de individuos registrados |
| `establishmentMeans` | Origen según GBIF (`native` o `introduced`) |
| `eventDate` | Fecha del monitoreo |
| `metodo` | U, E o N (ver arriba) |
| `origen` | `nativa` o `introducida` (traducción de `establishmentMeans`) |
| `nombre_elton` | Nombre científico en EltonTraits (8 especies tienen otro nombre que en GBIF) |
| `English` | Nombre en inglés según EltonTraits |
| `inv`, `vend`, `scav`, `fruit`, `nect`, `seed` | Porcentaje de la dieta de la especie: invertebrados, vertebrados endotermos, carroña, frutos, néctar y semillas |
| `certeza` | Certeza de la información de dieta en EltonTraits |
| `grupo` | Grupo de dieta: el primer grupo que alcanza 50 % (carroñera, depredadora de vertebrados, insectívora, granívora, frugívora/nectarívora) o mixta |

**Clima** (`datos/procesado/clima_el_milagro_diario.csv`)

| Variable | Descripción |
|---|---|
| `fecha` | Día (2019-01-01 a 2020-12-31) |
| `temp_media`, `temp_min`, `temp_max` | Temperatura media, mínima y máxima del día (°C) |
| `lluvia` | Lluvia del día (mm) |

**Murciélagos** (`datos/procesado/murcielagos_limpio.csv`)

| Variable | Descripción |
|---|---|
| `occurrenceID` | Identificador del registro (`MMA:GEFMONT:ALM:<fase>:<sitio>`) |
| `tipo_fase`, `fase` | Línea base o monitoreo mensual, y su código (LB, MM1 a MM7) |
| `punto` | Sitio de muestreo (por ejemplo, BOS, MIX, PLA) |
| `ambiente` | Bosque, plantación de almendros o vegetación mixta |
| `mes`, `eventDate` | Mes y fecha del registro |
| `especie`, `identificada` | Especie detectada, y si se llegó a especie (`Chiroptera` = sin especie) |
| `alimentacion` | Si las observaciones del registro indican alimentación |
| `occurrenceRemarks` | Observaciones originales |

## Decisiones sobre los datos

- **Idioma.** Se mantienen los nombres de columna de Darwin Core (GBIF), como `species` o `eventDate`, a propósito, para que los datos se puedan comparar con GBIF. Las columnas, los scripts y los textos propios están en español.
- **Coordenadas.** Los autores resguardaron las coordenadas (`informationWithheld`), por lo que no hay mapas ni análisis espacial.
- **Esfuerzo.** Cambió durante el estudio. Las rapaces nocturnas (N) solo se buscaron en M5, M7 y M8. Con la tabla de eventos se distingue una visita sin aves de un monitoreo sin esfuerzo (10 eventos sin aves, en `resultados/eventos_sin_aves.csv`).
- **Grupos de dieta.** La dieta es la de la especie en general, no la que se observó en el huerto. Con un umbral de 60 % o 70 %, más especies pasan a "mixta" (`resultados/grupos_dieta_sensibilidad_umbral.csv`).
- **Clima.** La estación El Milagro está a unos 12 km del predio. Se comparó con la estación de la Dirección Meteorológica de Chile en Paine Huelquén (temperatura casi idéntica, pero los totales de lluvia difieren), por lo que el clima se usa solo como contexto.
- **Murciélagos.** Son registros de presencia por detección de sonido, no abundancias. Todos los registros mensuales incluyen alimentación, por lo que ese dato no permite comparar ambientes.
- **Datos crudos.** Las tablas originales no se modifican y no se eliminan filas por datos ausentes.

## Uso de IA

Usé Claude (Anthropic) para revisar y corregir código.
