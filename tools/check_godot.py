#!/usr/bin/env python3
"""Resource preflight, Godot import, script loading and isolated test suites."""
import argparse
import fnmatch
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
ERROR = re.compile(r"(?m)^\s*(?:SCRIPT ERROR:|SHADER ERROR:|ERROR:|Parse Error:)")
SUCCESS = re.compile(r"(?i)(?:failures\s*=\s*0\b|\bPASS\b)")
GD_REF = re.compile(r'\b(?:preload|load)\(\s*"res://([^"\n]+)"\s*\)|^\s*extends\s+"res://([^"\n]+)"', re.M)
SCENE_REF = re.compile(r'\[ext_resource\b[^\]\n]*\bpath="res://([^"\n]+)"')
PROJECT_REF = re.compile(r'=\s*"\*?res://([^"\n]+)"')
LFS_PREFIX = b"version https://git-lfs.github.com/spec/v1"

def resource_preflight(log):
    sources = [ROOT / "project.godot"]
    for folder in ("scripts", "tests", "scenes", "assets", "tools"):
        sources.extend(p for p in (ROOT / folder).rglob("*")
                       if p.is_file() and p.suffix in {".gd", ".tscn", ".tres"})
    missing, pointers, references = [], [], set()
    for source in sorted(set(sources)):
        if not source.is_file():
            missing.append(f"Missing source: {source.relative_to(ROOT)}")
            continue
        data = source.read_text(encoding="utf-8-sig", errors="replace")
        refs = []
        if source.suffix == ".gd":
            refs = [(m.group(1) or m.group(2), m.start()) for m in GD_REF.finditer(data)]
        elif source.suffix in {".tscn", ".tres"}:
            refs = [(m.group(1), m.start()) for m in SCENE_REF.finditer(data)]
        elif source.name == "project.godot":
            refs = [(m.group(1), m.start()) for m in PROJECT_REF.finditer(data)]
        for target, offset in refs:
            path = ROOT / target
            line = data.count("\n", 0, offset) + 1
            if not path.is_file():
                missing.append(f"{source.relative_to(ROOT)}:{line}: missing res://{target}")
            else:
                references.add(path)
    for path in sorted(references):
        with path.open("rb") as stream:
            if stream.read(len(LFS_PREFIX)) == LFS_PREFIX:
                pointers.append(f"Unmaterialized Git LFS resource: {path.relative_to(ROOT)}")
    output = "\n".join([f"Checked {len(set(sources))} source files and {len(references)} existing referenced files.",
                        *missing, *pointers, f"Resource errors: {len(missing) + len(pointers)}"]) + "\n"
    log.write_text(output, encoding="utf-8")
    print(output, end="", flush=True)
    return not missing and not pointers

def run(binary, args, log, env, timeout, expect_test=False):
    cmd = [binary, "--headless", "--path", str(ROOT), *args]
    print(">>>", " ".join(cmd), flush=True)
    try:
        p = subprocess.run(cmd, env=env, stdout=subprocess.PIPE,
                           stderr=subprocess.STDOUT, text=True, encoding="utf-8",
                           errors="replace", timeout=timeout)
        output = p.stdout
        ok = p.returncode == 0 and not ERROR.search(output)
        if expect_test:
            ok = ok and bool(SUCCESS.search(output))
    except subprocess.TimeoutExpired as e:
        output = (e.stdout or b"")
        if isinstance(output, bytes):
            output = output.decode("utf-8", "replace")
        output += "\nTIMEOUT\n"
        ok = False
    except OSError as e:
        output = f"Cannot start Godot: {e}\n"
        ok = False
    log.write_text(output, encoding="utf-8")
    print(output, end="\n", flush=True)
    return ok

def isolated_env(directory):
    env = os.environ.copy()
    env.update(XDG_DATA_HOME=directory+"/data", XDG_CONFIG_HOME=directory+"/config",
               XDG_CACHE_HOME=directory+"/cache", APPDATA=directory+"/appdata")
    return env

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot", default=os.environ.get("GODOT_BIN", "godot"))
    parser.add_argument("--logs", default="test-logs")
    parser.add_argument("--fixed-fps", type=int, default=0, help="Optional deterministic accelerated scene tests")
    parser.add_argument("--test", action="append", default=[], help="Suite name or glob, e.g. test_ui or test_house_*")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--resources-only", action="store_true", help="Static paths/LFS checks without Godot")
    mode.add_argument("--parse-only", action="store_true", help="Import and load scripts, skip gameplay tests")
    args = parser.parse_args()
    logs = Path(args.logs).resolve()
    logs.mkdir(parents=True, exist_ok=True)
    results = {"resources": "not_run", "import": "not_run", "scripts": "not_run", "tests": {}}

    def finish(code):
        results["exit_code"] = code
        (logs / "summary.json").write_text(json.dumps(results, indent=2) + "\n", encoding="utf-8")
        return code

    ok = resource_preflight(logs / "resources.log")
    results["resources"] = "passed" if ok else "failed"
    if not ok or args.resources_only:
        return finish(0 if ok else 1)
    with tempfile.TemporaryDirectory(prefix="nosa-import-") as directory:
        env = isolated_env(directory)
        ok = run(args.godot, ["--editor", "--import"], logs / "import.log", env, 420)
        results["import"] = "passed" if ok else "failed"
        if not ok:
            print("Import failed; refusing to run against stale imports.")
            return finish(1)
        ok = run(args.godot, ["--script", "res://tools/check_scripts.gd"],
                 logs / "scripts.log", env, 180, expect_test=True)
        results["scripts"] = "passed" if ok else "failed"
        if not ok or args.parse_only:
            return finish(0 if ok else 1)
    tests = sorted((ROOT / "tests").glob("test_*.gd"))
    if args.test:
        tests = [t for t in tests if any(fnmatch.fnmatch(t.stem, p) or fnmatch.fnmatch(t.name, p)
                                        for p in args.test)]
    if not tests:
        print("No matching tests discovered.")
        return finish(1)
    timing = ["--fixed-fps", str(args.fixed_fps)] if args.fixed_fps > 0 else []
    for test in tests:
        # A previous test's autosave or settings must never affect another suite.
        with tempfile.TemporaryDirectory(prefix="nosa-suite-") as directory:
            ok = run(args.godot, [*timing, "--script", "res://tests/" + test.name],
                     logs / (test.stem + ".log"), isolated_env(directory), 240, expect_test=True)
        results["tests"][test.name] = "passed" if ok else "failed"
    failed = [name for name, result in results["tests"].items() if result != "passed"]
    print(f"RESULT: {len(tests)-len(failed)}/{len(tests)} suites passed")
    for name in failed:
        print("FAILED:", name)
    return finish(int(bool(failed)))

if __name__ == "__main__":
    sys.exit(main())
