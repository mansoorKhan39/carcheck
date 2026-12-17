"""FastAPI wrapper. Run:  uvicorn src.app:app --reload --port 8000"""
import os
from typing import Optional

from fastapi import Depends, FastAPI, Header, HTTPException
from pydantic import BaseModel, Field

from .config import REF_YEAR
from .predictor import Predictor

app = FastAPI(title="CarCheck PK ML service", version="0.1.0")
_predictor = None


def get_predictor():
    global _predictor
    if _predictor is None:
        try:
            _predictor = Predictor()
        except FileNotFoundError:
            raise HTTPException(503, "MODELS_NOT_TRAINED")
    return _predictor


def check_key(x_ml_key: Optional[str] = Header(default=None)):
    """Optional shared secret so only our Node API can call this service."""
    expected = os.getenv("ML_API_KEY")
    if expected and x_ml_key != expected:
        raise HTTPException(401, "UNAUTHORIZED")


class Car(BaseModel):
    make: str = Field(min_length=1, max_length=40)
    model: str = Field(min_length=1, max_length=60)
    year: int = Field(ge=1990, le=REF_YEAR + 1)
    mileage: int = Field(ge=0, le=1_000_000)
    city: Optional[str] = "unknown"
    fuel: Optional[str] = "unknown"
    transmission: Optional[str] = "unknown"
    engine_cc: Optional[int] = Field(default=None, ge=600, le=6000)


class CarWithPrice(Car):
    price: int = Field(gt=0, le=100_000_000)


@app.get("/health")
def health():
    try:
        p = get_predictor()
        return {"status": "ok", "models_loaded": True, "trained_on": p.meta["training_date"]}
    except HTTPException:
        return {"status": "ok", "models_loaded": False}


@app.get("/metrics", dependencies=[Depends(check_key)])
def metrics(p: Predictor = Depends(get_predictor)):
    return p.meta


@app.post("/predict", dependencies=[Depends(check_key)])
def predict(car: Car, p: Predictor = Depends(get_predictor)):
    return p.predict(car.model_dump())


@app.post("/anomaly", dependencies=[Depends(check_key)])
def anomaly(car: CarWithPrice, p: Predictor = Depends(get_predictor)):
    return p.anomaly(car.model_dump())
