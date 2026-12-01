"""Extract factual ranking fields; match only unique names within a source city.

Dev dependency: pdfplumber. Usage: python scripts/build_fraser_rankings.py report.pdf
The publisher PDF is downloaded separately and is not bundled with this project.
"""
import csv
import hashlib
import re
import sys
import unicodedata
from pathlib import Path

import pdfplumber

ROOT = Path(__file__).resolve().parents[1]
SOURCE = "https://www.compareschoolrankings.org/pdf/ontario-secondary-school-rankings-2025.pdf"


def normalise(value):
    value = unicodedata.normalize("NFKD", value.lower())
    value = "".join(c for c in value if not unicodedata.combining(c))
    value = re.sub(r"\bsaint(?:e)?\b", "st", value)
    value = re.sub(r"[^a-z0-9]+", " ", value)
    stop = {"school", "secondary", "high", "collegiate", "institute", "catholic",
            "ecole", "secondaire", "catholique", "publique", "public", "ss", "ci",
            "academy", "college", "esc", "es", "sr", "for",
            "of", "the", "de", "du", "des", "la", "le", "l", "s"}
    return " ".join(w for w in value.split() if w not in stop)


def extract(path):
    rows = []
    with pdfplumber.open(path) as pdf:
        for page_i in range(11, 19):
            words = pdf.pages[page_i].extract_words()
            for offset in (0, 246):
                for word in words:
                    if not (65 + offset < word["x0"] < 84 + offset
                            and re.fullmatch(r"\d+", word["text"])):
                        continue
                    line = [w for w in words if abs(w["top"] - word["top"]) < 2
                            and 65 + offset <= w["x0"] < 305 + offset]
                    def cell(lo, hi):
                        return " ".join(w["text"] for w in line
                                        if lo + offset <= w["x0"] < hi + offset)
                    rating = cell(266, 287)
                    if not re.fullmatch(r"\d+\.\d", rating):
                        continue
                    rows.append(dict(school_name=cell(119, 222), city=cell(222, 266),
                                     ontario_rank=int(word["text"]), rating=float(rating),
                                     pdf_page=page_i + 1))
    rows.sort(key=lambda r: (r["ontario_rank"], r["pdf_page"], r["school_name"]))
    assert len(rows) == 747, f"Expected 747 report entries, got {len(rows)}"
    assert len({(r['school_name'], r['city']) for r in rows}) == 747
    for row in rows:
        assert row["ontario_rank"] == 1 + sum(r["rating"] > row["rating"] for r in rows)
    return rows


def build(path):
    rows = extract(path)
    with (ROOT / "data/ont-school-demo-info.csv").open() as f:
        schools = [r for r in csv.DictReader(f)
                   if r["year"] == "2023-2024" and r["school_level"] == "Secondary"]
    with (ROOT / "data/municipality_crosswalk.csv").open() as f:
        cities = {r['original']: r['clean'] for r in csv.DictReader(f)}
    aliases_path = ROOT / "data/fraser_name_matches.csv"
    aliases = {}
    if aliases_path.exists():
        with aliases_path.open() as f:
            aliases = {(r['report_school_name'], r['report_city']): r['school_id']
                       for r in csv.DictReader(f)}
    digest = hashlib.sha256(Path(path).read_bytes()).hexdigest()
    for i, row in enumerate(rows, 1):
        candidates = [s for s in schools if normalise(s['school_name']) == normalise(row['school_name'])
                      and normalise(row['city']) in {normalise(s['city']), normalise(cities.get(s['municipality'], s['municipality']))}]
        alias = aliases.get((row['school_name'], row['city']))
        if alias:
            candidates = [s for s in schools if s['school_number'] == alias]
            assert len(candidates) == 1, (row, alias)
        row['school_id'] = candidates[0]['school_number'] if len(candidates) == 1 else ''
        row['match_method'] = ('reviewed_alias' if alias else 'unique_normalised_name_and_city') if row['school_id'] else 'unmatched'
        row['report_id'] = f"FR2025-{i:03d}"
        row['results_year'] = '2023-2024'
        row['report_year'] = '2025'
        row['source_url'] = SOURCE
        row['access_date'] = '2026-12-01'
        row['source_sha256'] = digest
    matched = [r['school_id'] for r in rows if r['school_id']]
    duplicates = {sid for sid in matched if matched.count(sid) > 1}
    for row in rows:
        if row['school_id'] in duplicates and row['match_method'] != 'reviewed_alias':
            print('Ambiguous duplicate:', row['school_id'], row['school_name'], row['city'])
            row['school_id'] = ''
            row['match_method'] = 'unmatched'
    matched = [r['school_id'] for r in rows if r['school_id']]
    assert len(matched) == len(set(matched))
    fields = ['report_id', 'school_id', 'school_name', 'city', 'rating', 'ontario_rank',
              'results_year', 'report_year', 'match_method', 'pdf_page', 'source_url',
              'access_date', 'source_sha256']
    with (ROOT / 'data/fraser_rankings.csv').open('w', newline='') as f:
        writer = csv.DictWriter(f, fieldnames=fields, lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)
    print(f"Validated {len(rows)} report entries; {len(matched)} matched to ministry IDs; {len(rows)-len(matched)} unresolved/outside ministry file.")
    for row in rows:
        if not row['school_id'] and row['city'] == 'Toronto':
            print('Toronto unmatched:', row['school_name'])


if __name__ == '__main__':
    build(sys.argv[1])
