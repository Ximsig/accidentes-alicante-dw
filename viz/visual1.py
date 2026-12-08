import pandas as pd
import plotly.express as px

# Cargar los archivos CSV
df_2023 = pd.read_csv(
    "data/processed/DGT_FILTRADO_ALICANTE_ACCIDENTES_2023.csv",
    sep=",",
    encoding="utf-8"
)

df_2024 = pd.read_csv(
    "data/processed/DGT_FILTRADO_ALICANTE_ACCIDENTES_2024.csv",
    sep=",",
    encoding="utf-8"
)

# Unir los dos años
df = pd.concat([df_2023, df_2024], ignore_index=True)

# Contar accidentes por año y mes
accidentes_mes = (
    df.groupby(["ANYO", "MES"])["ID_ACCIDENTE"]
      .nunique()
      .reset_index(name="NUM_ACCIDENTES")
)

# Crear gráfico
fig = px.line(
    accidentes_mes,
    x="MES",
    y="NUM_ACCIDENTES",
    color="ANYO",
    markers=True,
    title="Evolución mensual de los accidentes en Alicante (2023-2024)",
    labels={
        "MES": "Mes",
        "NUM_ACCIDENTES": "Número de accidentes",
        "ANYO": "Año"
    }
)

# Mostrar los nombres de los meses
fig.update_layout(
    xaxis=dict(
        tickmode="array",
        tickvals=list(range(1, 13)),
        ticktext=[
            "Enero", "Febrero", "Marzo", "Abril",
            "Mayo", "Junio", "Julio", "Agosto",
            "Septiembre", "Octubre", "Noviembre", "Diciembre"
        ]
    )
)

fig.add_annotation(
    text="Fuente: DGT",
    xref="paper",
    yref="paper",
    x=1,
    y=-0.15,
    showarrow=False
)

fig.write_html("viz/visual1.html")
fig.write_image("viz/visual1.png")

fig.show()
