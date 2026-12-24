#!/usr/bin/env python3
"""Turns Core's symbol graph into docs/site/dev/api.js, the data behind the developer docs' API reference.

Run scripts/build-docs.sh rather than this: it dumps the symbol graph first. Every public declaration in Core is
listed with its doc comment, grouped by the file it's in, members in source order.
"""
import json
import sys
from pathlib import Path

graph_path, out_path = Path(sys.argv[1]), Path(sys.argv[2])
graph = json.loads(graph_path.read_text())

# What each Core file is about, in the order the reference shows them.
FILES = [
    ("Days.swift", "Days, earning and streaks", "Local days, which trips earn them, and how long a streak is."),
    ("Schedule.swift", "Clock times and schedules", "Weekdays, times of day and when a regular trip runs."),
    ("HandTrip.swift", "Trips started by hand", "When a trip from Go out ends."),
    ("TripEvent.swift", "The trip log", "The append-only events and the trip runs derived from them."),
    ("EventLog.swift", "The log on disk", "One JSON file per event, safe for several processes to write."),
    ("TripRun.swift", "Starting and ending runs", "The pure decisions the app and the monitor share."),
    ("UnlockSecret.swift", "Getting back in early", "Unlock rules, tag and code tokens, and which ones end a trip."),
    ("Stamps.swift", "Stamps", "Stamp records, catch-up stamps and how a stamp looks."),
    ("Morning.swift", "The morning notice", "When the 8:00 AM \"stamped yesterday\" notice fires."),
    ("PassportCalendar.swift", "The passport calendar", "Which months the passport shows, laid out in weeks."),
    ("Places.swift", "Places", "The catalog, each user's order, and which place a day brings."),
    ("Travelers.swift", "Travelers", "Penny, Walt and Dot, and who goes out on a trip."),
    ("Seeded.swift", "Seeded randomness", "Stable random numbers, so looks and picks never change."),
    ("LetterPrompt.swift", "Letter prompts", "What an on-device model is asked to write."),
    ("LetterMaker.swift", "Making letters", "Asking a model, tidying and checking, with retries."),
    ("LetterCheck.swift", "Checking letters", "The rules a generated letter must pass."),
    ("GoalText.swift", "Goals in sentences", "How a typed goal reads mid-sentence."),
    ("SVGPath.swift", "SVG paths", "Reads the designs' path data so drawings ship as they are."),
]

# Members that every Codable, Hashable or Comparable type has. Shown only if documented.
ROUTINE = {"hash(into:)", "hashValue", "encode(to:)", "init(from:)"}
# Conformances the compiler adds to nearly everything. They'd only be noise.
COMPILER_ONLY = {"SendableMetatype", "Copyable", "Escapable", "BitwiseCopyable"}
KIND_ORDER = ["case", "typealias", "type.property", "init", "property", "type.method", "method", "subscript"]

symbols = {s["identifier"]["precise"]: s for s in graph["symbols"]}
parent_of, conforms = {}, {}
for r in graph["relationships"]:
    if r["kind"] == "memberOf":
        parent_of[r["source"]] = r["target"]
    elif r["kind"] == "conformsTo" and r["source"] in symbols:
        target = symbols.get(r["target"])
        name = target["names"]["title"] if target else r.get("targetFallback", "").split(".")[-1]
        if name and name not in COMPILER_ONLY:
            conforms.setdefault(r["source"], set()).add(name)

def kind(s):
    return s["kind"]["identifier"].removeprefix("swift.")

def is_type(s):
    return kind(s) in ("struct", "enum", "class", "protocol", "actor")

def doc(s):
    return "\n".join(line["text"] for line in s.get("docComment", {}).get("lines", [])).strip()

def decl(s):
    return "".join(f["spelling"] for f in s.get("declarationFragments", [])).strip()

def where(s):
    loc = s.get("location") or {}
    uri = loc.get("uri", "")
    path = uri.split("/Core/Sources/Core/")[-1] if "/Core/Sources/Core/" in uri else ""
    return path, loc.get("position", {}).get("line", 0) + 1

def kind_rank(s):
    k = kind(s).replace("enum.case", "case")
    return KIND_ORDER.index(k) if k in KIND_ORDER else len(KIND_ORDER)

types = {pid: s for pid, s in symbols.items() if is_type(s)}
members = {}
for pid, s in symbols.items():
    if is_type(s) or kind(s) == "func.op":
        continue
    if s["names"]["title"] in ROUTINE and not doc(s):
        continue
    parent = parent_of.get(pid)
    if parent in types:
        members.setdefault(parent, []).append(s)

groups = {f: {"file": f, "title": t, "about": a, "types": []} for f, t, a in FILES}
for pid, s in sorted(types.items(), key=lambda kv: (where(kv[1])[0], where(kv[1])[1])):
    path, line = where(s)
    entry = {
        "name": ".".join(s["pathComponents"]),
        "kind": kind(s),
        "decl": decl(s),
        "doc": doc(s),
        "conforms": sorted(conforms.get(pid, [])),
        "line": line,
        "members": [
            {"name": m["names"]["title"], "kind": kind(m), "decl": decl(m), "doc": doc(m)}
            for m in sorted(members.get(pid, []), key=lambda m: (kind_rank(m), where(m)[1], m["names"]["title"]))
        ],
    }
    groups.setdefault(path, {"file": path, "title": path, "about": "", "types": []})["types"].append(entry)

ordered = [groups[f] for f, _, _ in FILES if groups[f]["types"]] + [g for f, g in groups.items() if f not in dict((x[0], 1) for x in FILES) and g["types"]]
count = sum(1 + len(t["members"]) for g in ordered for t in g["types"])
out_path.write_text("// Made by scripts/build-docs.sh from Core's symbol graph. Don't edit by hand.\nwindow.API = "
                    + json.dumps({"symbols": count, "groups": ordered}, ensure_ascii=False, indent=0) + ";\n")
print(f"{count} declarations in {sum(len(g['types']) for g in ordered)} types -> {out_path}")
