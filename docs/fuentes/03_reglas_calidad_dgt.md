# Reglas de interpretación de calidad — DGT Alicante (2023–2024)

**Proyecto:** accidentes-alicante-dw. **Fuente:** diccionario DGT `Diccionario_Tabla_Accidentes.xlsx` aportado por el equipo. **Ámbito:** 7.645 accidentes con víctimas, Alicante, 2023–2024.

## Decisiones iniciales

| Campo | Código / situación | Significado según diccionario DGT | Decisión de tratamiento |
|---|---|---|---|
| `COD_MUNICIPIO` | `00000` | Municipio de menos de 5.000 habitantes | Conservar código literal; **no** asociar a un municipio INE específico ni imputarlo |
| `COD_MUNICIPIO` | Vacío/nulo | Sin dato | Marcar ausencia; mantener fila |
| `CONDICION_METEO` | `7` | Se desconoce | Conservar como categoría desconocida, excluir de comparaciones de meteorología observada |
| `CONDICION_METEO` | `999` | Sin especificar | Conservar el código y etiquetar como sin especificar |
| `CONDICION_FIRME` | `9` | Se desconoce | Conservar y etiquetar como desconocido |
| `CONDICION_FIRME` | `999` | Sin especificar | Conservar y etiquetar como sin especificar |
| `CONDICION_ILUMINACION` | `999` | Sin especificar | Conservar y etiquetar como sin especificar |
| `VISIB_RESTRINGIDA_POR` | `18` | Se desconoce | Conservar y etiquetar como desconocido |
| `VISIB_RESTRINGIDA_POR` | `999` | Sin especificar | Conservar y etiquetar como sin especificar |
| `PRIORI_AGENTE` | `999` | Sin especificar | No interpretar como «No»: mantener categoría |
| `PRIORI_NORMA` | `999` | Sin especificar | No interpretar como «No»: mantener categoría |
| `CONDICION_VIENTO` | `.` | No se aprecia viento fuerte | **No** equiparar con valor vacío |
| `CONDICION_VIENTO` | `1` | Viento fuerte | Conservar como categoría observada |
| `CONDICION_NIEBLA` | `1`, `2` | Niebla ligera / intensa | Conservar categorías observadas |
| `CONDICION_NIEBLA` | Vacío/nulo | No está definido como categoría positiva en el diccionario | Conservar nulo; no interpretar automáticamente como «sin niebla» |
| `ISLA` | Vacío/nulo | No aplica | Categoría no aplicable en Alicante; no imputar |
| `CARRETERA` | Vacío/nulo | No inventariada | Conservar el accidente; marcar carretera no inventariada |

## Conteos comprobados en el perfil generado por Pentaho

- `COD_MUNICIPIO = 00000`: **380 accidentes** (4,97%).
- `CONDICION_FIRME = 999,0`: **4**.
- `CONDICION_ILUMINACION = 999,0`: **4**.
- `CONDICION_METEO = 999,0`: **3**.
- `PRIORI_AGENTE = 999,0`: **5.169**.
- `PRIORI_NORMA = 999,0`: **5.169**.
- `VISIB_RESTRINGIDA_POR = 999,0`: **5**.

Los valores anteriores proceden del perfil de calidad compartido por el grupo. La auditoría suma **107.030 ocurrencias** (7.645 filas × 14 campos) y **409 combinaciones distintas**. Para valores nulos hay que calcular la frecuencia final usando el CSV corregido; el recuento `0` mostrado en un perfil anterior era un artefacto del agrupador.

## Reglas de conservación y publicación

1. No eliminar accidentes únicamente por tener un código especial o un dato ausente.
2. No reemplazar todos los `999` de forma global: interpretar por columna y diccionario.
3. Mantener sin modificar las fuentes en `data/raw/` y las salidas de extracción en `data/interim/`.
4. Si se generan etiquetas interpretadas, crear columnas nuevas y conservar el código de origen.
5. No imputar una estación meteorológica ni municipio individual cuando la fuente no permite identificarlo.
6. Una vez aplicadas transformaciones, verificar que `válidos + inválidos = 7.645` y que no cambie la granularidad de una fila por accidente.

## Pendiente antes de modificar el `.ktr`

- Calcular las frecuencias completas de vacíos/nulos y códigos especiales en las **14 variables** usando la versión corregida del perfil.
- Verificar el conjunto de códigos de cada campo contra el diccionario oficial.
- Decidir qué indicadores derivados concretos se necesitan para el almacén; el tratamiento inicial recomendado es **etiquetar**, no borrar ni sustituir códigos.
