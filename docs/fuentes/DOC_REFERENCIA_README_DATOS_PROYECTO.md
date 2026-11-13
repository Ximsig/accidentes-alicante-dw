# Datos para el repositorio accidentes-alicante-dw

Este ZIP **sí contiene datos reales** filtrados y procesados, además de los ZIP originales de AEMET. Está pensado para **descomprimirse en la raíz** de https://github.com/Ximsig/accidentes-alicante-dw respetando sus rutas. No subir el archivo ZIP cerrado como sustituto de sus contenidos.

## Inventario

- `data/processed/dgt/`: microdatos DGT filtrados a Alicante; CSV conjunto 2023–2024 y dos archivos separados por año. CSV delimitados por **coma**.
- `data/processed/ine/`: población municipal INE 2023–2024, CSV delimitado por **punto y coma**.
- `data/processed/aemet/`: observaciones de AEMET mensuales normalizadas 2023–2024 para dos estaciones, y medias históricas 1991–2020; CSV delimitados por **punto y coma**.
- `data/aemet/raw/`: ZIP de AEMET oficiales 2023 y 2024, **con contenido real**, incluidos ZIP anidados de climatologías.
- `data/reference/`: diccionario DGT original y fichero INE 2856 original.
- `docs/calidad/`: dos informes Excel de calidad/población.
- `docs/fuentes/README_datos.md`: metadatos y advertencias de integración.
- `MANIFEST_ARCHIVOS.tsv`: inventario de rutas, bytes y SHA-256.

**No incluidos**: los Excel nacionales originales de la DGT (grandes, conservar localmente y documentar su descarga) ni los GeoPackage históricos del IGN (no fueron adjuntados aquí y son grandes). El IGN filtrado para Alicante sigue pendiente.

**IMPORTANTE:** Los CSV son salidas exploratorias existentes, no transformaciones ETL de Pentaho. Se debe implementar la reproducción en Pentaho y documentar las reglas antes de presentarlo como un proceso ETL terminado.

## Copiar al repositorio sin sobrescribir trabajo

1. Descomprimir el ZIP en una carpeta temporal y revisar `MANIFEST_ARCHIVOS.tsv`.
2. Copiar sus carpetas dentro de la raíz del repositorio clonado, fusionándolas con las existentes.
3. Revisar `README.md` / `.gitignore` propios de vuestro repositorio; este paquete no sobrescribe ninguno de esos dos ficheros.
4. `git status` para revisar todos los cambios, luego `git add data/ docs/ README_DATOS.md MANIFEST_ARCHIVOS.tsv`, `git commit -m "Añadir datasets DGT INE y AEMET de Alicante"`, y `git push` en vuestra rama.
5. No publicar claves API, secretos ni archivos enormes del IGN.
