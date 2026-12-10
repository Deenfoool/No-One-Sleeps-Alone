# Agent instructions — No One Sleeps Alone
- Work on branch godot. Do not modify main (archived browser prototype), force-push, or merge without explicit request.
- Read docs/GAME_DESIGN.md and relevant design documents before modifying a system. Approved design is the source of truth; unapproved balance proposals remain provisional.
- Godot 4, GDScript, desktop Forward+. Keep simulation independent from scenes, meshes, animation and UI.
- Prefer small modules with stable identifiers, deterministic seeded simulation and headless tests. No unnecessary dependencies.
- Do not silently change approved controls, HUD layout, story, procedural generation rules or difficulty. Do not turn temporary debug content into final visuals.
- Each new module needs tests for invariants, edge cases and regressions. Run Godot import and headless tests before declaring runtime success. Clearly record tests not run.
- Update docs/ROADMAP.md and docs/ARCHITECTURE.md when implementation status changes.
- Preserve user assets; track source and license for third-party assets. Use authored reference as visual target, not a replacement for working UI.
- Never commit Godot cache, build output, credentials or local machine settings.
