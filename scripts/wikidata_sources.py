"""Turn corpus-src/themes.tsv into .tdsl sources (scripts/build-wikidata-corpus.sh).

wikidata_sources.py THEMES.tsv OUT_DIR   write OUT_DIR/<name>.tdsl when absent
wikidata_sources.py --missing QIDS IR    print the QIDs that produced no bar
"""

import json
import re
import subprocess
import sys
import urllib.parse
from pathlib import Path


def tdsl(*args):
    result = subprocess.run(["tdsl", *args], capture_output=True, text=True)
    if result.returncode != 0:
        sys.exit(f"wikidata_sources: tdsl {' '.join(args)} failed\n{result.stderr}")
    return result.stdout


def resolve(title):
    url = "https://ja.wikipedia.org/wiki/" + urllib.parse.quote(title.replace(" ", "_"))
    match = re.search(r"Resolved QID: (Q\d+)", tdsl("resolve", url))
    if not match:
        sys.exit(f"wikidata_sources: no QID for {title}")
    return match.group(1)


def officeholders(title, names, qids):
    out = [f'timeline "{title}" {{', f'  title "{title}";', "  unit year;"]
    out += ["  range 1800..2030;", "  calendar proleptic_gregorian;", "}", ""]
    for index, (name, qid) in enumerate(zip(names, qids)):
        out.append(f'lane "{name}" as {qid.lower()} {{ kind person; order {index + 1}0; }}')
    out += ["", "import wikidata as wd {"]
    out += [f"  entity {qid} as {qid.lower()};" for qid in qids]
    out += ["  policy merge_by_source;", "}"]
    for qid in qids:
        key = qid.lower()
        out += [
            "",
            f"map wd.{key} to span {{",
            f"  lane {key};",
            "  expand claim(P39);",
            "  start claim(P39).qualifier(P580).year;",
            "  end claim(P39).qualifier(P582).year ?? claim(P570).year;",
            "  label label@ja ?? label@en;",
            "}",
        ]
    return "\n".join(out) + "\n"


def write_sources(themes, out_dir):
    for line in Path(themes).read_text(encoding="utf-8").splitlines():
        name, kind, title, articles = line.split("\t")
        target = Path(out_dir) / f"{name}.tdsl"
        if target.exists():
            continue
        names = articles.split(",")
        qids = [resolve(article) for article in names]
        if kind == "scaffold":
            text = tdsl(
                "scaffold", "wikidata", "--qids", ",".join(qids),
                "--timeline", title, "--lane-mode", "single",
            )
        else:
            text = officeholders(title, names, qids)
        target.write_text(text, encoding="utf-8")
        print(f"wikidata_sources: wrote {target}", file=sys.stderr)


def missing(qids, ir):
    items = json.loads(Path(ir).read_text(encoding="utf-8"))["items"]
    bars = json.dumps([i for i in items if i["type"] != "event"])
    used = set(re.findall(r"Q\d+", bars))
    print(" ".join(q for q in qids.split(",") if q not in used))


if __name__ == "__main__":
    if sys.argv[1] == "--missing":
        missing(sys.argv[2], sys.argv[3])
    else:
        write_sources(sys.argv[1], sys.argv[2])
