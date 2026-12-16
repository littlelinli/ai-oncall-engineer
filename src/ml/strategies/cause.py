
"""Стратегия определения вероятной причины проблемы."""

import numpy as np

try:
    from .base import MLStrategy
    from ..common import load, matrix, normalize, run
except ImportError:
    from strategies.base import MLStrategy
    from common import load, matrix, normalize, run


class CauseStrategy(MLStrategy):
    """Определяет наиболее вероятную причину проблемы."""

    def execute(self, series):
        m = load("cause")

        if not m:
            return {"available": False}

        session, meta = m

        x, _, _ = normalize(
            matrix(series, meta["features"], meta["window"]),
            meta
        )

        logits = run(session, x).astype(np.float64)

        if not meta.get("outputs_probabilities"):
            e = np.exp(logits - logits.max())
            logits = e / e.sum()

        k = int(np.argmax(logits))

        return {
            "available": True,
            "version": meta.get("version", "unknown"),
            "cause": meta["classes"][k],
            "probability": round(float(logits[k]), 3),
            "all": {
                c: round(float(p), 3)
                for c, p in zip(meta["classes"], logits)
            }
        }
