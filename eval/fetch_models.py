#!/usr/bin/env python3
"""Download the models at pinned revisions and check their SHA-256. Standard library only.

--source docker gets the three general-model files, byte for byte, from Docker Hub for networks
that allow huggingface.co but not its download hosts. The other models exist only on Hugging Face.
"""
import argparse
import hashlib
import json
import sys
import urllib.request
from pathlib import Path

# name: (repository, revision, [(file, sha256 or None)], folder, Docker repository)
MODELS = {
    "gemma-4-e2b-qat": ("unsloth/gemma-4-E2B-it-qat-GGUF", "66a399f68ddd113b06dff02fca9523e55465d11d",
        [("gemma-4-E2B-it-qat-UD-Q4_K_XL.gguf", "e531007218dfab990486a5de7676a6932d6ea8dea233d1f698d7c21cf8a16889")],
        "", "ai/gemma4"),
    "gemma-4-e2b-q4km": ("unsloth/gemma-4-E2B-it-GGUF", "0314792d7f1f7e229411f620751375812bb9faf2",
        [("gemma-4-E2B-it-Q4_K_M.gguf", "740185b21d22ceb83a11c3aa62ad5842ef32c70f6096d756bbee85a1e4ec34b8")],
        "", "ai/gemma4"),
    "qwen3.5-2b-q8": ("unsloth/Qwen3.5-2B-GGUF", "f6d5376be1edb4d416d56da11e5397a961aca8ae",
        [("Qwen3.5-2B-Q8_0.gguf", "1b04acba824817554f4ce23639bc8495ff70453b8fcb047900c731521021f2c1")],
        "", "ai/qwen3.5"),
    "spokenly-cleanup-1": ("spokenly/cleanup-1-gguf", "79936c95e5c0ea9162ae7a435e64cb3127020e36",
        [("cleanup-1-q8_0.gguf", "66509e0fe1578d2ac4b0773c79a6c83e8d6f218618dfe11e4532beacd999b6e8")],
        "", None),
    "simplewords-v3": ("ReFyneLabs/simplewords-dictation-cleanup-v3", "7947b1eceef757de8784ea1d664648cdd22bd8e8",
        [("model.safetensors", "dbe5a5cdc26d383eaf3f7a009d41a746ec2a99ed262095c1ab9146870090240c"),
         ("tokenizer.json", "87a7830d63fcf43bf241c3c5242e96e62dd3fdc29224ca26fed8ea333db72de4"),
         ("config.json", None), ("tokenizer_config.json", None), ("chat_template.jinja", None), ("system_v2.txt", None)],
        "simplewords-mlx", None),
    "qwen3.5-2b-config": ("Qwen/Qwen3.5-2B", "15852e8c16360a2fea060d615a32b45270f8a8fc",
        [("config.json", None)], "qwen3.5-2b-base", None),
}


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        while block := f.read(1 << 20):
            h.update(block)
    return h.hexdigest()


def save(request, path):
    part = path.with_name(path.name + ".part")
    with urllib.request.urlopen(request, timeout=120) as r, open(part, "wb") as f:
        while block := r.read(1 << 20):
            f.write(block)
    part.rename(path)


def docker_request(repo, digest):
    url = f"https://auth.docker.io/token?service=registry.docker.io&scope=repository:{repo}:pull"
    with urllib.request.urlopen(url, timeout=60) as r:
        token = json.load(r)["token"]
    request = urllib.request.Request(f"https://registry-1.docker.io/v2/{repo}/blobs/sha256:{digest}")
    # Not forwarded on the redirect to the storage host, which signs its own URLs.
    request.add_unredirected_header("Authorization", f"Bearer {token}")
    return request


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--models-dir", type=Path, required=True)
    ap.add_argument("--source", choices=["hf", "docker"], default="hf")
    ap.add_argument("names", nargs="*", help=f"any of: {', '.join(MODELS)} (default: all the source has)")
    args = ap.parse_args()
    names = args.names or [n for n, m in MODELS.items() if args.source == "hf" or m[4]]
    if unknown := [n for n in names if n not in MODELS]:
        ap.error(f"unknown model: {', '.join(unknown)}")
    failed = []
    for name in names:
        repo, revision, files, folder, docker = MODELS[name]
        for file, digest in files:
            path = args.models_dir / folder / file
            path.parent.mkdir(parents=True, exist_ok=True)
            try:
                if not path.exists():
                    if args.source == "docker" and not docker:
                        raise RuntimeError("not on Docker Hub")
                    save(docker_request(docker, digest) if args.source == "docker"
                         else f"https://huggingface.co/{repo}/resolve/{revision}/{file}", path)
                if digest and sha256(path) != digest:
                    raise RuntimeError("SHA-256 mismatch")
                print("ok", path)
            except (OSError, RuntimeError) as e:
                print("FAILED", name, file, e, file=sys.stderr)
                failed.append(name)
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
