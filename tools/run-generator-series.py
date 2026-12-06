#!/usr/bin/env python3
"""Run the precommitted seed plan in isolated Godot CLI processes (Linux)."""
import argparse
import csv
import hashlib
import json
import os
from pathlib import Path
import subprocess

ROOT = Path(__file__).resolve().parent.parent


def run(godot, plan, seed, limit, out, expected_failure=False):
    command = [godot, "--headless", "--path", "game", "--script", "../tools/generate-level.gd",
               "--", *map(str, [seed, *plan["grid"], plan["colors"], plan["bays"], out, limit])]
    proc = subprocess.run(command, cwd=ROOT, capture_output=True, text=True, timeout=60)
    lines = [line for line in proc.stdout.splitlines() if line.startswith("{")]
    if len(lines) != 1:
        raise RuntimeError(f"{seed}: {proc.stdout}\n{proc.stderr}")
    report = json.loads(lines[0])
    if "error" in report:
        exhausted = proc.returncode == 1 and report.get("attempts") == limit and "rejected" in report
        if out.exists() or not (exhausted or (expected_failure and proc.returncode == 2 and report.get("attempts") == 0)):
            raise RuntimeError(f"Unexpected failure {seed}: {proc.stderr}")
        return dict(report, seed=seed, status="exhausted" if exhausted else "unsupported")
    if expected_failure or proc.returncode or not out.is_file():
        raise RuntimeError(f"Unexpected result for {seed}: {proc.stderr}")
    data = out.read_bytes()
    obj = json.loads(data)
    footprint = sorted((bus["rear"], bus["direction"]) for bus in obj["buses"])
    return dict(report, status="ok", sha256=hashlib.sha256(data).hexdigest(),
                geometry_sha256=hashlib.sha256(json.dumps(footprint).encode()).hexdigest())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, help="new directory for JSON, CSV and checks")
    parser.add_argument("--godot", default=os.environ.get("GODOT", "godot"))
    args = parser.parse_args()
    plan = json.loads((ROOT / "docs/generator/seed-plan.json").read_text())
    out = args.output.resolve()
    out.mkdir()
    for name in ("levels", "stress", "repeat"):
        (out / name).mkdir()
    primary, stress = [], []
    for seed in plan["seeds"]:
        primary.append(run(args.godot, plan, seed, plan["attempts"], out / "levels" / f"{seed}.json"))
        stress.append(run(args.godot, plan, seed, plan["stress_attempts"], out / "stress" / f"{seed}.json"))
    matches = []
    for seed in plan["repeat"]:
        fresh = out / "repeat" / f"{seed}.json"
        run(args.godot, plan, seed, plan["attempts"], fresh)
        if fresh.read_bytes() != (out / "levels" / f"{seed}.json").read_bytes():
            raise RuntimeError(f"Nonreproducible level {seed}")
        matches.append(seed)
    unsupported = []
    for patch in ({"grid": [3, 6]}, {"colors": 5}, {"bays": 2}, {"bays": 8}):
        unsupported.append({"parameters": patch, **run(args.godot, dict(plan, **patch), plan["seeds"][0],
                           plan["attempts"], out / "invalid.json", expected_failure=True)})
    # Reopen the actual emitted JSON with the existing standalone campaign checker.
    paths = sorted(str(p) for p in (out / "levels").glob("*.json"))
    launch = [args.godot, "--headless", "--path", "game", "--script", "../tools/check-levels.gd", "--", "--solve", *paths]
    solved = subprocess.run(launch, cwd=ROOT, check=True, capture_output=True, text=True, timeout=60)
    if sum(line.startswith("Решение:") for line in solved.stdout.splitlines()) != len(paths):
        raise RuntimeError("Emitted files failed solution check")
    with (out / "series.json").open("w", encoding="utf-8") as file:
        json.dump(dict(primary=primary, stress=stress, repeated=matches, invalid=unsupported), file,
                  ensure_ascii=False, indent=2)
        file.write("\n")
    fields = ("seed", "status", "attempts", "solution_length", "positions", "winning_exits", "legal_exits",
              "winning_fraction", "start_legal", "start_safe", "start_unsafe", "solution", "geometry_sha256", "sha256")
    with (out / "series.csv").open("w", encoding="utf-8", newline="") as file:
        writer = csv.DictWriter(file, fields, lineterminator="\n")
        writer.writeheader()
        for row in primary:
            writer.writerow({k: " ".join(map(str, row[k])) if isinstance(row[k], list) else row[k]
                             for k in fields if k in row})
    winners = [row for row in primary if row["status"] == "ok"]
    print(f"Generated and replayed {len(winners)}/{len(primary)}; distinct geometries: "
          f"{len({row['geometry_sha256'] for row in winners})}; repeated: {matches}")
    for label, rows in (("primary", primary), ("stress", stress)):
        print(f"{label} exhausted:", [row["seed"] for row in rows if row["status"] == "exhausted"])


if __name__ == "__main__":
    main()
