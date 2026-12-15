# Godot validation
Use the pinned Godot 4.6.3 executable and a complete Git LFS checkout.
From repository root:

```bash
git lfs pull
python3 tools/check_godot.py --resources-only
python3 tools/check_godot.py --godot /path/to/godot --parse-only
python3 tools/check_godot.py --godot /path/to/godot
```

With a configured GODOT_BIN or Godot on PATH, omit --godot.
To iterate on one suite: `python3 tools/check_godot.py --test test_ui`.
Each stage has a log and test-logs/summary.json records passed, failed and not-run stages.
Resource preflight catches literal load/preload/extends paths, external scene resources,
project paths and unmaterialized referenced LFS pointers. It cannot verify dynamic
resource paths, shader semantics, gameplay or graphics. Script loading is an engine
check after import, not a substitute for actually running scene and simulation tests.
Each test suite receives a fresh user-data environment. CI uploads diagnostics even
on failure. Do not mark the stabilization stage accepted without successful results.
