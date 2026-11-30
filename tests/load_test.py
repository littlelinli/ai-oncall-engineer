"""Нагрузочный тест HTTP: N запросов с заданной параллельностью, p50/p95/p99 времени ответа.

Только стандартная библиотека Python, работает в AWS CloudShell без установки.
Примеры (из папки terraform, чтобы взять адреса из terraform output):
  # публичное API инцидентов (Lambda Function URL + DynamoDB)
  python3 ../tests/load_test.py --name api --url "$(terraform output -raw api_url)" -n 100 -c 10
  # приём данных агента с неверным ключом (API Gateway + Lambda ingest + DynamoDB), ожидаем 401
  python3 ../tests/load_test.py --name ingest-401 --url "$(terraform output -raw ingest_url)" \
      --method POST --data '{"cpu": 1}' --header "X-Kezekshi-Key: wrong" -n 100 -c 10
  # проверка throttling: 300 запросов в 60 потоков, часть должна получить 429
  python3 ../tests/load_test.py --name throttle --url "$(terraform output -raw ingest_url)" \
      --method POST --data '{}' --header "X-Kezekshi-Key: wrong" -n 300 -c 60
Сырые замеры пишутся в tests/results/load-<name>-<время>.csv.
"""
import argparse
import csv
import math
import os
import statistics
import time
import urllib.error
import urllib.request
from collections import Counter
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone

HERE = os.path.dirname(os.path.abspath(__file__))


def percentile(values, p):
    s = sorted(values)
    k = (len(s) - 1) * p / 100
    f, c = math.floor(k), math.ceil(k)
    return s[f] if f == c else s[f] + (s[c] - s[f]) * (k - f)


def one(args, i):
    data = args.data.encode() if args.data is not None else None
    req = urllib.request.Request(args.url, data=data, method=args.method)
    req.add_header("User-Agent", "kezekshi-load-test")
    if data is not None:
        req.add_header("Content-Type", "application/json")
    for h in args.header:
        k, v = h.split(":", 1)
        req.add_header(k.strip(), v.strip())
    t0 = time.perf_counter()
    try:
        with urllib.request.urlopen(req, timeout=args.timeout) as r:
            r.read()
            status = r.status
    except urllib.error.HTTPError as e:
        e.read()
        status = e.code
    except Exception as e:
        status = type(e).__name__
    return i, status, (time.perf_counter() - t0) * 1000


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--url", required=True)
    ap.add_argument("--name", default="test", help="имя теста для файла результатов")
    ap.add_argument("--method", default="GET")
    ap.add_argument("--data", default=None, help="тело запроса (JSON)")
    ap.add_argument("--header", action="append", default=[], help='"Имя: значение", можно несколько')
    ap.add_argument("-n", type=int, default=100, help="число запросов (для p95 нужно 50 и больше)")
    ap.add_argument("-c", type=int, default=10, help="параллельных запросов")
    ap.add_argument("--warmup", type=int, default=3, help="запросов прогрева (не учитываются)")
    ap.add_argument("--timeout", type=float, default=30)
    args = ap.parse_args()

    for i in range(args.warmup):
        one(args, -1)
    t_start = time.perf_counter()
    with ThreadPoolExecutor(max_workers=args.c) as ex:
        res = list(ex.map(lambda i: one(args, i), range(args.n)))
    wall = time.perf_counter() - t_start

    ms = [m for _, _, m in res]
    codes = Counter(s for _, s, _ in res)
    os.makedirs(os.path.join(HERE, "results"), exist_ok=True)
    stamp = datetime.now(timezone.utc).strftime("%Y%m%d-%H%M%S")
    path = os.path.join(HERE, "results", f"load-{args.name}-{stamp}.csv")
    with open(path, "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["request", "status", "ms"])
        w.writerows(sorted(res))

    print(f"Тест: {args.name}  {args.method} {args.url}")
    print(f"Инструмент: tests/load_test.py (Python {'.'.join(map(str, __import__('sys').version_info[:3]))}, "
          f"urllib + ThreadPoolExecutor), прогрев {args.warmup} запроса не учитывается")
    print(f"Запросов: {args.n}, параллельно: {args.c}, за {wall:.1f} с ({args.n / wall:.1f} запросов/с)")
    print(f"Коды ответа: {dict(sorted(codes.items(), key=str))}")
    print(f"Время ответа, мс: p50 {percentile(ms, 50):.0f}  p95 {percentile(ms, 95):.0f}  "
          f"p99 {percentile(ms, 99):.0f}  min {min(ms):.0f}  max {max(ms):.0f}  среднее {statistics.mean(ms):.0f}")
    print(f"Сырые замеры: {path}")


if __name__ == "__main__":
    main()
