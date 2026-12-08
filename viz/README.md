# Visualizaciones

| Visualización | Caso de uso | Herramienta | Archivo |
|---|---|---|---|
| Gráfico de líneas | CU02 | Plotly | visual1.py |
| Mapa de accidentes | CU01 | GeoPandas + Plotly | visual2.py |

## Archivos de cada visualización

Para cada visualización se incluyen los siguientes archivos:

- **Código fuente:** archivo `.py` con el código utilizado para generar el gráfico.
- **Visualización interactiva:** archivo `.html` generado con Plotly.
- **Captura estática:** archivo `.png` para incluir en la memoria del proyecto.
- **Datos de origen:** datos procesados utilizados para construir la visualización.

## Visualización 1: Gráfico de líneas (CU02)

Representa la evolución de los accidentes de tráfico a lo largo del periodo analizado, permitiendo observar tendencias y comparar los valores entre los distintos periodos disponibles.

- **Código fuente:** `visual1.py`.
- **Gráfico interactivo:** `visual1.html`.
- **Captura para la memoria:** `visual1.png`.
- **Datos de origen:** datos de accidentes de la DGT procesados, agrupados temporalmente según los campos disponibles (`ANYO` y `MES`).

**Atribución de fuentes:** Fuente: DGT.

## Visualización 2: Mapa de accidentes (CU01)

Representa geográficamente los accidentes de tráfico en los municipios de la provincia de Alicante. Para ello, se utilizan los datos de accidentes de la DGT y los límites municipales del IGN.

- **Código fuente:** `visual2.py`.
- **Mapa interactivo:** `visual2.html`.
- **Captura para la memoria:** `visual2.png`.
- **Datos de origen:** datos de accidentes de la DGT y límites municipales del IGN recortados a la provincia de Alicante (`municipios_alicante.gpkg`).

**Atribución de fuentes:** Fuente: DGT. Cartografía: CC BY 4.0 IGN (ign.es).

## Fuentes y licencias

Las fuentes de datos utilizadas en las visualizaciones se documentan en `docs/fuentes/`. Sus condiciones de uso y atribuciones se recogen en [`LICENSE-DATA.md`](../LICENSE-DATA.md).

Los pies de las visualizaciones deben incluir la atribución correspondiente a las fuentes utilizadas.

## Generación de los archivos

Los archivos HTML y PNG se generan desde los scripts Python de cada visualización mediante Plotly:

```python
fig.write_html("viz/visual1.html")
fig.write_image("viz/visual1.png")
```

Para la segunda visualización se utilizarán las rutas correspondientes a `visual2.html` y `visual2.png`.

La exportación a PNG requiere tener instalado Kaleido. Las dependencias necesarias para generar las visualizaciones deben estar incluidas en `requirements.txt`.