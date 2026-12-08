import pandas as pd
import geopandas as gpd
import plotly.express as px


df_2023 = pd.read_csv(
    "data/processed/DGT_FILTRADO_ALICANTE_ACCIDENTES_2023.csv",
    sep=",",
    encoding="utf-8",
    dtype={"COD_MUNICIPIO": "string"}
)

df_2024 = pd.read_csv(
    "data/processed/DGT_FILTRADO_ALICANTE_ACCIDENTES_2024.csv",
    sep=",",
    encoding="utf-8",
    dtype={"COD_MUNICIPIO": "string"}
)

df = pd.concat([df_2023, df_2024], ignore_index=True)

# Normalizar los códigos municipales a cinco caracteres
df["COD_MUNICIPIO"] = (
    df["COD_MUNICIPIO"]
    .str.strip()
    .str.zfill(5)
)

# Excluir códigos sin municipio concreto (00000)
df = df[df["COD_MUNICIPIO"] != "00000"].copy()

accidentes_municipio = (
    df.groupby("COD_MUNICIPIO")["ID_ACCIDENTE"]
    .nunique()
    .reset_index(name="NUM_ACCIDENTES")
)

municipios = gpd.read_file(
    "data/geo/municipios_alicante.gpkg"
)

# Seleccionar únicamente la provincia de Alicante
municipios = municipios[
    municipios["CODNUT3"] == "ES521"
].copy()

# Obtener el código INE: últimos cinco caracteres de NATCODE
municipios["COD_MUNICIPIO"] = (
    municipios["NATCODE"]
    .astype(str)
    .str[-5:]
)

mapa = municipios.merge(
    accidentes_municipio,
    on="COD_MUNICIPIO",
    how="left"
)

# Los municipios sin accidentes registrados tendrán valor 0
mapa["NUM_ACCIDENTES"] = (
    mapa["NUM_ACCIDENTES"]
    .fillna(0)
    .astype(int)
)

# Convertir las geometrías a coordenadas geográficas
mapa = mapa.to_crs(epsg=4326)

geojson = mapa.__geo_interface__

fig = px.choropleth_map(
    mapa,
    geojson=geojson,
    locations="COD_MUNICIPIO",
    featureidkey="properties.COD_MUNICIPIO",
    color="NUM_ACCIDENTES",
    hover_name="NAMEUNIT",
    hover_data={
        "COD_MUNICIPIO": True,
        "NUM_ACCIDENTES": True
    },
    color_continuous_scale="YlOrRd",
    map_style="open-street-map",
    zoom=7,
    center={
        "lat": 38.35,
        "lon": -0.55
    },
    opacity=0.65,
    title="Distribución de accidentes de tráfico por municipio de Alicante (2023-2024)"
)

fig.update_layout(
    margin={"r": 0, "t": 50, "l": 0, "b": 0},
    coloraxis_colorbar_title="N.º accidentes"
)

fig.add_annotation(
    text="Fuente: DGT | CC BY 4.0 ign.es",
    xref="paper",
    yref="paper",
    x=1,
    y=-0.15,
    showarrow=False
)

fig.write_html("viz/visual2.html")
fig.write_image("viz/visual2.png")

fig.show()
