
"""Общие инструменты для работы с ONNX-моделями."""

import json
import os

import numpy as np
import onnxruntime as ort


MODEL_DIR = os.environ.get(
    "MODEL_DIR",
    os.path.join(os.path.dirname(os.path.abspath(__file__)), "models")
)

_cache = {}


def load(name):
    """Загружает ONNX-модель и её JSON-описание."""
    if name not in _cache:
        path = os.path.join(MODEL_DIR, f"{name}.onnx")

        if not os.path.exists(path):
            _cache[name] = None
        else:
            with open(
                os.path.join(MODEL_DIR, f"{name}.json"),
                encoding="utf-8"
            ) as file:
                meta = json.load(file)

            session = ort.InferenceSession(
                path,
                providers=["CPUExecutionProvider"]
            )

            _cache[name] = (session, meta)

    return _cache[name]


def matrix(series, features, window):
    """Преобразует временные ряды в матрицу признаков."""
    cols = []

    for feature in features:
        points = series.get(feature) or []
        by_min = {
            int(ts // 60): float(value)
            for ts, value in points
        }

        if not by_min:
            cols.append([0.0] * window)
            continue

        last = max(by_min)
        col = []
        prev = None

        for minute in range(last - window + 1, last + 1):
            value = by_min.get(minute, prev)
            col.append(0.0 if value is None else value)

            if value is not None:
                prev = value

        cols.append(col)

    return np.array(cols, dtype=np.float32).T


def normalize(x, meta):
    """Нормализует матрицу по параметрам модели."""
    mean = np.array(
        meta.get("mean", [0.0] * x.shape[-1]),
        dtype=np.float32
    )

    std = np.array(
        meta.get("std", [1.0] * x.shape[-1]),
        dtype=np.float32
    )

    return (
        (x - mean) / np.where(std == 0, 1, std),
        mean,
        std
    )


def run(session, x):
    """Запускает ONNX-модель."""
    input_name = session.get_inputs()[0].name

    return session.run(
        None,
        {input_name: x[np.newaxis, ...]}
    )[0][0]
