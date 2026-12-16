
"""Kezeкshi-llm: генерация объяснения причин серверных инцидентов."""

import json
import os
import time

import boto3

try:
    from .validation import clean, valid
except ImportError:
    from validation import clean, valid


MODEL_BUCKET = os.environ.get("MODEL_BUCKET", "")
MODEL_KEY = os.environ.get("MODEL_KEY", "")
MODEL_NAME = os.environ.get(
    "MODEL_NAME",
    MODEL_KEY.rsplit("/", 1)[-1]
)

MODEL_PATH = "/tmp/model.gguf"
MAX_TOKENS = 160
TEMPERATURE = 0.3

_llm = None


SYSTEM = {
    "ru": (
        "Ты дежурный инженер. По фактам об инциденте на сервере "
        "объясни вероятную причину простым языком, 2–3 коротких "
        "предложения, по-русски. Используй только факты ниже. "
        "Не придумывай чисел, сервисов и событий, которых нет "
        "в фактах. Не пиши шаги и советы, только причину. "
        "Без приветствий, списков и markdown."
    ),
    "en": (
        "You are an on-call engineer. From the facts about an "
        "incident on a server, explain the likely cause in plain "
        "English, using 2–3 short sentences. Use only the facts "
        "below. Do not invent numbers, services or events. "
        "Do not give steps or advice, only the cause. "
        "No greetings, lists or markdown."
    ),
}


def get_llm():
    """Загружает языковую модель при первом обращении."""
    global _llm

    if _llm is None:
        from llama_cpp import Llama

        if not os.path.exists(MODEL_PATH):
            if not MODEL_BUCKET or not MODEL_KEY:
                raise ValueError("Model S3 configuration is missing")

            start = time.time()

            boto3.client("s3").download_file(
                MODEL_BUCKET,
                MODEL_KEY,
                MODEL_PATH
            )

            print(
                f"Model downloaded in "
                f"{time.time() - start:.1f}s"
            )

        _llm = Llama(
            model_path=MODEL_PATH,
            n_ctx=2048,
            n_threads=os.cpu_count() or 2,
            verbose=False
        )

    return _llm


def build_prompt(facts, draft, lang):
    """Формирует запрос к модели на нужном языке."""
    facts_text = json.dumps(
        facts,
        ensure_ascii=False
    )

    if lang == "ru":
        return (
            f"Факты (JSON):\n{facts_text}\n\n"
            f"Черновик объяснения:\n{draft}\n\n"
            "Перепиши черновик лучше, сохранив смысл и числа."
        )

    return (
        f"Facts (JSON):\n{facts_text}\n\n"
        f"Draft explanation:\n{draft}\n\n"
        "Rewrite the draft better, keeping its meaning and numbers."
    )


def generate_text(llm, facts, draft, lang):
    """Генерирует и проверяет объяснение инцидента."""

    prompt = build_prompt(facts, draft, lang)

    response = llm.create_chat_completion(
        messages=[
            {
                "role": "system",
                "content": SYSTEM[lang]
            },
            {
                "role": "user",
                "content": prompt
            }
        ],
        max_tokens=MAX_TOKENS,
        temperature=TEMPERATURE,
        top_p=0.9
    )

    text = clean(
        response["choices"][0]["message"]["content"]
    )

    facts_text = json.dumps(
        facts,
        ensure_ascii=False
    )

    reason = valid(
        text,
        lang,
        facts_text + " " + draft
    )

    if reason:
        raise ValueError(
            f"Generated text rejected: {reason}"
        )

    return text


def handler(event, context=None):
    """Основная точка входа Lambda."""

    event = event or {}

    facts = event.get("facts") or {}
    draft = event.get("draft") or {}

    langs = [
        lang
        for lang in event.get("langs", ["ru", "en"])
        if lang in SYSTEM
    ]

    if not langs:
        return {
            "available": False,
            "error": "No supported languages requested"
        }

    if not MODEL_BUCKET or not MODEL_KEY:
        return {
            "available": False,
            "error": "model is not configured"
        }

    start = time.time()

    try:
        llm = get_llm()
    except Exception as error:
        print(f"ERROR loading model: {error!r}")

        return {
            "available": False,
            "error": str(error)
        }

    texts = {}
    rejected = {}

    for lang in langs:
        try:
            texts[lang] = generate_text(
                llm,
                facts,
                draft.get(lang, ""),
                lang
            )

        except Exception as error:
            rejected[lang] = str(error)

            print(
                f"Rejected {lang}: {error!r}"
            )

    return {
        "available": True,
        "model": MODEL_NAME,
        "texts": texts,
        "rejected": rejected,
        "seconds": round(time.time() - start, 1)
    }
