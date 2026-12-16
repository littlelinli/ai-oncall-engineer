"""Lambda entry point for the Kezekshi ML strategies."""

try:  # Repository import: src.ml.handler
    from .common import load
    from .strategies import AnomalyStrategy, CauseStrategy, ForecastStrategy
except ImportError:  # Lambda imports handler from LAMBDA_TASK_ROOT
    from common import load
    from strategies import AnomalyStrategy, CauseStrategy, ForecastStrategy


STRATEGIES = {
    "forecast": ForecastStrategy(),
    "cause": CauseStrategy(),
    "anomaly": AnomalyStrategy(),
}


def handler(event, context=None):
    event = event or {}
    task = event.get("task")
    series = event.get("series") or {}

    if task == "info":
        models = {}
        for name in ("forecast", "cause", "anomaly"):
            model = load(name)
            models[name] = model[1].get("version", "unknown") if model else None
        return {"available": True, "models": models}

    strategy = STRATEGIES.get(task)
    if strategy is None:
        return {"available": False, "error": f"unknown task {task!r}"}

    try:
        return strategy.execute(series)
    except Exception as e:
        print(f"ERROR {task}: {e!r}")
        return {"available": False, "error": str(e)}
