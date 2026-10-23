# Cómo trabajamos en el repositorio

## Quién lleva cada carpeta

| Carpeta | Responsable | Apartado |
|---|---|---|
| `docs/fuentes/`, `viz/` | Miguel | 1, 2, 6 |
| `sql/`, `docs/diagramas/` | Lucas | 3 |
| `etl/`, `data/` | Blanca | 4 |
| `rdf/`, `docs/memoria/`, raíz del repo | Ximo | 5, 7, 8 |

Cualquiera puede proponer cambios en cualquier carpeta, pero el responsable revisa el pull request.

## Flujo de trabajo

1. **Nunca se sube directamente a `main`.** `main` siempre tiene que funcionar.
2. Crea una rama desde `main` con este formato:
   - `feat/<apartado>-<descripcion>` → algo nuevo (p. ej. `feat/etl-limpieza-nulos`)
   - `fix/<apartado>-<descripcion>` → arreglo (p. ej. `fix/sql-clave-municipio`)
   - `docs/<descripcion>` → solo documentación
3. Haz commits pequeños y con mensajes claros.
4. Abre un **pull request** hacia `main` y pide revisión al responsable de la carpeta.
5. Cuando esté aprobado, se fusiona y se borra la rama.

```bash
git checkout main
git pull
git checkout -b feat/etl-limpieza-nulos
# ... trabajas ...
git add .
git commit -m "etl: tratamiento de nulos en la tabla de accidentes"
git push -u origin feat/etl-limpieza-nulos
```

## Mensajes de commit

Formato: `<apartado>: <qué se ha hecho>` en minúscula y en presente.

Apartados: `fuentes`, `sql`, `etl`, `rdf`, `viz`, `docs`, `repo`.

Ejemplos:
- `sql: crea dimensión de municipio con código INE`
- `etl: integra datos de AEMET por estación y fecha`
- `rdf: añade mapeo de accidente a schema:Event`

## Acuerdos comunes

- **Clave del municipio:** código INE de 5 dígitos (`03001`…`03904`), como texto para no perder el cero inicial. Se usa igual en el almacén, en el ETL y en las tripletas RDF.
- **Fechas:** formato ISO `AAAA-MM-DD`, horas `HH:MM`.
- **Nombres de tablas y columnas:** `snake_case`, en castellano y sin tildes (`dim_municipio`, `fact_accidente`).
- **Codificación de archivos:** UTF-8.
- **Rutas en Pentaho:** relativas, usando `${Internal.Entry.Current.Directory}`, nunca rutas absolutas de tu ordenador.
- **Contraseñas:** solo en `.env`, que **no** se sube al repositorio.

## Tareas

Las tareas se gestionan con **Issues** usando las plantillas del repositorio. Asigna cada issue a su responsable y etiquétalo con su apartado.
