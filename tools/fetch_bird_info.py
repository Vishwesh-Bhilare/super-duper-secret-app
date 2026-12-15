#!/usr/bin/env python3
"""Download a short description for every species from Wikipedia.

Run from the project root (same place you ran download_bird_images.py):
    python3 tools/fetch_bird_info.py

Reads  assets/birds/species.json   (slug -> common, scientific, file)
Writes assets/birds/info.json      (slug -> extract, url)

Text is from Wikipedia and is CC BY-SA 4.0, so the app shows a credit for it.
Safe to re-run: species that already have text are skipped.
"""
import json
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SPECIES = ROOT / "assets" / "birds" / "species.json"
OUT = ROOT / "assets" / "birds" / "info.json"
API = "https://en.wikipedia.org/api/rest_v1/page/summary/"
HEADERS = {"User-Agent": "BirdVoice/1.0 (personal learning project)"}


def fetch(title):
    url = API + urllib.parse.quote(title.replace(" ", "_"), safe="")
    for attempt in range(3):
        try:
            req = urllib.request.Request(url, headers=HEADERS)
            with urllib.request.urlopen(req, timeout=20) as r:
                return json.load(r)
        except urllib.error.HTTPError as e:
            if e.code == 404:
                return None
            if e.code == 429:
                time.sleep(3 * (attempt + 1))
                continue
            return None
        except Exception:
            time.sleep(2)
    return None


def trim(text, limit=420):
    text = " ".join(text.split())
    if len(text) <= limit:
        return text
    cut = text[:limit]
    end = max(cut.rfind(". "), cut.rfind("! "), cut.rfind("? "))
    return cut[: end + 1] if end > 120 else cut.rstrip() + "…"


def main():
    if not SPECIES.exists():
        sys.exit(f"Missing {SPECIES}. Run tools/download_bird_images.py first.")
    species = json.loads(SPECIES.read_text())
    info = json.loads(OUT.read_text()) if OUT.exists() else {}
    missing = []

    for slug, meta in species.items():
        if info.get(slug, {}).get("extract"):
            continue
        names = [meta.get("scientific"), meta.get("common"), slug.replace("_", " ")]
        data = None
        for name in filter(None, names):
            data = fetch(name)
            time.sleep(0.4)
            if data and data.get("type") == "standard" and data.get("extract"):
                break
            data = None
        if not data:
            missing.append(slug)
            print(f"  no text  {slug}")
            continue
        info[slug] = {
            "extract": trim(data["extract"]),
            "url": data.get("content_urls", {}).get("desktop", {}).get("page", ""),
        }
        print(f"  ok       {slug}")

    OUT.write_text(json.dumps(info, indent=2, ensure_ascii=False))
    print(f"\nSaved {len(info)} descriptions to {OUT}")
    if missing:
        print(f"{len(missing)} without text (the app shows 'coming soon'): {', '.join(missing)}")


if __name__ == "__main__":
    main()
