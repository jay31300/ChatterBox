#!/usr/bin/env python3
"""Show cases where the model was right but the app's output check threw the answer away, and serious
mistakes that the check let through.  Usage: lost.py raw/model.jsonl raw/final/model.jsonl"""
import json
import sys

import score

cases = {c["id"]: c for c in score.load_jsonl("eval/cases/public/cleanup.jsonl")}
raw, final = ({r["id"]: r["output"] for r in score.load_jsonl(p)} for p in sys.argv[1:3])
for cid, case in cases.items():
    if cid not in raw:
        continue
    before, after = score.score_case(case, raw[cid]), score.score_case(case, final[cid])
    if before["match"] and not after["match"]:
        print(f"GOOD ANSWER LOST {cid} ({case['split']})\n  said   {case['raw']}\n  model  {raw[cid]}\n  typed  {final[cid]}")
    if after["critical"]:
        print(f"SERIOUS {cid} ({case['split']}) {after['critical']}\n  said   {case['raw']}\n  typed  {final[cid]}")
