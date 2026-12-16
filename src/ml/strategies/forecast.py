
"""Стратегия прогнозирования временных рядов."""

try:
    from .base import MLStrategy
    from ..common import load, matrix, normalize, run
except ImportError:
    from strategies.base import MLStrategy
    from common import load, matrix, normalize, run


class ForecastStrategy(MLStrategy):
    """Выполняет прогнозирование с помощью ONNX-модели."""

    def execute(self, series):
        m = load("forecast")

        if not m:
            return {"available": False}

        session, meta = m
        feats, horizons = meta["features"], meta["horizons"]

        x, mean, std = normalize(
            matrix(series, feats, meta["window"]),
            meta
        )

        y = run(session, x) * std + mean

        out = {}

        for j, f in enumerate(feats):
            hi = 100.0 if f in ("cpu", "mem", "disk") else None
            vals = {}

            for i, h in enumerate(horizons):
                v = max(0.0, float(y[i][j]))
                vals[f"f{h}"] = round(min(v, hi) if hi else v, 2)

            out[f] = vals

        return {
            "available": True,
            "version": meta.get("version", "unknown"),
            "forecast": out
        }

