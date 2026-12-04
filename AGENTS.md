# Pickle Inc.

Use the existing Godot 4 checkout and typed GDScript. Keep game data, simulation,
persistence, and UI separate. Store prices and content in the catalog. Keep Russian
and English strings in sync. Preserve save compatibility and guard inventory and
currency transactions. Never add signing credentials or generated exports to Git.
Read GAME_DESIGN.md for the target design and ROADMAP.md for implemented scope.
Run a headless import and `tests/game_test.gd`, `tests/beyond_test.gd`, and
`tests/art_test.gd` before marking a phase complete. Follow `ART_DIRECTION.md`
and register new assets in `ASSET_MANIFEST.md`. Keep save migration,
public package ID, signing compatibility and the owner feature gate intact.
Use `BEYOND_THE_GARDEN.md` and `ROADMAP.md` to continue the staged expansion.

## GitHub updates

After each assignment that changes this repository, run the relevant checks,
commit the requested changes, and push them to the GitHub remote. Use `main`
unless the user specifies a different branch. Preserve unrelated edits and
remote commits. If the push fails, report the local commit and the blocker.
