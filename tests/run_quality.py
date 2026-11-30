"""Оценка объяснений Kezekshi на 30 тестовых инцидентах (tests/scenarios.json).

Каждый сценарий проходит тот же путь, что и настоящий аларм:
  1. правила explain.py (код анализатора) определяют причину и пишут черновик;
  2. Lambda kezekshi-llm переписывает причину (как rewrite_with_llm в анализаторе).
Результат: CSV для двух проверяющих (колонки reviewer1, reviewer2 пустые) и сводка в консоли.

Запуск в AWS CloudShell из корня репозитория:
  python3 tests/run_quality.py                      # правила + LLM, 30 вызовов
  python3 tests/run_quality.py --repeat 2           # 60 вызовов LLM (для p50/p95 на 50+)
  python3 tests/run_quality.py --no-llm             # только правила, без AWS
  python3 tests/run_quality.py --ml kezekshi-ml     # причина от нейросети, если модель загружена
"""
import argparse
import csv
import json
import math
import os
import statistics
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "..", "src", "lambda", "incident_processor"))

MINUTES = 180  # анализатор берёт ряды за 3 часа


def make_series(spec, now_ts):
    """{"base", "now", "now_min", "trend", "noise"} -> [(ts, value)] поминутно за 3 часа."""
    base = spec.get("base", 0)
    trend = spec.get("trend", 0)  # прирост в час
    now, now_min = spec.get("now"), spec.get("now_min", 0)
    noise = spec.get("noise", base * 0.03)
    pts = []
    for i in range(MINUTES):
        ts = now_ts - (MINUTES - 1 - i) * 60
        v = base + trend * (i - MINUTES + 1) / 60 + noise * math.sin(i * 1.7)
        if now is not None and i >= MINUTES - now_min:
            v = now
        pts.append((ts, max(v, 0)))
    if trend and now is None:  # ряд с трендом заканчивается на base (текущее значение)
        pts[-1] = (pts[-1][0], base)
    return pts


def percentile(values, p):
    if not values:
        return None
    s = sorted(values)
    k = (len(s) - 1) * p / 100
    f, c = math.floor(k), math.ceil(k)
    return s[f] if f == c else s[f] + (s[c] - s[f]) * (k - f)


def stats_from_series(series):
    """Копия stats_from_series из анализатора: сводка «сейчас» для LLM."""
    def last(k, nd=1):
        pts = series.get(k) or []
        return round(pts[-1][1], nd) if pts else None
    errors = [v for _, v in (series.get("errors") or [])[-10:]]
    return {
        "errors_per_min": max(errors) if errors else 0,
        "cpu": last("cpu"), "mem": last("mem"), "disk": last("disk"),
        "latency_ms": last("latency", 0), "auth_per_min": last("auth", 0),
    }


def build(sc, now_ts):
    import explain
    series = {k: make_series(v, now_ts) for k, v in sc["series"].items()}
    logs = [dict(x, level="ERROR", status=500) for x in sc.get("logs", [])]
    alarm_name = f"ai-oncall-engineer-srv-test{sc['id'].lower()}-{sc['alarm']}"
    analysis = explain.explain(alarm_name, float(sc["value"]), sc["threshold"], series, logs, now_ts)
    facts = {
        "server": sc["server"],
        "alarm": analysis.get("alarm_type"),
        "title": analysis.get("title"),
        "value": sc["value"],
        "threshold": sc["threshold"],
        "metrics_now": stats_from_series(series),
        "requests_vs_usual": analysis.get("load_ratio"),
        "cause_code": analysis.get("cause_code"),
        "log_messages": [x["msg"] for x in logs[:3] if x.get("msg")],
    }
    return analysis, facts


def call_llm(fn, facts, analysis, langs):
    import boto3
    from botocore.config import Config
    client = boto3.client("lambda", config=Config(read_timeout=150, connect_timeout=5, retries={"max_attempts": 0}))
    payload = {"facts": facts, "langs": langs,
               "draft": {"ru": analysis["root_cause"], "en": analysis["root_cause_en"]}}
    t0 = time.perf_counter()
    try:
        resp = client.invoke(FunctionName=fn, Payload=json.dumps(payload, ensure_ascii=False, default=str).encode())
        out = json.loads(resp["Payload"].read())
    except Exception as e:
        out = {"available": False, "error": repr(e)}
    out["client_seconds"] = round(time.perf_counter() - t0, 2)
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--llm", default="kezekshi-llm", help="имя Lambda с LLM")
    ap.add_argument("--no-llm", action="store_true", help="только правила, без вызова LLM")
    ap.add_argument("--ml", default="", help="имя Lambda kezekshi-ml для причины от нейросети")
    ap.add_argument("--repeat", type=int, default=1, help="сколько раз прогнать все сценарии")
    ap.add_argument("--concurrency", type=int, default=3, help="параллельных вызовов LLM")
    ap.add_argument("--langs", default="ru", help="языки ответа LLM: ru или ru,en")
    ap.add_argument("--out", default=os.path.join(HERE, "results"))
    args = ap.parse_args()

    if args.ml:
        os.environ["ML_FUNCTION"] = args.ml
    else:
        os.environ.pop("ML_FUNCTION", None)
    scenarios = json.load(open(os.path.join(HERE, "scenarios.json"), encoding="utf-8"))["scenarios"]
    now_ts = time.time()
    langs = [x for x in args.langs.split(",") if x in ("ru", "en")]

    jobs = []
    for r in range(args.repeat):
        for sc in scenarios:
            analysis, facts = build(sc, now_ts)
            jobs.append((r + 1, sc, analysis, facts))

    results = [None] * len(jobs)

    def work(i):
        run, sc, analysis, facts = jobs[i]
        llm = {} if args.no_llm else call_llm(args.llm, facts, analysis, langs)
        results[i] = (run, sc, analysis, facts, llm)
        txt = (llm.get("texts") or {}).get("ru")
        print(f"{sc['id']} run {run}: {analysis['cause_code']:<18} "
              f"{'LLM ' + str(llm.get('client_seconds')) + ' s' if txt else ('шаблон' if args.no_llm else 'LLM отказ: ' + str(llm.get('rejected') or llm.get('error')))}",
              flush=True)

    t_start = time.perf_counter()
    with ThreadPoolExecutor(max_workers=1 if args.no_llm else args.concurrency) as ex:
        list(ex.map(work, range(len(jobs))))
    total = time.perf_counter() - t_start

    os.makedirs(args.out, exist_ok=True)
    stamp = datetime.now(timezone.utc).strftime("%Y%m%d-%H%M")
    path = os.path.join(args.out, f"quality-{stamp}.csv")
    with open(path, "w", newline="", encoding="utf-8-sig") as f:
        w = csv.writer(f, delimiter=";")
        w.writerow(["id", "run", "alarm", "server", "truth", "expected_cause", "got_cause", "cause_match",
                    "cause_source", "template_ru", "llm_ru", "final_ru", "steps_ru", "text_source",
                    "llm_seconds", "llm_server_seconds", "llm_rejected", "reviewer1", "reviewer2", "comment"])
        for run, sc, a, facts, llm in results:
            llm_ru = (llm.get("texts") or {}).get("ru", "")
            w.writerow([sc["id"], run, sc["alarm"], sc["server"], sc["truth"], sc["expected_cause"],
                        a["cause_code"], int(a["cause_code"] == sc["expected_cause"]), a.get("cause_source"),
                        a["root_cause"], llm_ru, llm_ru or a["root_cause"],
                        " | ".join(a["recommendation_steps"]), "llm" if llm_ru else "template",
                        llm.get("client_seconds", ""), llm.get("seconds", ""),
                        json.dumps(llm.get("rejected") or llm.get("error") or "", ensure_ascii=False),
                        "", "", ""])

    first = [x for x in results if x[0] == 1]
    match = sum(a["cause_code"] == sc["expected_cause"] for _, sc, a, _, _ in first)
    print()
    print(f"Сценариев: {len(first)}, прогонов: {args.repeat}, всего вызовов: {len(results)}, {total:.0f} с")
    print(f"Код причины совпал с правильным: {match} из {len(first)} ({match / len(first):.0%})")
    for _, sc, a, _, _ in first:
        if a["cause_code"] != sc["expected_cause"]:
            print(f"  {sc['id']}: ожидалось {sc['expected_cause']}, получено {a['cause_code']}")
    if not args.no_llm:
        secs = [llm["client_seconds"] for *_, llm in results if llm.get("client_seconds") is not None]
        ok = [llm for *_, llm in results if (llm.get("texts") or {}).get("ru")]
        print(f"LLM ответила текстом: {len(ok)} из {len(results)} ({len(ok) / len(results):.0%}), "
              f"остальное: шаблон (отказ проверки или ошибка)")
        print(f"Время вызова LLM (клиент, {len(secs)} вызовов, параллельно {args.concurrency}): "
              f"p50 {percentile(secs, 50):.1f} с, p95 {percentile(secs, 95):.1f} с, "
              f"min {min(secs):.1f} с, max {max(secs):.1f} с, среднее {statistics.mean(secs):.1f} с")
    print(f"\nCSV для проверяющих: {path}")


if __name__ == "__main__":
    main()
