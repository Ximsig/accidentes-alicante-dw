# Apartado 3.1 — Diseño conceptual del almacén de accidentes de Alicante

**Proyecto:** Adquisición y Preparación de Datos (APD)  
**Ámbito:** Provincia de Alicante, accidentes con víctimas de 2023 y 2024  
**Enfoque:** Modelado dimensional siguiendo las etapas de Kimball (proceso, granularidad, dimensiones y hechos)  
**Fuentes:** DGT (accidentes), INE (población municipal), AEMET (meteorología y normales históricas). La cartografía IGN queda como fuente complementaria y no forma parte del esquema SQL implementado.

## 1. Objetivo y procesos de negocio

Se pretende analizar **dónde**, **cuándo** y **en qué condiciones** se producen los accidentes con víctimas en Alicante, cuantificar sus consecuencias y contextualizarlos con población municipal y datos climatológicos. Se identifican **cuatro procesos analíticos** independientes:

1. **Accidentalidad vial DGT:** accidentes individuales con víctimas, temporalidad, localización municipal, vía y ambiente.
2. **Demografía municipal INE:** población residente por municipio y año, para contextualizar indicadores territoriales.
3. **Observación climática AEMET:** resumen meteorológico mensual por estación.
4. **Normales climatológicas AEMET:** referencias mensuales históricas del periodo 1991–2020.

Se combinan mediante dimensiones conformadas cuando el nivel de detalle coincide. **Los hechos no se unen entre sí fila a fila** si tienen granularidades diferentes.

## 2. Declaración formal de granularidad

| Hecho conceptual | Grano — significado de una fila | Identificador natural |
|---|---|---|
| **Accidente** | Un accidente con víctimas registrado por la DGT | `(año, id_accidente_dgt)` |
| **Población municipal** | Población de un municipio identificable en un año | `(municipio, año)` |
| **Clima mensual** | Observación de una estación en un mes de un año | `(estación, año, mes)` |
| **Normal climatológica** | Normal histórica de una estación para un mes y un periodo de referencia | `(estación, mes, periodo_referencia)` |

**Advertencia temporal:** la fuente DGT incorporada contiene año, mes, día *de la semana* y hora, pero **no el día de calendario del accidente**. Por tanto, no es posible construir una fecha diaria real ni enlazar cada accidente con un día lluvioso de AEMET.

## 3. Dimensiones de análisis

| Dimensión conformada | Principales atributos conceptuales | Hechos relacionados |
|---|---|---|
| **Año** | Año natural, 2023/2024 | Accidente, Población, Clima mensual |
| **Mes** | Número, nombre, trimestre, estación del año | Accidente, Clima mensual, Normal climatológica |
| **Día de semana** | Lunes a domingo, indicador de fin de semana | Accidente |
| **Hora** | Hora 0–23, franja horaria | Accidente |
| **Municipio** | Código INE, código DGT, denominación, municipio agrupado | Accidente, Población |
| **Vía** | Zona, carretera, tipo de vía, titularidad, sentido, trazado, nudo | Accidente |
| **Ambiente DGT** | Meteorología en el siniestro, iluminación, firme, niebla, viento, visibilidad, circulación | Accidente |
| **Tipo de accidente** | Código y descripción del siniestro | Accidente |
| **Estación AEMET** | Indicativo, nombre y coordenadas cuando estén verificadas | Clima mensual, Normal climatológica |

El código `00000` corresponde a una **agrupación municipal no individualizable** en estos datos: se mantiene para conservar los totales provinciales, pero **no se le asigna población municipal ni geometría particular**. El almacén conserva 380 accidentes en esta agrupación (171 en 2023 y 209 en 2024).

La dimensión **Ambiente DGT** no equivale a las observaciones mensuales de AEMET: la primera describe las condiciones reportadas en el accidente; la segunda, una estación y un mes.

## 4. Medidas e indicadores

### Accidentalidad

- **Número de accidentes:** medida unitaria `1` por siniestro (sumable).
- **Víctimas a 24 h y 30 días:** fallecidos, heridos graves, heridos leves y totales, conservados separadamente para cada horizonte.
- **Número de vehículos** implicados.
- **Gravedad:** clasificación derivada `mortal`, `grave` o `leve`, y banderas de accidente mortal a 24 h/30 días.
- **Punto kilométrico:** descriptor del accidente, no una medida aditiva.

### Demografía

- **Población total, hombres y mujeres** por municipio y año. Es una medida de *stock*: no debe sumarse indiscriminadamente entre años.

### Climatología

- **Precipitación mensual** (mm), **temperatura**, **humedad**, **días con lluvia/niebla/tormenta**; y las correspondientes **normales mensuales** de referencia. La precipitación se puede agregar por meses dentro de la **misma estación**, pero no sumar precipitaciones de distintas estaciones para producir un total provincial.

### Indicadores derivados

- Accidentes por 10.000 habitantes, agregando previamente accidente y población al **mismo municipio y año**. Se excluye `00000`.
- Proporción de accidentes mortales **dentro de cada grupo** (por meteorología, vía, iluminación o año).
- Variaciones interanuales y anomalías de precipitación respecto a 1991–2020.

**Interpretación:** estas tasas descriptivas no constituyen tasas de riesgo por circulación porque no se dispone de vehículos-kilómetro, intensidad de tráfico ni exposición temporal a cada meteorología.

## 5. Matriz de procesos y dimensiones (bus matrix de Kimball)

| Proceso / hecho | Año | Mes | Día semana | Hora | Municipio | Vía | Ambiente DGT | Tipo accidente | Estación AEMET |
|---|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|:---:|
| Accidente DGT | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | ✓ | — |
| Población INE | ✓ | — | — | — | ✓ | — | — | — | — |
| Clima mensual AEMET | ✓ | ✓ | — | — | — | — | — | — | ✓ |
| Normal 1991–2020 | — | ✓ | — | — | — | — | — | — | ✓ |

La ausencia de un vínculo estación↔municipio o estación↔accidente **es deliberada**: no hay correspondencia espacial y diaria validada que permita asignar las mediciones de una estación a cada accidente.

## 6. Diagrama conceptual

![Modelo conceptual de los cuatro procesos y las dimensiones compartidas](modelo_conceptual_alicante.png)

Versiones editables: [`modelo_conceptual_alicante.drawio`](modelo_conceptual_alicante.drawio) y [`modelo_conceptual_alicante.dot`](modelo_conceptual_alicante.dot).

```mermaid
flowchart LR
    A[Accidentes DGT] --- Y[Año]
    A --- M[Mes]
    A --- D[Día de semana]
    A --- H[Hora]
    A --- U[Municipio]
    A --- V[Vía]
    A --- E[Ambiente DGT]
    A --- T[Tipo de accidente]
    P[Población municipal INE] --- Y
    P --- U
    C[Clima mensual AEMET] --- Y
    C --- M
    C --- S[Estación AEMET]
    N[Normal climatológica 1991-2020] --- M
    N --- S
```

## 7. Decisiones y límites de calidad

- Se mantiene la granularidad de cada fuente y se evitan uniones directas entre accidentes y estaciones meteorológicas.
- En el accidente de 2023 con ID DGT `5118`, el total de víctimas a 24 h declarado (`3`) difiere de la suma de las categorías (`2`). Se conserva el dato original y se documenta la discrepancia.
- Dos observaciones de AEMET carecen de temperatura media; no se imputan a cero. La estación 8025 también tiene meses sin recuento de días lluviosos.
- Los indicadores de víctimas a 24 h y a 30 días no se mezclan.
- Las geometrías IGN podrán relacionarse por código INE una vez preparadas, sin atribuirles precisión de ubicación puntual de accidentes que la DGT no proporciona.

## 8. Correspondencia con el modelo lógico y físico

El diseño conceptual se materializa en **9 dimensiones y 4 hechos** dentro del esquema `dw`. Véanse [`03_2_diseno_logico.md`](03_2_diseno_logico.md), [`03_3_diseno_fisico.md`](03_3_diseno_fisico.md) y [`../../sql/README.md`](../../sql/README.md). El diagrama conceptual representa procesos y vínculos analíticos; **no sustituye** al esquema relacional ni es un diagrama de claves foráneas.
