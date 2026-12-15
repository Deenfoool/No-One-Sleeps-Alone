# N.O.S.A. visual redesign

## Direction
Original visual language inspired by the information hierarchy of Frostpunk and the world-first interaction of This War of Mine. Do not copy their graphic assets. Keep the approved camera composition, live HUD and all existing simulation contracts.

Palette: #141a1e background, #222b30 cards, #39464d dividers, #e5e3db text, #a8b4b8 secondary, #cfa36b selection, #87a9c5 cold, #b9685e danger, #8dab90 positive. Use warm accents sparingly, not on every title. Body labels use their specified font size, headings use the bundled heading family. Prefer purposeful artwork over repeated borders.

## First implementation
- Shared window, card, button, scrollbar and focus styles.
- Character dossier: state, assignments and chronicle separated; direct 0–4 priority controls with six original vector icons; existing callbacks retained.
- Inventory: compact resource cards and available resource icons; no item IDs or amounts changed.
- Existing HUD geometry retained; palette aligned with windows.
- Headless regression checks updated for the intentional styling contract and duty callbacks.

## Next passes (not yet implemented)
1. Review screenshots at 1920×1080, 1600×900, 1280×720. Fix clipping and typography before moving on.
2. Produce distinct item artwork, equipment slots, building previews, specialized stove/workbench panels; separate personal inventories and production into dedicated views.
3. Rebuild character creation, settings, city map, dialogue and event cards as individual composed scenes. Preserve input and save compatibility.
4. Redesign HUD artwork after reviewing the approved reference against actual gameplay.
5. Upgrade shelter materials/props, characters/wardrobe, animation transitions and lighting using reviewed assets with documented licenses.
6. Visual regression screenshots from real scenes, plus gameplay tests; screenshots are a separate acceptance criterion from headless checks.

Do not mark an interface or scene finished solely because it runs. Verify legibility, focus, layout, hierarchy and coherence in the actual game.

## Second implementation
- Personal inventory is a dedicated presentation component with equipment slots, weight bar, item tiles, item-specific actions, storage and expedition cargo views. Selection is preserved on controller refresh. Existing transaction checks remain authoritative.
- Shared item art covers all catalog IDs, including condition variants that reuse the base illustration. Original SVG illustrations are schematic placeholders for later painted item art.
- Construction uses a selected authored anchor and five illustrated blueprint cards, with per-material availability and disabled placement for insufficient resources. Existing progress, work and cancellation commands remain intact.
- Added regression assertions for command arguments, selection retention and construction resource gating. No engine execution or screenshot review was performed in this change.

## Third implementation: stations
- Contextual station panel for stove, workbench and heater. Production displays output, actual actor-specific duration, resource icons, stock versus cost and available orders. Heater displays switch state, room temperature, fuel burn reserve and existing commands. All commands go through the original action signal; Shift still appends.
- Preview, family house and village cottage use the same station presentation when an authored object of a supported kind exists. No extra fixtures or recipe logic were added. The larger contextual panel remains above the HUD and closes after an order or outside click.
- Added headless UI assertions for recipe stock gating, action IDs, and heater controls. Still requires engine execution and graphical review.

## Fourth implementation: menu and settings
- Main navigation now uses a restrained vertical rail, existing winter background/logo, and distinct selected/hover/focus states. The winter scene remains unobstructed on the right; non-main pages darken the art for readability.
- Settings use four illustrated sidebar tabs and a separate parameter panel, with consistent labeled rows and apply/back controls. Existing resolution, fullscreen, VSync, live audio, key bindings, UI scale and menu motion remain connected to the same settings service. No unsupported graphics controls were added.
- Main menu, settings and audio slider regression assertions added. Art and full layout still require in-engine visual review.

## Fifth implementation: roster screen
- Dedicated roster presentation with four clickable portrait cards using the existing portrait atlas, a single large full-body 3D preview, and independent skills/traits/story tabs. Switching information tabs no longer recreates the model. Character switching and reroll retain the active information tab. Existing generated profile and single-slot reroll rules remain authoritative.
- Preview camera framed to the selected character height, rotation reset added. The existing model assets are unchanged; atlas portraits are representative, not exact renders of the selected model.
- Regression assertions cover tab state, preview identity on tab switch, member selection and single-slot reroll. Visual review and engine run still pending.

## Sixth implementation: HUD
- Compact 138-unit bottom rail instead of 173, preserving resource / roster / action grouping and raised campaign clock. Seven resource indicators now include firewood; zero essential stocks are visually distinguished. Day number is visible. Map, tasks and journal form one row with time controls below.
- Roster cards display actual task and a separate injury/critical indicator, numeric health and a health bar. Existing actor selection, double-click focus, pause and speed signals are unchanged. Added seven original vector glyphs for firewood and activity categories.
- Existing approved reference geometry tests updated for intentional revised positions; live-data and original-signal checks retained. No actual rendered screenshots or engine execution yet.

## Seventh implementation: city map
- Wider map window with original authored polygons retained, compact risk legend, location details, route estimates, known loot icons and exploration progress. Selection and team are retained during live refresh.
- Team cards show health, availability and free carrying weight; selection is limited to four and departure is blocked for unreachable locations or active expeditions. Original runtime alias and command validation retained.
- Active trip displays phase, members, remaining time, leg progress and cargo; map marker indicates approximate progress along the direct schematic line, not a street path. Updated from simulation HUD refresh.
- UI regression assertions cover selection, alias, command signal and active-trip gating. Engine and screenshots still unverified.

## Eighth implementation: narrative
- Dedicated dialogue presentation with portrait or neutral silhouette, separate speaker cards, previous line, question versus decision labels, existing costs and durations, disabled decisions and explicit exit. Original dialogue graph, decision identifiers, and clock behavior retained.
- Council uses agenda cards, vote meters and individual vote/reason cards, highlights forced decisions and prior outcomes. Existing voting rules and action identifiers retained.
- Event journal is newest-first with text/day search over actual recorded messages; no invented categories or simulation events. Added UI assertions for choice navigation, decision signals and journal filtering. Engine and screenshots remain unverified.

## Ninth implementation: environment dressing
- Site rendering now selects an authored location category and builds different visual fixtures, weathered floor/wall materials, window recesses, trim and edge debris. Existing site anchor positions and labels are retained. Decorations do not register colliders, items or new simulation entities.
- Authored family house and cottage retain imported models and get a background winter tree layer; cottage ground shader receives fine snow variation. Assets are original procedural geometry, not photorealistic authored models. No room re-layout, door or route changes.
- Added structural assertions for site category, fixture coordinates and absence of collision bodies. Still requires real screenshots, profiling and replacement of procedural meshes with reviewed art assets. No engine execution in this change.

## Tenth implementation: character presentation
- Preview shelter and expedition survivors use the existing skinned civilian cast and shared locomotion clips rather than cube markers. Visible infected use the same rig with a distinct hurt gait and warning label; dedicated infected art remains pending. Discrete simulation coordinates are approached smoothly by presentation-only actors, snapping on large transitions. No new collision bodies or simulation orders are introduced.
- Shared locomotion policy adds gait hysteresis, per-clip stride rates, context-sensitive blend durations and smooth playback speed. Existing domestic IK actions retained; external actors do not probe floor collision. Cottage saves retain authored home presentation when switching to another zone; stale decoration references cleared during rebuilding.
- Regression assertions cover gait boundaries, pause, visual interpolation and external rigs. Existing imported models and domestic animation assets are unchanged; visual contact, clothing fit and frame rate still need real-engine validation.

## Eleventh implementation: winter atmosphere
- Common weather presentation maps actual simulation cloud, snowfall and wind to sky coverage, fog, light energy and bounded exterior particle emitters. Time of day remains deterministic; no renderer data feeds back to simulation. Snow emissions remain outside authored cutaways; particle speed stops during tactical pause or dialogue. Uses a fixed 520-particle budget per scene, no snow physics or accumulation meshes.
- Cottage retains its dedicated warm room fixtures, power modulation and stove fire. Refined ambient/fill, SSAO, glow, cloudy window bounce and ground tessellation; shared sky and weather haze now apply. General house and expedition views use common day/night lighting.
- Added headless assertions for clear/blizzard contrast, weather haze, per-fixture override and particle pause. Actual GPU visual acceptance and FPS remain unverified. First implementation pass complete, not production quality certification.

## Stabilization pass 1: integration and pause
- Dialogue/council now set a transient clock pause separate from the player's tactical pause. Clock advancement, physical actor motion, rig playback, foot contact, door animation and fire follow the effective pause. Closing a narrative window preserves the underlying player pause; no transient pause is written into saves.
- Authored house/cottage did not have physical expedition exit or construction anchor integration. Map and construction now disclose those limitations and disable unsupported commands; simulation enforces the same gate (existing construction can still be cancelled). Technical preview retains its existing functionality. This is a containment fix, not completed expedition or construction integration.
- Authored inventory access uses actual usable storage and 3D proximity on the same level/room; personal self-use offers are registered and routed without a walk target. Peer transfers no longer cross floors. Missing generic shelf returns false instead of passing null to Vector2.distance_to.
- Modal size reserves the raised clock only while HUD is visible; horizontal scrolling is a fallback for extreme UI scale. Map uses available window width for layout. Tests added for effective pause, actual disabled departure and missing storage. No Godot run or CI result available.

## Stabilization pass 2: authored shelter expeditions
- Authoritative exit anchors: family house inner yard gate approach, cottage porch threshold. Departure uses existing physical path graph and waits for every living member at its own exit; unreachable routes are rejected, reported exit path failures cancel gathering. Return uses the authored entrance room and 3D coordinates, including recruits.
- Authored home scene remains resident and hidden during expedition view; home physical actors continue simulation, while away actors have physics disabled. Switching back restores existing home actors and resets the home camera. Remaining physical routes and cottage domestic states are included in saves even from the expedition view.
- Re-enabled expedition commands in authored homes. Construction remains explicitly blocked pending actual anchor integration. Added assertions for graph reachability and scene identity across view transitions; no engine run yet. Physical gate/porch contact, long expedition playthrough, rendering cost and full save/load still require validation.

Follow-up: add end-to-end logical departure/arrival/return assertions for both shelter session types, with injected physical arrival (not a collision test). Verify outbound snapshot, entry room and return position. Preserve both position representations when saving in-flight home routes. Away capsules no longer participate in picking; new recruits receive selection visuals. These checks are authored, not executed.

## Stabilization pass 3: authored construction
- Construction state accepts scenario-specific anchor metadata while preserving preview anchors and snapshot format. Family house has four sockets; cottage has three. Per-socket blueprint allowlists and actual approach-room assignments gate placement before stock is reserved. Generators intentionally unavailable in these authored indoor sockets pending an exterior service area.
- Authored construction offers use real route reachability and 3D arrival checks. Completed objects register in the actual room, and existing shelter offers handle their functions. Menu shows room labels and unreachable status; right-click supports empty socket selection and built fixtures. Scene visuals display outline, materials/progress or a completed procedural fixture; lamps reflect electrical supply.
- Visual models do not introduce new solid colliders yet: authored route clearance and model fit have not been verified in Godot. Fixed socket placement, not arbitrary free placement. Tests added for stock, room, floor and snapshot; runtime not executed.

Follow-up: family house gains a fifth, exterior generator-only socket; cottage remains at three because no verified exterior access exists. Authored `home_objects` now reports actual fixtures rather than preview-grid coordinates, including the new slot. Regression checks cover barricaded routes, queued building work and exterior generator assignment.

## Stabilization pass 4: authored furniture and household devices
- Family house and cottage resolve selected existing GLB furniture by manifest node ID and measured mesh bounds. A real approach in the route graph is required before registering a usable fixture. Persistent bound approaches survive saves. Family refrigerator, chair, boiler and kitchen work surface; cottage cellar shelving, armchair and kitchen work surface. Portable radio and medical kit are small new procedural props on the table, not existing imported assets.
- Storage offers now include a manual timed approach/open action, which opens personal inventory only after arrival and proximity validation. Existing stock rules continue to govern transfers. Actual room lamps in cottage have individual logical switch/power state and per-shade emission; the seven switches survive save/load. Furniture leaves no longer masquerade as structural doors; one logical outer window controls its paired visual leaves, fridge door animates during use. Old cottage saves migrate decorative leaf records and gain missing light records.
- Authored access uses actual route reachability and recalculates on order acceptance. No claim of physics/animation contact verification: mesh-derived approaches are graph-validated, not collision-tested, and portable props/interaction animation need visual review. Tests added for fixture registration, storage offer, migration and light state. Godot not executed.

Follow-up: decorative leaves no longer get door colliders, the firebox still follows its domestic animation, cellar shelf uses the authored cellar level and family lamps scale brightness with power. Added explicit old-snapshot migration and imported fixture binding assertions. Physical tests remain pending.

## Stabilization pass 5: actor orders and autonomy
- New authored shelter sessions enable ordinary autonomy. Existing saved autonomy values are retained; dossier now exposes an explicit toggle and manual order cancellation. Critical autonomous needs remain possible even when ordinary autonomy is off. Queue view shows current pending commands with human-readable labels.
- An occupied replacement order no longer cancels valid work until it can start. Queued resource-dependent intents are checked at their turn, so a preceding producer can satisfy them. Manual reissue clears its retry cooldown; automatic retries retain cooldown. Ordinary automatic jobs stop when disabled or no longer needed, releasing reservations. Waiting for occupied slots/retry is reported separately from inactivity.
- Heating duties include refueling with a cold-room threshold and protected wood reserve; component salvage is promoted only below a small stock goal. Existing manual choices and actual world resource checks retained.
- Authored home social offers are restored and social/council proximity checks use same room and floor. Council uses distinct authored gathering points. Guard controls explicitly unavailable in authored houses until their defensive geometry is integrated; no fake preview-window route. Added scheduler and authored-session regressions; no Godot execution or CI verification.

## Stabilization pass 6: checkpoint integrity and interrupted writes
- Existing SHA-256 envelope and semantic preflight remain. Fully written temporary checkpoints are recovery candidates when a primary is missing or invalid; a separate staging filename preserves a verified temporary copy while writing. Both temporary filenames participate in existence/deletion, and successful promotion removes stale staging files. Recovery notice distinguishes interrupted write from backup.
- Added validation for active action token ownership/serial, remaining duration, retry timestamps, queued intents, destination/active-target consistency and pending expedition membership. Authored routes validate finite waypoints, token, active phase, target and final destination before resuming; malformed cottage house_state is rejected without chained access. Invalid site view falls back to home when no site exists.
- Added interrupted-promotion, token corruption and in-flight 3D restore regression cases. No new save schema version; existing optional metadata remains compatible. Engine and filesystem fault-injection tests have not run in this environment; this is not a guarantee of crash consistency on every filesystem.

Follow-up: the semantic preflight identifies a verified temporary recovery file, protects it from truncation, and rotates it into the backup after a new primary is committed. If that optional rotation fails, the temporary copy is retained. The regression scenario checks the old recovered state as backup after a successful new write.

## Stabilization pass 7: static integration fixes
- Explicit typed casts at authored-scene boundaries; the common session remains PreviewSession and derived scene code accesses HouseSession/CottageSession members through the appropriate type. Humanoid runtime distinguishes plain roster preview bodies from gameplay actors; foot modifier uses its actual script type and checks missing pelvis/leg bones.
- Both home and expedition controllers now use the same guarded autosave entry point, including Ironman cadence and protection against overwriting another campaign. Family home respects the same campaign duration. Initial scene help no longer blindly overwrites save recovery feedback. Physical route dispatch marks issued before a potentially synchronous arrival callback.
- Static inspection found no missing literal preload/load paths in eight inspected integration scripts, but no engine executable or GitHub Actions run available. These are source fixes, not a confirmed compile or runtime pass.

Validation tooling: resource/LFS preflight, engine script load stage, per-suite isolated user data, selective runs, JSON summary and diagnostic logs. CI now runs resource preflight before installing Godot. See docs/GODOT_VALIDATION.md. No engine run confirmed.

## UI polish: typography and assets
- Retain the bundled OFL Roboto Condensed and Oswald fonts. Consistent import/runtime MSDF 64px/range 12 and mipmaps, request tabular figures for numerical labels, 44-unit minimum general button height, contrast and focus/tooltip refinements.
- Vendored 26 Lucide v0.468.0 icons with ISC license and provenance. Original path geometry, explicit white stroke, 96px intrinsic SVG size for downsampling. HUD semantic icon lookup uses the subset with cache; custom boards/ammunition remain. New original graphite surface for next HUD layout. Tests added for font configuration and Cyrillic. Engine not run.

UI polish: rail height reduced from 138 to 104 design units (~119px at 1920x1080), compact cards, graphite layer, tabular resource numbers, shortened warnings. Width-and-height bounded scale and centered content on ultrawide. Tests cover 2560x1080 and 3440x1440 as well as existing resolutions. No rendered acceptance yet.

## UI polish 2: live survivor cards and warning hierarchy
- HUD consumes simulation critical flags, active action kind/id, duration/remaining, shortcut binding, queue size and selected vitals. Pure HudStatus maps these to icons and priority labels; legacy test payloads remain supported. Real progress is shown only during work/result, never estimated for travel. Resource thresholds come from the duty policy.
- Persistent warning strip above resource rail summarises current critical and reserve alerts and opens the live task/details window. Normal cards show remaining work time, critical text takes precedence. Progress interpolates briefly with existing motion preference (disabled in headless); card key hints come from actual InputMap. Tooltip exposes details without crowding the rail. Incremental roster reconciliation preserves existing cards on recruitment and scrolls to a changed selection.
- Added regression assertions for real flags, work progress, retained card identity, reserve warnings and navigation. Source-level changes only; rendered approval and Godot tests remain pending.

Follow-up: action verbs now map to real display labels as well as glyphs (split firewood, refuel, switches, production, radio); generic untranslated legacy payload retains fallback. Scroll-to-selection uses a guarded deferred ID rather than a potentially freed button.

## UI polish 3: contextual actions
- Shared compact action rows with Lucide glyph, independent work duration, visible cost/output, waiting state and explicit refusal. Available and unavailable actions grouped; no silent disappearance of blocked options. Authored and expedition context controllers use actual offer availability, reservation and agency refusal, with world-side shelter diagnostics derived from resources and equipment state. Unknown expedition causes retain generic reason instead of guessing.
- Common bounded context shell for ordinary and production menus, executor header, close icon and queue hint; position prefers a side away from the click and flips near edges, reserves the raised HUD, closes on viewport resize. Scroll height based on content rather than a fixed oversized panel. Station cards condensed to the same action rows and preserve original recipe IDs. UI assertions added for edge placement, refusal and original signal. Engine/rendered tests not run.

Follow-up: equivalent physical slot offers now collapse only when explicitly grouped, preferring a free slot to an occupied one and retaining the chosen original action ID. Selection changes close stale actor menus. Added pure queue availability and slot grouping checks (not executed).

## UI polish 4: inventory and equipment
- Compact equipment row, load/free weight including owned expedition cargo, search and category filters, stack quantity picker and MAX, weight-limited bulk transfers and equipment eligibility. Existing command IDs and atomic world transactions remain authoritative. Personal equipment eligibility shares pack validation with mutations.
- Drag stack to personal/stock tabs or compatible equipment slot uses the same validated commands. Selected stack quantity follows the item; an unselected item drags one unit. Cargo remains read-only in this view; world collection/unloading owns its transactions. Removing equipped items uses the explicit button. Item textures cached; condition and clothing/capacity detail exposed. UI/drag rules regressions added; no engine run.

Follow-up: equipment cards support drag off to personal items, peer transfer buttons accept drops, MAX on shared stock respects free weight, and shared stock overview groups nonempty items instead of listing every zero-count item. Added tests for loaded backpack and peer capacity; runtime not executed.

## UI polish 5: group duty matrix
- One group window accessible from tasks and personal dossier. Six real duty columns, per-actor autonomy, portraits/dossier shortcut, task and decision, skill hints, left/right priority cycling, and shared stock controls. Existing signals and duty persistence remain authoritative. Unsupported authored guard and deceased actors cannot be assigned; away actors retain configurable future home duties.
- Scheduler and diagnostics share job classification/demand. Matrix tooltips distinguish off, away, autonomy disabled, no station, no current demand, occupied station and concrete resource/path/agency refusal. Available work does not promise immediate execution: scheduler still uses utility/needs. Craft label includes components. Changes refresh offers, stock targets and the persistent matrix without rebuilding each tick. Tests added for signal, disabled guard and control identity; engine not executed.

Follow-up: textual per-cell readiness state accompanies skill and priority; style allocation only when priority/block state changes. Firewood demand remains visible when boards are missing (offer availability still gates scheduling). Clarify that wood reserve gates assignments, not already-burning devices, and fuel reserve is a stock target. Added world-level tests for real recipe demand, missing inputs, and lamp exclusion; not executed.

## UI polish 6: survivor dossier
- Shared portrait header, current task/location, five tabs (condition, assignments, personality, relationships, history). Real vital values and severity labels, opposite direction for pain/fear versus health/reserves, abstract injuries with pain/damage/recovery, visible N-17 symptoms only. No fictional body-part injuries or undiscovered latent infection shown. Skill/interest, trait catalogue labels and biography. Relationship metrics, portrait navigation and live availability of existing conversation/support commands. Combined chronological events and memories with filter, newest first.
- Dossier stays open during simulation; overview values, relationship controls and history refresh without reopening the modal or resetting the chosen tab. Relationship structure rebuilds on roster change. Existing assignment controls and command contract retained. Tests cover live values, severity and timeline order. Not rendered or engine tested.

Follow-up: individual dossier assignments retain per-job controls but global stock goals now live in group matrix only. Live autonomy, decision text, safety mode and queued orders update in place. Action labels use localized task descriptions rather than raw target IDs. Injury list rebuilds only when displayed condition details change. No engine execution.

## UI polish 7: construction and production
- Live construction panel with slot counts, compatibility and reachability, selected blueprint retained, real fixture geometry preview in isolated SubViewport (static illustration in headless), per-builder estimated work using the exact scheduler chunk rounding, reserved material breakdown and committed progress. Worker/assigned status from active and queued action IDs; avoid duplicate selected-worker orders. Panel refresh retains modal and selection; no claim of collision-validated free placement. Existing construction generation, escrow and refund semantics retained.
- Production shows recipe ingredient-limited cycles and power requirement where applicable; orders remain one recipe per command, not automatic bulk production. Added source regressions for preview selection, refresh identity and estimates. Engine/rendered validation not run.

Follow-up: selected authored socket has temporary high-contrast corner markers, removed on window close/zone switch; unfinished site opens the project view directly, completed fixtures retain interaction context. Preview redraws on viewport resize. Added isolated geometry/state tests, not run in engine.
