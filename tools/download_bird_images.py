#!/usr/bin/env python3
"""
Download one photo per species (from Wikipedia/Wikimedia Commons) into --out.
File name = class name used by the app (e.g. Rock_Dove.jpg, Tickells_Blue_Flycatcher.jpg).
Also writes species.json (common name + scientific name for the UI).

    python download_bird_images.py --species config/species_maharashtra.txt --out assets/birds
Re-running skips files that already exist (use --force to redo).  Needs: pip install requests

Adapted from Greatmax-07/Bird-Detection-using-Audio scripts/download_bird_images.py.
"""
import argparse
import json
import re
import time
from pathlib import Path
from urllib.parse import urlparse

import requests

UA = {"User-Agent": "PakshiApp/1.0 (student bird-image downloader; python-requests)"}
WP = "https://en.wikipedia.org/w/api.php"
BASE = dict(action="query", format="json", redirects=1, prop="pageimages|pageprops",
            piprop="name|thumbnail", pithumbsize=640, ppprop="disambiguation")


def slugify(name):
    return name.replace("'", "").strip().replace(" ", "_")


def load_entries(path):
    entries, seen = [], set()
    for line in Path(path).expanduser().read_text(encoding="utf-8").splitlines():
        line = line.split("#", 1)[0].strip()
        if not line:
            continue
        names = [n.strip() for n in line.split("|") if n.strip()]
        if names[0] not in seen:
            seen.add(names[0])
            entries.append(names)
    return entries


def get(url, **params):
    for attempt in range(4):
        try:
            r = requests.get(url, params=params or None, headers=UA, timeout=30)
            if r.status_code == 429:
                time.sleep(5 * (attempt + 1))
                continue
            r.raise_for_status()
            return r
        except requests.RequestException:
            if attempt == 3:
                raise
            time.sleep(2 * (attempt + 1))
    raise RuntimeError("rate limited (429) after retries: " + url)


def pick(pages):
    for p in sorted(pages.values(), key=lambda p: p.get("index", 0)):
        if "disambiguation" in p.get("pageprops", {}):
            continue
        if p.get("thumbnail") and p.get("pageimage"):
            return p
    return None


def find_image(names):
    for n in names:  # 1) page with exactly that title (follows redirects)
        pages = get(WP, titles=n, **BASE).json().get("query", {}).get("pages", {})
        p = pick(pages)
        if p:
            return p
    for n in names:  # 2) search "<name> bird"
        pages = get(WP, generator="search", gsrsearch=n + " bird", gsrlimit=3, **BASE).json().get("query", {}).get("pages", {})
        p = pick(pages)
        if p:
            return p
    return None


BINOMIAL = re.compile(r"\(([A-Z][a-z]+ [a-z][a-z-]+)\)")
WD = "https://www.wikidata.org/w/api.php"


def scientific_name(wikibase_item):
    """Latin binomial (e.g. 'Columba livia') from Wikidata property P225."""
    if not wikibase_item:
        return ""
    try:
        d = get(WD, action="wbgetentities", ids=wikibase_item, props="claims",
                format="json").json()
        claims = d.get("entities", {}).get(wikibase_item, {}).get("claims", {})
        for c in claims.get("P225", []):
            v = c.get("mainsnak", {}).get("datavalue", {}).get("value")
            if v:
                return v
    except requests.RequestException:
        pass
    return ""


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--species", default="config/species_maharashtra.txt",
                    help="path to species_maharashtra.txt")
    ap.add_argument("--out", default="assets/birds")
    ap.add_argument("--dry", action="store_true", help="only print the file names")
    ap.add_argument("--force", action="store_true")
    a = ap.parse_args()

    entries = load_entries(a.species)
    out = Path(a.out).expanduser()
    if a.dry:
        for names in entries:
            print(slugify(names[0]))
        print(f"{len(entries)} species")
        return
    out.mkdir(parents=True, exist_ok=True)
    species_path = out / "species.json"
    species = json.loads(species_path.read_text(encoding="utf-8")) if species_path.exists() else {}
    missing = []
    for i, names in enumerate(entries, 1):
        slug = slugify(names[0])
        have = list(out.glob(slug + ".*"))
        if have and not a.force:
            print(f"[{i}/{len(entries)}] skip   {slug}")
            continue
        try:
            p = find_image(names)
            if not p:
                raise RuntimeError("no image found")
            url = p["thumbnail"]["source"]
            ext = Path(urlparse(url).path).suffix.lower()
            ext = ".jpg" if ext in ("", ".jpeg") else ext
            (out / (slug + ext)).write_bytes(get(url).content)
            species[slug] = {
                "common": names[0],
                "scientific": scientific_name(p.get("pageprops", {}).get("wikibase_item", "")),
                "file": slug + ext,
            }
            print(f"[{i}/{len(entries)}] ok     {slug}")
        except Exception as e:
            missing.append(slug)
            print(f"[{i}/{len(entries)}] FAILED {slug}: {e}")
        species_path.write_text(json.dumps(species, indent=1, ensure_ascii=False), encoding="utf-8")
        time.sleep(0.3)
    print(f"\nDone. {len(entries) - len(missing)}/{len(entries)} images in {out}")
    if missing:
        print("No image for:", ", ".join(missing), "\n(add these by hand as <name>.jpg)")


if __name__ == "__main__":
    main()
