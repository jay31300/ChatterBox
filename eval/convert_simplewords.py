#!/usr/bin/env python3
"""Turn the MLX 8-bit SimpleWords v3 checkpoint into a GGUF. Needs numpy, torch, safetensors and llama.cpp.

The MLX weights are dequantised to 16-bit and re-quantised to Q8_0, as the model card advises for merging.
"""
import argparse
import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np
import torch
from safetensors import safe_open
from safetensors.torch import save_file


def dequantise(packed, scales, biases, bits):
    """MLX affine quantisation: little-endian packed values, one scale and bias per group along the last axis."""
    if bits != 8:
        sys.exit(f"only 8-bit MLX checkpoints are supported, not {bits}-bit")
    q = torch.from_numpy(packed.numpy().view(np.uint8).copy()).to(torch.float32)
    rows, groups = scales.shape
    q = q.reshape(rows, groups, -1)
    return (q * scales.float().unsqueeze(-1) + biases.float().unsqueeze(-1)).reshape(rows, -1)


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--mlx-dir", type=Path, required=True, help="the downloaded ReFyneLabs checkpoint")
    ap.add_argument("--base-config", type=Path, required=True, help="config.json of Qwen/Qwen3.5-2B")
    ap.add_argument("--llama-src", type=Path, required=True, help="llama.cpp source tree")
    ap.add_argument("--out", type=Path, required=True)
    args = ap.parse_args()

    bits = json.loads((args.mlx_dir / "config.json").read_text())["quantization"]["bits"]
    with safe_open(args.mlx_dir / "model.safetensors", framework="pt") as f:
        keys = set(f.keys())
        tensors = {}
        for key in sorted(keys):
            if not key.startswith("language_model.") or key.endswith((".scales", ".biases")):
                continue
            stem = key.removesuffix(".weight")
            value = f.get_tensor(key)
            if stem + ".scales" in keys:
                value = dequantise(value, f.get_tensor(stem + ".scales"), f.get_tensor(stem + ".biases"), bits)
            if key.endswith("conv1d.weight"):
                value = value.permute(0, 2, 1)  # MLX keeps (out, length, in); PyTorch wants (out, in, length).
            name = key.replace("language_model.model.", "model.language_model.", 1).replace("language_model.lm_head", "lm_head")
            tensors[name] = value.to(torch.bfloat16).contiguous()

    with tempfile.TemporaryDirectory(dir=args.out.parent) as tmp:
        hf = Path(tmp)
        save_file(tensors, hf / "model.safetensors", metadata={"format": "pt"})
        shutil.copy(args.base_config, hf / "config.json")
        for name in ("tokenizer.json", "tokenizer_config.json", "chat_template.jinja"):
            shutil.copy(args.mlx_dir / name, hf / name)
        subprocess.run([sys.executable, str(args.llama_src / "convert_hf_to_gguf.py"), str(hf),
                        "--outtype", "q8_0", "--outfile", str(args.out)], check=True)


if __name__ == "__main__":
    main()
