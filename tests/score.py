"""Сводка оценок двух проверяющих по CSV из run_quality.py.

Проверяющие заполняют колонки reviewer1 и reviewer2 оценками 0, 1 или 2 (см. tests/README.md)
и сохраняют файл как CSV. Затем:
  python3 tests/score.py tests/results/quality-XXXX.csv
Печатает сводку и пишет рядом quality-XXXX-summary.md (таблицы для главы 8 и приложения).
"""
import csv
import sys
from collections import defaultdict


def read(path):
    raw = open(path, encoding="utf-8-sig").read()
    dialect = csv.Sniffer().sniff(raw.splitlines()[0], delimiters=";,\t")
    return list(csv.DictReader(raw.splitlines(), dialect=dialect))


def score(v):
    v = (v or "").strip().replace(",", ".")
    if v in ("0", "1", "2", "0.0", "1.0", "2.0"):
        return int(float(v))
    return None


def kappa(a, b):
    """Каппа Коэна: согласие проверяющих с поправкой на случайное (1 = полное, 0 = как случайно)."""
    n = len(a)
    po = sum(x == y for x, y in zip(a, b)) / n
    pe = sum((a.count(k) / n) * (b.count(k) / n) for k in (0, 1, 2))
    return 1.0 if pe == 1 else (po - pe) / (1 - pe)


def main(path):
    rows = read(path)
    scored = [(r, score(r.get("reviewer1")), score(r.get("reviewer2"))) for r in rows]
    scored = [(r, a, b) for r, a, b in scored if a is not None and b is not None]
    if not scored:
        sys.exit("Нет строк с оценками 0/1/2 в обеих колонках reviewer1 и reviewer2")
    n = len(scored)
    r1 = [a for _, a, _ in scored]
    r2 = [b for _, _, b in scored]
    mean = [(a + b) / 2 for a, b in zip(r1, r2)]
    strict = sum(a == 2 and b == 2 for a, b in zip(r1, r2))
    correct = sum(m >= 1.5 for m in mean)
    acceptable = sum(a >= 1 and b >= 1 for a, b in zip(r1, r2))
    zero = sum(a == 0 or b == 0 for a, b in zip(r1, r2))
    agree = sum(a == b for a, b in zip(r1, r2))
    cause = sum(r.get("cause_match") == "1" for r, _, _ in scored)
    llm = sum(r.get("text_source") == "llm" for r, _, _ in scored)

    by_type = defaultdict(list)
    for (r, a, b) in scored:
        by_type[r["alarm"]].append((a + b) / 2)

    lines = [
        f"# Оценка объяснений: {path}",
        "",
        "| Показатель | Значение |",
        "|---|---|",
        f"| Оценено ответов | {n} |",
        f"| Средняя оценка (0–2): проверяющий 1 / 2 / оба | {sum(r1) / n:.2f} / {sum(r2) / n:.2f} / {sum(mean) / n:.2f} |",
        f"| **Верные ответы** (средняя оценка ≥ 1,5) | **{correct} из {n} ({correct / n:.0%})** |",
        f"| Оба поставили 2 | {strict} из {n} ({strict / n:.0%}) |",
        f"| Приемлемые (оба ≥ 1) | {acceptable} из {n} ({acceptable / n:.0%}) |",
        f"| Хотя бы один поставил 0 | {zero} из {n} ({zero / n:.0%}) |",
        f"| Код причины совпал с правильным (автоматически) | {cause} из {n} ({cause / n:.0%}) |",
        f"| Текст написала LLM (остальное шаблон) | {llm} из {n} ({llm / n:.0%}) |",
        f"| Совпадение оценок проверяющих | {agree} из {n} ({agree / n:.0%}), каппа Коэна {kappa(r1, r2):.2f} |",
        "",
        "| Тип аларма | Ответов | Средняя оценка |",
        "|---|---|---|",
    ]
    for t, ms in sorted(by_type.items()):
        lines.append(f"| {t} | {len(ms)} | {sum(ms) / len(ms):.2f} |")
    lines += ["", "| ID | Аларм | Правильная причина | Получено | Оценки | Комментарий |", "|---|---|---|---|---|---|"]
    for r, a, b in scored:
        lines.append(f"| {r['id']} | {r['alarm']} | {r['expected_cause']} | {r['got_cause']} | {a} / {b} | "
                     f"{(r.get('comment') or '').replace('|', '/')} |")

    out = path.rsplit(".", 1)[0] + "-summary.md"
    open(out, "w", encoding="utf-8").write("\n".join(lines) + "\n")
    print("\n".join(lines[:15]))
    print(f"\nПолная сводка: {out}")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
