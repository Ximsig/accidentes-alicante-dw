# Scripts SQL del almacén de datos

Los scripts se numeran en el orden en que hay que ejecutarlos:

| Script | Qué hace |
|---|---|
| `01_crear_esquema.sql` | Crea la base de datos / esquema |
| `02_dimensiones.sql` | Crea las tablas de dimensiones |
| `03_hechos.sql` | Crea la tabla de hechos |
| `04_restricciones.sql` | Claves foráneas, índices y restricciones |
| `05_validacion.sql` | Consultas para comprobar la carga (recuentos, nulos, integridad) |
| `06_consultas_casos_uso.sql` | Una consulta por caso de uso (CU01–CU05) |

## Ejecución

```bash
psql -h localhost -U postgres -d accidentes_alicante -f sql/01_crear_esquema.sql
# ... y así con el resto en orden
```

## Convenciones

- Tablas: `dim_<nombre>` y `fact_<nombre>`, en `snake_case`.
- Claves subrogadas: `id_<dimension>` (entero autoincremental).
- Municipio: guardar también el código INE (`codigo_ine CHAR(5)`) para poder enlazar con Wikidata y el RDF.
- Cada script debe poder ejecutarse varias veces sin fallar (`DROP ... IF EXISTS` / `CREATE ... IF NOT EXISTS`).
