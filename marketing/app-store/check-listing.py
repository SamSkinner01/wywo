#!/usr/bin/env python3
"""Checks listing.md's fields against App Store Connect's limits.

Usage: python3 marketing/app-store/check-listing.py
Limits from Apple's App Store Connect Help ("App information" and "Platform version information"), read 2026-12-29.
"""
import pathlib
import re
import sys

LIMITS = {
    # Field: (limit, unit)
    "Name": (30, "characters"),
    "Subtitle": (30, "characters"),
    "Promotional text": (170, "characters"),
    "Description": (4000, "characters"),
    "Keywords": (100, "bytes"),
    "What's New in This Version": (4000, "characters"),
}

text = (pathlib.Path(__file__).parent / "listing.md").read_text(encoding="utf-8")
sections = re.split(r"^## ", text, flags=re.M)[1:]
fields = {}
for section in sections:
    title, _, body = section.partition("\n")
    block = re.search(r"```text\n(.*?)\n```", body, flags=re.S)
    if block:
        fields[title.strip()] = block.group(1)

failed = False
for field, (limit, unit) in LIMITS.items():
    value = fields.get(field)
    if value is None:
        print(f"MISSING  {field}")
        failed = True
        continue
    size = len(value.encode("utf-8")) if unit == "bytes" else len(value)
    ok = size <= limit
    failed |= not ok
    print(f"{'ok' if ok else 'TOO LONG':8} {field}: {size} of {limit} {unit}")

keywords = fields.get("Keywords", "").split(",")
short = [k for k in keywords if len(k.strip()) <= 2]
if short:
    print(f"TOO SHORT keywords (Apple wants more than two characters): {short}")
    failed = True
name_words = set(re.findall(r"[a-z]+", fields.get("Name", "").lower()))
repeated = [k for k in keywords if k.strip().lower() in name_words]
if repeated:
    print(f"REPEATS THE NAME (wasted bytes): {repeated}")
    failed = True

sys.exit(1 if failed else 0)
