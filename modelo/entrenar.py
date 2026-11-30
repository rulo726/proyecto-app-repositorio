from pathlib import Path

import joblib
import pandas as pd
from sklearn.compose import ColumnTransformer
from sklearn.ensemble import RandomForestRegressor
from sklearn.metrics import mean_absolute_error
from sklearn.model_selection import train_test_split
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import OneHotEncoder, StandardScaler


ROOT = Path(__file__).resolve().parents[1]
CSV_PATH = ROOT / "datos" / "clinicas_dentales.csv"
MODEL_PATH = Path(__file__).resolve().parent / "modelo.joblib"

TARGET = "tiempo_traslado_real_min"
FEATURES = [
    "fecha",
    "latitud",
    "longitud",
    "tecnico",
    "tipo_reparacion",
    "duracion_min",
    "prioridad",
    "tiempo_traslado_estimado_min",
]

NUMERIC_FEATURES = [
    "latitud",
    "longitud",
    "duracion_min",
    "tiempo_traslado_estimado_min",
]
CATEGORICAL_FEATURES = [
    "fecha",
    "tecnico",
    "tipo_reparacion",
    "prioridad",
]


def build_pipeline() -> Pipeline:
    preprocessor = ColumnTransformer(
        transformers=[
            ("numeric", StandardScaler(), NUMERIC_FEATURES),
            (
                "categorical",
                OneHotEncoder(handle_unknown="ignore"),
                CATEGORICAL_FEATURES,
            ),
        ]
    )
    return Pipeline(
        steps=[
            ("preprocesado", preprocessor),
            (
                "modelo",
                RandomForestRegressor(
                    n_estimators=200,
                    random_state=42,
                    n_jobs=1,
                ),
            ),
        ]
    )


def main() -> None:
    data = pd.read_csv(CSV_PATH, parse_dates=["fecha"])
    X = data[FEATURES].copy()
    X["fecha"] = X["fecha"].dt.strftime("%Y-%m-%d")
    y = data[TARGET]

    X_train, X_test, y_train, y_test = train_test_split(
        X, y, test_size=0.2, random_state=42
    )

    pipeline = build_pipeline()
    pipeline.fit(X_train, y_train)

    predictions = pipeline.predict(X_test)
    model_mae = mean_absolute_error(y_test, predictions)
    baseline_value = y_train.mean()
    baseline_mae = mean_absolute_error(y_test, [baseline_value] * len(y_test))

    joblib.dump(pipeline, MODEL_PATH)

    print(f"Registros: {len(data)}")
    print(f"Entrenamiento: {len(X_train)}")
    print(f"Prueba: {len(X_test)}")
    print(f"MAE modelo: {model_mae:.2f} minutos")
    print(f"MAE media: {baseline_mae:.2f} minutos")
    print(f"Modelo guardado en: {MODEL_PATH}")


if __name__ == "__main__":
    main()
