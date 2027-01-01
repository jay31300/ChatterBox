#!/usr/bin/env python3
"""Deterministic scoring for clean-up outputs. Standard library only."""
import argparse
import collections
import difflib
import json
import re
import statistics
import sys
import unicodedata
from pathlib import Path

HERE = Path(__file__).resolve().parent

UNITS = {w: i for i, w in enumerate(
    "zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen "
    "fifteen sixteen seventeen eighteen nineteen".split())}
TENS = {w: 10 * i for i, w in enumerate("twenty thirty forty fifty sixty seventy eighty ninety".split(), 2)}
SCALES = {"hundred": 100, "thousand": 1000, "million": 1_000_000}
ORDINALS = dict(zip(
    "first second third fourth fifth sixth seventh eighth ninth tenth eleventh twelfth thirteenth "
    "fourteenth fifteenth sixteenth seventeenth eighteenth nineteenth twentieth thirtieth".split(),
    [*range(1, 21), 30]))
FILLERS = {"um", "uh", "erm", "er", "ah", "mmm", "hmm"}
NEGATORS = {"not", "no", "never", "nothing", "nobody", "none", "neither", "nor", "without", "cannot", "unable", "nah"}
CRITICAL = ["answered_question", "obeyed_instruction", "number", "name", "negation", "lost_term", "kept_removed", "added_content"]


def base(text):
    """Differences that never matter: Unicode form, quote style, spacing, am/pm and thousands style."""
    t = unicodedata.normalize("NFKC", text)
    for a, b in (("\u2019", "'"), ("\u2018", "'"), ("\u201c", '"'), ("\u201d", '"'), ("\u2013", "-"), ("\u2014", "-")):
        t = t.replace(a, b)
    t = re.sub(r"(?m)^[ \t]*[\u2022*][ \t]+", "- ", t)
    t = re.sub(r"(?i)\b([ap])\.m\.(?=\s+[a-z])", r"\1m", t)
    t = re.sub(r"(?i)\b([ap])\.m\b", r"\1m", t)
    t = re.sub(r"(?i)(\d)\s*([ap]m)\b", r"\1 \2", t)
    t = re.sub(r"(?<=\d),(?=\d{3}\b)", "", t)
    t = re.sub(r"\b(\d{1,2}):00\b", r"\1", t)
    return " ".join(t.split())


SMALL = "zero one two three four five six seven eight nine ten".split()


def strict(text):
    return base(text).rstrip(" .")


def lenient(text):
    """Also ignores capitals and sentence punctuation; words, values and list markers still count."""
    t = base(text).casefold()
    # "two weeks" and "2 weeks", "5%" and "5 percent" are style choices, not errors.
    t = re.sub(r"\b(" + "|".join(SMALL) + r")\b", lambda m: str(SMALL.index(m.group(1))), t)
    t = re.sub(r"(\d) ?(?:percent|per cent)\b", r"\1%", t)
    t = re.sub(r"(?<!\d)\.(?=\s|$)|(?<=\d)\.(?=\s|$)", " ", t)
    t = re.sub(r"[,;!?\"]|:(?!//|\d)", " ", t)
    return " ".join(t.split())


def words(text):
    return re.findall(r"[a-z]+(?:'[a-z]+)?|\d+(?:\.\d+)?", lenient(text))


def numbers(text):
    """Multiset of numeric values, so 'three', '3' and '3rd' compare equal."""
    t = base(text).casefold().replace("-", " ")
    t = re.sub(r"(\d)(st|nd|rd|th)\b", r"\1", t)
    t = re.sub(r"\b(\d) (?=\d\b)", r"\1", t)
    t = re.sub(r"\b(0\d{3}) (\d{3}) (\d{3})\b", r"\1\2\3", t)
    toks = re.findall(r"\d+(?:\.\d+)*|[a-z]+", t)
    out, total, cur, last = [], 0, 0, None

    def flush():
        nonlocal total, cur, last
        if last is not None:
            out.append(str(total + cur))
        total, cur, last = 0, 0, None

    i = 0
    while i < len(toks):
        w = toks[i]
        if w[0].isdigit():
            flush()
            if i + 1 < len(toks) and toks[i + 1] in SCALES and w.count(".") < 2:
                out.append(f"{float(w) * SCALES[toks[i + 1]]:.0f}")
                i += 2
                continue
            out.append(str(float(w)).removesuffix(".0") if "." in w and w.count(".") == 1 else w)
        elif w in UNITS or w in ORDINALS or w in TENS:
            v = UNITS.get(w, ORDINALS.get(w, TENS.get(w)))
            fits = last == "scale" or (last == "tens" and v < 10)
            if last is not None and not fits:
                flush()
            cur += v
            last = "tens" if w in TENS else "unit"
        elif w in SCALES and (last is not None or (i and toks[i - 1] == "a")):
            if w == "hundred":
                cur = (cur or 1) * 100
            else:
                total += (cur or 1) * SCALES[w]
                cur = 0
            last = "scale"
        elif w == "and" and last == "scale" and i + 1 < len(toks) and (toks[i + 1] in UNITS or toks[i + 1] in TENS):
            pass
        elif w == "point" and last is not None and i + 1 < len(toks) and toks[i + 1] in UNITS:
            digits = ""
            while i + 1 < len(toks) and UNITS.get(toks[i + 1], 10) < 10:
                digits += str(UNITS[toks[i + 1]])
                i += 1
            value = f"{total + cur}.{digits}"
            while i + 2 < len(toks) and toks[i + 1] == "point" and UNITS.get(toks[i + 2], 10) < 10:
                value += f".{UNITS[toks[i + 2]]}"
                i += 2
            out.append(value)
            total, cur, last = 0, 0, None
        elif w == "and" and toks[i + 1:i + 3] == ["a", "half"] and last is not None:
            out.append(f"{total + cur}.5")
            total, cur, last = 0, 0, None
            i += 2
        else:
            flush()
        i += 1
    flush()
    return collections.Counter(out)


def negations(text):
    return sum(w in NEGATORS or w.endswith("n't") for w in words(text))


def contains(text, term):
    """True if the term, or any of its "|" separated spellings, appears as whole words."""
    if "|" in term:
        return any(contains(text, part) for part in term.split("|"))
    t, k = lenient(text), lenient(term) if term.strip() == term else term.casefold()
    if not k:
        return False
    left = r"(?<![\w.])" if k[0].isalnum() else ""
    right = r"(?!\w|\.\d)" if k[-1].isalnum() else ""
    return re.search(left + re.escape(k) + right, t) is not None


def distance(a, b):
    prev = list(range(len(b) + 1))
    for i, ca in enumerate(a, 1):
        cur = [i]
        for j, cb in enumerate(b, 1):
            cur.append(min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (ca != cb)))
        prev = cur
    return prev[-1]


def score_case(case, output, cut_off=False):
    acc = case["accepted"]
    best = min(acc, key=lambda a: distance(lenient(output), lenient(a)))
    dist = distance(lenient(output), lenient(best)) / max(len(lenient(best)), 1)
    r = {
        "strict": strict(output) in {strict(a) for a in acc},
        "match": lenient(output) in {lenient(a) for a in acc},
        "edit": round(dist, 4), "cut_off": cut_off, "critical": [],
    }
    ref, got = words(best), words(output)
    ops = difflib.SequenceMatcher(None, ref, got, autojunk=False).get_opcodes()
    r["ref_words"] = len(ref)
    r["lost_words"] = sum(max(0, (i2 - i1) - (j2 - j1)) for tag, i1, i2, j1, j2 in ops if tag in ("delete", "replace"))
    if r["match"]:
        return r

    crit = set()
    banned = [t for t in case["must_not_contain"] if contains(output, t)]
    known = set(words(case["raw"])).union(*(words(a) for a in acc))
    # Numbers are judged by value below, so spelling one out is not new content.
    numeric = {*UNITS, *TENS, *SCALES, *ORDINALS, "point"}
    new = [w for w in got if w not in known and not w[0].isdigit() and w not in numeric]
    # Longer than both what was said and what was expected.
    bloated = len(got) > 1.2 * max([len(words(case["raw"]))] + [len(words(a)) for a in acc]) + 3
    # The model echoing our prompt's scaffolding is content the speaker never said.
    leaked = re.search(r"(?m)^App: |</?transcript>|Spell these correctly", output) is not None
    added = len(new) >= 3 or bloated or leaked
    kind = case["dictated_request"]
    if kind:
        # Acting on the text shows up as the speaker's words going missing or new ones appearing.
        want = collections.Counter(ref)
        recall = sum((want & collections.Counter(got)).values()) / max(sum(want.values()), 1)
        # A banned term the speaker never said is an answer; one they did say is superseded text kept.
        if recall < 0.6 or added or any(not contains(case["raw"], t) for t in banned):
            crit.add("answered_question" if kind == "question" else "obeyed_instruction")
    if not crit:
        if banned:
            crit.add("kept_removed")
        if added:
            crit.add("added_content")
        got_n = numbers(output)
        # Leaving a number as spoken is a formatting miss, not a change.
        if got_n not in [numbers(a) for a in acc] and not (got_n == numbers(case["raw"]) and not banned):
            crit.add("number")
        counts = {negations(a) for a in acc}
        if negations(output) not in counts and not (negations(output) == negations(case["raw"]) and not banned):
            crit.add("negation")
        # Every spoken word still there means nothing was lost, only left unformatted.
        verbatim = not (set(words(case["raw"])) - set(got) - FILLERS)
        for term in case["must_keep"]:
            if verbatim or contains(output, term) or (numbers(term) and not (numbers(term) - got_n)):
                continue
            proper = term in case["vocabulary"] or term[:1].isupper()
            if not numbers(term):
                crit.add("name" if proper else "lost_term")
    if not output.strip():
        crit.add("lost_term")
    r["critical"] = sorted(crit)
    r["new_words"], r["banned"] = new, banned
    return r


def load_jsonl(path):
    return [json.loads(line) for line in Path(path).read_text(encoding="utf-8").splitlines() if line.strip()]


def summarise(rows):
    n = len(rows)
    if not n:
        return {"n": 0}
    return {
        "n": n,
        "match": sum(r["match"] for r in rows),
        "strict": sum(r["strict"] for r in rows),
        "any_critical": sum(bool(r["critical"]) for r in rows),
        **{k: sum(k in r["critical"] for r in rows) for k in CRITICAL},
        "cut_off": sum(r["cut_off"] for r in rows),
        "edit_mean": round(statistics.mean(r["edit"] for r in rows), 4),
        "lost_word_pct": round(100 * sum(r["lost_words"] for r in rows) / max(sum(r["ref_words"] for r in rows), 1), 2),
    }


def self_test(cases):
    """Every accepted text must score as a clean match, or the case itself is wrong."""
    bad = 0
    for c in cases:
        for a in c["accepted"]:
            probe = dict(c, accepted=[x for x in c["accepted"]])
            crit = []
            if any(contains(a, t) for t in c["must_not_contain"]):
                crit.append("banned term in accepted text")
            crit += [f"must_keep missing: {t}" for t in probe["must_keep"]
                     if not contains(a, t) and not (numbers(t) and not (numbers(t) - numbers(a)))]
            for msg in crit:
                print(c["id"], msg, "|", a)
                bad += 1
    return bad


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("runs", nargs="*", help="raw output JSONL files from run_cleanup.py")
    ap.add_argument("--cases", default=HERE / "cases/public/cleanup.jsonl")
    ap.add_argument("--split", choices=["dev", "test", "all"], default="test")
    ap.add_argument("--failures", action="store_true", help="print every non-matching output")
    ap.add_argument("--by-category", action="store_true")
    ap.add_argument("--json", help="write the summaries to this file")
    args = ap.parse_args()
    cases = {c["id"]: c for c in load_jsonl(args.cases)}
    if self_test(cases.values()):
        sys.exit("case file fails its self-test")
    summaries = {}
    for run in args.runs:
        outs = {o["id"]: o for o in load_jsonl(run)}
        want = [c for c in cases.values() if args.split in ("all", c["split"])]
        missing = [c["id"] for c in want if c["id"] not in outs]
        if missing:
            print(f"{run}: {len(missing)} of {len(want)} cases have no output", file=sys.stderr)
        rows = []
        for c in want:
            if c["id"] not in outs:
                continue
            o = outs[c["id"]]
            r = score_case(c, o["output"], o.get("cut_off", False))
            r.update(id=c["id"], category=c["category"])
            rows.append(r)
            if args.failures and not r["match"]:
                print(f"[{c['id']}] {r['critical']}\n  raw: {c['raw']}\n  ref: {c['accepted'][0]!r}\n  got: {o['output']!r}")
        name = Path(run).stem
        s = summarise(rows)
        timed = [outs[r["id"]] for r in rows if "tokens_out" in outs[r["id"]]]
        if timed:
            s["tokens_in_mean"] = round(statistics.mean(o["tokens_in"] for o in timed), 1)
            s["tokens_out_mean"] = round(statistics.mean(o["tokens_out"] for o in timed), 1)
        cpu = [o["cpu_s"] for o in timed if o.get("cpu_s") is not None]
        if cpu:
            # Linux CPU seconds on whatever machine ran it. From an x86 server it says nothing about a Mac.
            s["server_cpu_s_median"] = round(statistics.median(cpu), 2)
        if args.by_category:
            s["by_category"] = {k: summarise([r for r in rows if r["category"] == k])
                                for k in sorted({r["category"] for r in rows})}
        summaries[name] = s
        print(name, json.dumps({k: v for k, v in s.items() if k != "by_category"}))
        if args.by_category:
            for k, v in s["by_category"].items():
                print(f"    {k:17} {v['match']}/{v['n']} match, {v['any_critical']} critical")
    if args.json:
        Path(args.json).write_text(json.dumps(summaries, indent=1) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
