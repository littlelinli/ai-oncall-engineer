
"""Стратегия обнаружения аномалий во временных рядах."""

import math
import numpy as np

try:
    from .base import MLStrategy
    from ..common import load, matrix, normalize, run
except ImportError:
    from strategies.base import MLStrategy
    from common import load, matrix, normalize, run


class AnomalyStrategy(MLStrategy):
    """Обнаруживает аномалии с помощью ONNX-модели."""

    def execute(self, series):
        m = load("anomaly")

        if not m:
            return {"available": False}

        session, meta = m

        x, _, _ = normalize(
            matrix(series, meta["features"], meta["window"]),
            meta
        )

        recon = run(session, x)
        score = float(np.mean((recon - x) ** 2))
        thr = float(meta.get("threshold", math.inf))

        return {
            "available": True,
            "version": meta.get("version", "unknown"),
            "anomaly_score": round(score, 4),
            "is_anomaly": score > thr,
            "threshold": thr
        }
