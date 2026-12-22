"""FoodLens AI service: takes a food photo, returns the top 3 dishes.

Run:  uvicorn main:app --host 0.0.0.0 --port 8001
Docs: http://localhost:8001/docs
"""
import io
import json
from pathlib import Path

import numpy as np
import tensorflow as tf
from fastapi import FastAPI, File, HTTPException, UploadFile
from PIL import Image, ImageOps

HERE = Path(__file__).parent
IMG_SIZE = 224
TOP_K = 3
MAX_BYTES = 10 * 1024 * 1024   # 10 MB
LOW_CONFIDENCE = 0.5           # below this, ask the user to confirm the dish

model = tf.keras.models.load_model(HERE / "foodlens_model.keras", compile=False)
class_names = json.loads((HERE / "class_names.json").read_text())
if model.output_shape[-1] != len(class_names):
    raise RuntimeError("class_names.json does not match the model")

app = FastAPI(title="FoodLens AI")


def prepare(data: bytes) -> np.ndarray:
    img = Image.open(io.BytesIO(data))
    img = ImageOps.exif_transpose(img).convert("RGB")   # fix phone photo rotation
    img = img.resize((IMG_SIZE, IMG_SIZE), Image.BILINEAR)
    # Keep 0-255 values: the model does its own scaling, so do NOT divide by 255
    return np.expand_dims(np.asarray(img, dtype=np.float32), 0)


@app.get("/health")
def health():
    return {"status": "ok", "classes": len(class_names)}


@app.post("/predict")
def predict(file: UploadFile = File(...)):
    data = file.file.read(MAX_BYTES + 1)
    if len(data) > MAX_BYTES:
        raise HTTPException(413, "Image is larger than 10 MB")
    try:
        x = prepare(data)
    except Exception:
        raise HTTPException(400, "The file is not a valid image")

    probs = model(x, training=False).numpy()[0]
    top = probs.argsort()[::-1][:TOP_K]
    predictions = [
        {
            "label": class_names[i],
            "name": class_names[i].replace("_", " ").title(),
            "confidence": round(float(probs[i]), 4),
        }
        for i in top
    ]
    return {
        "predictions": predictions,
        "low_confidence": predictions[0]["confidence"] < LOW_CONFIDENCE,
    }
