#+build js
package fyvinaro

import "base:runtime"

// The browser side: hands the view and the comb to web/index.html and takes clicks back.
// The game is saved after every click, as the plain bytes of Save.

foreign import host "env"

@(default_calling_convention = "contextless")
foreign host {
	now_ms :: proc() -> f64 --- // Date.now(); only seeds the generator
	load_game :: proc(ptr: rawptr, len: i32) -> bool --- // false unless exactly len bytes were kept
	save_game :: proc(ptr: rawptr, len: i32) ---
	dom_clear :: proc() ---
	dom_add :: proc(kind, action, arg: i32, ptr: [^]u8, len: i32) ---
	dom_cell :: proc(q, r, piece, flags: i32) --- // in order, from cell 0
	dom_end :: proc() ---
	play_sound :: proc(sound, pieces: i32) --- // pieces: how many a line took
}

// Change VERSION whenever Game or the meaning of its numbers changes: old saves are then
// dropped, unless main can bring them up to date.
VERSION :: 1

Save :: struct {
	version: i32,
	game:    Game,
}

@(private = "file")
app: App
@(private = "file")
kept: Save

main :: proc() {
	app_init(&app, u64(now_ms()))
	if load_game(&kept, size_of(Save)) && kept.version == VERSION && sound(&kept.game) {app.game = kept.game}
	redraw()
}

// Kept so odin.js does not call _end straight after main; the page has no frame loop.
@(export)
step :: proc(dt: f64, c: runtime.Context) -> bool {
	return true
}

@(export)
on_click :: proc "c" (action, arg: i32) {
	context = runtime.default_context()
	if action <= 0 || action > i32(max(Action)) {return}
	click(&app, Action(action), int(arg))
	kept = {VERSION, app.game}
	save_game(&kept, size_of(Save))
	redraw()
	if app.sound != .None {play_sound(i32(app.sound), i32(app.cleared))}
}

@(private = "file")
redraw :: proc() {
	v := make_view(&app)
	dom_clear()
	for e in v.elems[:v.count] {
		dom_add(i32(e.kind), i32(e.action), i32(e.arg), raw_data(e.text), i32(len(e.text)))
	}
	if show_comb(&app) {
		open := open_cells(&app)
		for c in 0 ..< CELLS {
			q, r := place_of(c)
			piece, flags := cell_look(&app, c, open)
			dom_cell(i32(q), i32(r), i32(piece), transmute(i32)flags)
		}
	}
	dom_end()
	free_all(context.temp_allocator)
}
