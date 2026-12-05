"""HTTP endpoints for image recognition and treatment lookup."""

import logging
import os
from io import BytesIO
from pathlib import Path
from typing import Annotated

from fastapi import FastAPI, HTTPException, UploadFile
from fastapi.exceptions import RequestValidationError
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from fastapi.staticfiles import StaticFiles
from PIL import Image, UnidentifiedImageError
from pydantic import BaseModel, Field, StringConstraints, model_validator

from .inference import predict_top_three
from .treatments import TreatmentDatabaseError, lookup_treatments

app = FastAPI(title="JHB Strawberry Disease API")
logger = logging.getLogger(__name__)

# Optional: browsers on another origin (a dev server, a phone build) may call the API.
# Set CORS_ALLOW_ORIGINS to a comma-separated list of origins. Unset (the default) allows none.
_cors_origins = [o.strip() for o in os.environ.get("CORS_ALLOW_ORIGINS", "").split(",") if o.strip()]
if _cors_origins:
    app.add_middleware(CORSMiddleware, allow_origins=_cors_origins, allow_methods=["POST"], allow_headers=["*"])
MAX_UPLOAD_BYTES = 10 * 1024 * 1024
MAX_IMAGE_PIXELS = 25_000_000


@app.exception_handler(RequestValidationError)
async def invalid_request(_request, exc: RequestValidationError):
    return JSONResponse(status_code=422, content={"detail": [
        {"loc": error["loc"], "msg": error["msg"], "type": error["type"]}
        for error in exc.errors()
    ]})


class Prediction(BaseModel):
    model_label: Annotated[str, StringConstraints(strip_whitespace=True, min_length=1, max_length=100)]
    probability: Annotated[float, Field(strict=True, ge=0, le=1, allow_inf_nan=False)]


class TreatmentRequest(BaseModel):
    predictions: Annotated[list[Prediction], Field(min_length=1, max_length=15)]

    @model_validator(mode="after")
    def validate_unique_labels(self):
        if len({prediction.model_label for prediction in self.predictions}) != len(self.predictions):
            raise ValueError("Each model_label must appear only once.")
        return self


def _treatment_response(predictions):
    ranked = sorted(predictions, key=lambda prediction: -prediction.probability)[:3]
    try:
        results = lookup_treatments(ranked)
    except TreatmentDatabaseError as exc:
        raise HTTPException(status_code=503, detail=str(exc)) from exc
    return {"predictions": results, "treatment_use": "reference_only"}


@app.post("/api/treatment/multi")
def get_treatments(body: TreatmentRequest):
    return _treatment_response(body.predictions)


@app.post("/api/predict")
def predict_image(file: UploadFile):
    data = file.file.read(MAX_UPLOAD_BYTES + 1)
    if len(data) > MAX_UPLOAD_BYTES:
        raise HTTPException(status_code=413, detail="Image must be at most 10 MiB.")
    try:
        with Image.open(BytesIO(data)) as uploaded:
            if uploaded.width * uploaded.height > MAX_IMAGE_PIXELS:
                raise HTTPException(status_code=413, detail="Image exceeds 25 megapixels.")
            image = uploaded.convert("RGB")
    except Image.DecompressionBombError as exc:
        raise HTTPException(status_code=413, detail="Image exceeds the pixel limit.") from exc
    except (UnidentifiedImageError, OSError, ValueError) as exc:
        raise HTTPException(status_code=422, detail="Upload a readable image.") from exc

    try:
        with image:
            predictions = [Prediction.model_validate(item) for item in predict_top_three(image)]
    except Exception as exc:
        logger.exception("Strawberry image inference failed")
        raise HTTPException(status_code=503, detail="Image inference failed.") from exc
    return {
        **_treatment_response(predictions),
        "image_suitability_status": "not_evaluated",
        "prediction_use": "research_only",
    }


# The Flutter web app (app/, built with `flutter build web`) is served from the same origin as the API, so the
# browser needs no CORS and no API address. Mounted last so every /api route and /docs take priority.
_WEB_DIR = Path(__file__).resolve().parents[1] / "app" / "build" / "web"
if _WEB_DIR.is_dir():
    app.mount("/", StaticFiles(directory=_WEB_DIR, html=True), name="web")
