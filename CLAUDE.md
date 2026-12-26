# CLAUDE.md

**Fyvinaro**: move pieces about a honeycomb to get five alike in a line, before it fills up. Odin compiled to `js_wasm32`, a DOM page (no canvas).

`DESIGN.md` says what the user decided and what the agent filled in. The vault at `/home/yermom/git/bok-of-splorr/splorr/` holds the standing rules for all SPLORR!! games; read its `Home.md` first. The game note is `Games/Fyvinaro.md`.

## Commands

```bash
tools/test.sh            # rules and screens natively, then the wasm build
tools/build.sh [--size]  # wasm build into build/web
tools/serve.sh           # build and serve on http://localhost:${PORT:-8000}/
tools/pages.sh           # tests, size build, copy into docs/ for GitHub Pages; never commits or pushes
```

To measure the difficulty: `odin test odin -o:speed -define:BOT=true -define:COLOURS=6 -define:ODIN_TEST_NAMES=fyvinaro.measure`.

## Architecture (package `fyvinaro` in `odin/`)

- `rules.odin`: the pure game. `screens.odin`: the view model (`make_view`, `cell_look`, `click`) and all wording.
- `web.odin` (`#+build js`): hands the view to the page and saves the game after every click as raw bytes. **Raise `VERSION` whenever `Game` changes.**
- `web/index.html`: `KIND`, `FLAG`, `SOUND`, the action numbers and the number of `#piece-` pictures must match `screens.odin`; `the_page_tables_match` pins them. Cells are numbered along the rows from the top left.

## Rules

- On GitHub Pages since December 26, 2026: https://playdeezgames.github.io/fyvinaro/ (public repo, `main` `/docs`). To update it run `tools/pages.sh`, commit `docs/` and push, on the user's word. No itch.io page or booking.
- Never `git push` or ship unless the user says so.
- In page copy it is a "Metaphor", never a "Game".
