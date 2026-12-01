"""API del modelo de tiempo de traslado."""

import json
from pathlib import Path

import joblib
import pandas as pd
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field

from pistas import FEATURES, TARGET, preparar

BASE_DIR = Path(__file__).resolve().parent
MODEL_PATH = BASE_DIR / "modelo.joblib"
METRICS_PATH = BASE_DIR / "metricas.json"

pipeline = joblib.load(MODEL_PATH)
with METRICS_PATH.open("r", encoding="utf-8") as fh:
    metricas = json.load(fh)

app = FastAPI(title="DentalRoute VRP - modelo", version="1.0.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["https://dental-route-vrp.vercel.app"],
    allow_origin_regex=r"^http://(localhost|127\.0\.0\.1)(:\d+)?$",
    allow_methods=["GET", "POST", "OPTIONS"],
    allow_headers=["*"],
)


class PredictionRequest(BaseModel):
    fecha: str
    latitud: float = Field(ge=-90, le=90)
    longitud: float = Field(ge=-180, le=180)
    tecnico: str
    tipo_reparacion: str
    duracion_min: float = Field(ge=0)
    prioridad: str
    tiempo_traslado_estimado_min: float = Field(ge=0)


@app.get("/health")
def health() -> dict[str, bool]:
    return {"ok": True}


@app.get("/info")
def info() -> dict[str, object]:
    return metricas


@app.post("/predict")
def predict(request: PredictionRequest) -> dict[str, float]:
    raw = pd.DataFrame([request.model_dump()])[FEATURES]
    row = preparar(raw)
    prediction = float(pipeline.predict(row)[0])
    return {TARGET: round(prediction, 2)}
