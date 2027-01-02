#!/usr/bin/env bash
# MODELS="a b" limits it to some of them.
# Fetch, run and score every candidate. Models and builds go in $WORK, never in the repository.
set -euo pipefail
eval_dir="$(cd "$(dirname "$0")" && pwd)"
WORK="${WORK:-$HOME/mockingjay-bakeoff}"
SOURCE="${SOURCE:-hf}"          # docker = general models only
THREADS="${THREADS:-3}"
OUT="${OUT:-$WORK/out}"
LLAMA_COMMIT=2836c22f36f803f83b7bf6804f52f3d8ace96562

if [ ! -x "$WORK/llama/build/bin/llama-server" ]; then
  git clone --filter=blob:none https://github.com/ggml-org/llama.cpp "$WORK/llama/src"
  git -C "$WORK/llama/src" checkout -q "$LLAMA_COMMIT"
  cmake -S "$WORK/llama/src" -B "$WORK/llama/build" -DCMAKE_BUILD_TYPE=Release \
    -DLLAMA_CURL=OFF -DLLAMA_OPENSSL=OFF -DLLAMA_BUILD_TESTS=OFF -DLLAMA_BUILD_UI=OFF
  cmake --build "$WORK/llama/build" -j "$THREADS" --target llama-server
fi

models="gemma-4-e2b-qat gemma-4-e2b-q4km qwen3.5-2b-q8"
[ "$SOURCE" = hf ] && models="$models spokenly-cleanup-1 simplewords-v3"
models="${MODELS:-$models}"
fetch="$models"
case " $models " in *" simplewords-v3 "*) fetch="$fetch qwen3.5-2b-config" ;; esac
# shellcheck disable=SC2086
python3 "$eval_dir/fetch_models.py" --models-dir "$WORK/models" --source "$SOURCE" $fetch

case " $models " in *" simplewords-v3 "*)
  if [ ! -f "$WORK/models/simplewords-v3-q8_0.gguf" ]; then
    python3 -m venv "$WORK/venv"
    "$WORK/venv/bin/pip" install -q numpy torch safetensors transformers sentencepiece protobuf gguf
    "$WORK/venv/bin/python" "$eval_dir/convert_simplewords.py" --mlx-dir "$WORK/models/simplewords-mlx" \
      --base-config "$WORK/models/qwen3.5-2b-base/config.json" --llama-src "$WORK/llama/src" \
      --out "$WORK/models/simplewords-v3-q8_0.gguf"
  fi ;;
esac

python3 "$eval_dir/run_cleanup.py" --model rules --out "$OUT/rules.jsonl"
for m in $models; do
  python3 "$eval_dir/run_cleanup.py" --model "$m" --models-dir "$WORK/models" \
    --llama-server "$WORK/llama/build/bin/llama-server" --threads "$THREADS" --out "$OUT/$m.jsonl"
done
python3 "$eval_dir/score.py" "$OUT"/*.jsonl --split test --by-category --json "$OUT/scores-test.json"
