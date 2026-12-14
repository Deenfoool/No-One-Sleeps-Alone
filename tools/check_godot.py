#!/usr/bin/env python3
"""Import and run every SceneTree test in an isolated user data directory."""
import argparse
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
ERROR = re.compile(r"(?m)^\s*(?:SCRIPT ERROR:|ERROR:|Parse Error:)")
SUCCESS = re.compile(r"(?i)(?:failures\s*=\s*0\b|\bPASS\b)")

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
    log.write_text(output, encoding="utf-8")
    print(output, end="\n", flush=True)
    return ok

def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot", default=os.environ.get("GODOT_BIN", "godot"))
    parser.add_argument("--logs", default="test-logs")
    parser.add_argument("--fixed-fps", type=int, default=0, help="Optional deterministic accelerated scene tests")
    args = parser.parse_args()
    logs = Path(args.logs).resolve()
    logs.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix="nosa-check-") as directory:
        env = os.environ.copy()
        env.update(XDG_DATA_HOME=directory+"/data", XDG_CONFIG_HOME=directory+"/config",
                   XDG_CACHE_HOME=directory+"/cache", APPDATA=directory+"/appdata")
        try:
            if not run(args.godot, ["--editor", "--import"], logs/"import.log", env, 240):
                print("Import failed; refusing to run against stale imports.")
                return 1
            tests = sorted((ROOT/"tests").glob("test_*.gd"))
            if not tests:
                print("No tests discovered.")
                return 1
            failed = []
            for test in tests:
                timing = ["--fixed-fps", str(args.fixed_fps)] if args.fixed_fps > 0 else []
                if not run(args.godot, [*timing, "--script", "res://tests/"+test.name],
                           logs/(test.stem+".log"), env, 180, expect_test=True):
                    failed.append(test.name)
            print(f"RESULT: {len(tests)-len(failed)}/{len(tests)} suites passed")
            for name in failed:
                print("FAILED:", name)
            return int(bool(failed))
        except FileNotFoundError:
            print("Godot executable not found. Pass --godot /path/to/godot.")
            return 2

if __name__ == "__main__":
    sys.exit(main())
