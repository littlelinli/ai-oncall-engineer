# Lambda module architecture

The repository contains two independent Lambda modules: `src/ml` and `src/llm`.
Their Docker build contexts are their respective directories.

## ML (`src/ml`)

`handler.py` is the Lambda entry point. It maps the `task` value to a registered
strategy (`forecast`, `cause`, or `anomaly`) and calls `execute(series)`. All
strategies implement the shared `MLStrategy` interface in `strategies/base.py`.
Shared ONNX model loading, time-series matrix construction, normalization, and
inference live in `common.py`.

Model files and JSON metadata are copied from `models/`. When a task's ONNX
model is absent, its strategy returns `{"available": false}` so the caller can
use its existing fallback. The `info` task reports each model version, using
`null` for missing models. The package imports support both `src.ml.handler`
from the repository root and Lambda's top-level `handler` import.

## LLM (`src/llm`)

`handler.py` loads the GGUF model from S3 on cold start, constructs prompts,
generates text, and assembles the API response. `validation.py` contains the
shared text cleanup and output checks: language ratio, length, numeric facts,
and Markdown markers. Invalid generated text is recorded under `rejected`;
valid text is returned under `texts`. The package imports support repository
package imports and Lambda's top-level handler import.

The LLM model remains external to the image and is downloaded to `/tmp` from
the configured S3 bucket and key.
