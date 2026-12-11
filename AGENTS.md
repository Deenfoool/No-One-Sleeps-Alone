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

## Production mandate (owner direction, 2026-12-11)
The goal is a finished, playable, atmospheric winter survival game, from the main menu to campaign endings and credits, not an endless collection of prototypes. Keep Godot and the approved post-Soviet private-house visual direction. The owner is making the house in Blender; do not make replacement final assets or switch engines without approval. Use the approved game design and campaign plan as the common source of truth.

### Own an entire stage
- At the start of each development task, read docs/CAMPAIGN_PLAN.md, docs/GAME_DESIGN.md, the relevant modules, tests, and current branch state. Recover the next unfinished acceptance criterion rather than inventing a new feature.
- Define the stage's scope and observable acceptance criteria before implementation. Work through the entire feasible stage in the current task: core logic, integration with the existing simulation, AI, player controls and UI, Russian text and feedback, save/load and migrations, cancellation and failure paths, invariants, balance, regression coverage, documentation.
- Make ordinary reversible technical decisions independently. Research credible documentation or existing developer approaches when useful; verify claims and licenses. Ask the owner only for materially consequential design choices or genuinely unavailable prerequisites.
- Do not stop after adding an isolated module or a happy-path prototype when the remaining integration can be completed in the same task. Do not require repeated "continue" prompts to finish feasible subtasks. Do not add optional mechanics while mandatory campaign paths remain broken.
- If a task cannot be completed in the current session, leave an exact resumable checkpoint: commit, changed files, remaining criteria, known defects, verification commands and blockers. Never imply that work continues in the background.

### Definition of done and verification
- Check the actual code and call sites before making changes; do not guess paths, method signatures or state schemas. Inspect the resulting diff for mistakes and regressions. Use small coherent commits where appropriate.
- Use explicit statuses: planned; implemented but unverified; automated checks passed; manually accepted. A test file is not a passing test. A successful commit is not a successful build. Do not mark a stage complete based on estimated percentages or code volume.
- Run the available Godot import, headless and relevant integration tests, including a complete affected gameplay path. Verify CI results when available. If Godot or CI cannot run, report that constraint precisely and leave the stage unverified; use available static checks without representing them as runtime tests.
- A stage is complete only when its required behavior, failure cases, save/load, UI and acceptance tests are satisfied. Visual acceptance requires an actual render or owner playtest where appropriate.
- Every handoff should state what works according to evidence, what is not verified, what remains, and the commit reference. Keep reporting concise and prioritize work over illustrative mockups.
- Prefer finishing the required first-day, seven-day and 30-day campaign paths, evacuation, endings and a playable release over adding unlimited simulation depth. Freeze optional feature expansion once the required loop is in place; prioritize integration, defects, balance, visual polish and export.

These rules govern future sessions and agents working in this branch. They do not grant background execution or replace explicit owner approval for destructive changes.
