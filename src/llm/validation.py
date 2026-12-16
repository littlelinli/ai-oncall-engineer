
import re


NUM = re.compile(r"\d+(?:[.,]\d+)?")


def numbers(text):
    """Extract numeric values from text."""
    out = set()

    for n in NUM.findall(text or ""):
        v = float(n.replace(",", "."))
        out.add(round(v, 1))
        out.add(float(round(v)))

    return out


def valid(text, lang, facts_text):
    """Validate generated text against basic requirements."""

    if not text or len(text) < 20:
        return "empty"

    if len(text) > 600:
        return "too long"

    letters = [c for c in text if c.isalpha()]

    cyr = sum(
        1 for c in letters
        if "а" <= c.lower() <= "я" or c.lower() == "ё"
    )

    share = cyr / max(len(letters), 1)

    if lang == "ru" and share < 0.6:
        return "not russian"

    if lang == "en" and share > 0.05:
        return "not english"

    allowed = numbers(facts_text)
    extra = [
        n for n in numbers(text)
        if n not in allowed
    ]

    if extra:
        return f"invented numbers {sorted(extra)[:5]}"

    if any(m in text for m in ("```", "**", "##")):
        return "markdown"

    return None


def clean(text):
    """Clean generated text."""

    text = (text or "").strip().strip('"').strip("'")

    text = re.sub(
        r"^(Вероятная причина|Причина|Likely cause|Cause)\s*:\s*",
        "",
        text,
        flags=re.I
    )

    return re.sub(r"\s+", " ", text)
