package fyvinaro

import "core:fmt"

// The screens as a view model: `make_view` lists what the page shows, `cell_flags` what is on a
// cell, and `click` runs an action. All wording is here, a first draft for the user to approve.

TITLE :: "Fyvinaro"

HOW_TO_PLAY := [?]string {
	"Get five in a row. That's where the name comes from, if ye say it out loud.",
	"Click a piece, then click an empty cell to move it there. It has to have a way through: a piece can go round the others, but never over them. Dots show where it can get to.",
	"Five or more alike in a straight line go away, and ye score. Lines run three ways: level, and along both slants.",
	"If yer move clears nothing, three more pieces come down. Ye can see which three, but not where they'll land. If it clears a line, nothing comes down.",
	"Five pieces at once are worth 5, six are worth 12, seven 21, eight 32, and nine 45. When there's no room left, it's over.",
}

Screen :: enum u8 {
	Title,
	How_To_Play,
	Play,
}

// web/index.html has these in the same order.
Elem_Kind :: enum u8 {
	Title,
	Text,
	Stat,
	Good,
	Button,
	Next, // the pieces to come; arg holds them, eight to a place, the first lowest
	Cheer, // goes up over the comb with a fuss; arg is the points, or 0
}

// What the page plays after a click. It has these in the same order.
Sound :: enum u8 {
	None,
	Pick,
	Put, // with three more coming down
	Blocked,
	Line, // grander the more pieces went
	Back,
	Over,
	Best,
	Start,
}

// web/index.html names some of these by number for its keys; a test pins them.
Action :: enum u8 {
	None,
	Play,
	How_To_Play,
	Menu,
	Cell, // pick up the piece there, or move to it
	Put_Down, // the piece stays where it was
	Take_Back,
	End, // asks first
	Really_End,
	New,
}

Elem :: struct {
	kind:   Elem_Kind,
	action: Action,
	arg:    int,
	text:   string,
}

View :: struct {
	elems: [16]Elem,
	count: int,
}

NOWHERE :: -1

App :: struct {
	game:    Game,
	screen:  Screen,
	held:    int, // the cell of the piece picked up, or NOWHERE
	asking:  bool, // whether to end it here
	blocked: bool, // the last click was on a cell the piece can't get to
	gone:    Board, // what the last move cleared, for the page to fade out
	won:     int, // and what it was worth
	cleared: int, // how many pieces that was
	lucky:   bool, // the line was made by pieces coming down
	sound:   Sound,
	came:    Set, // where pieces have just come down
	seed:    u64,
}

app_init :: proc(a: ^App, seed: u64) {
	a^ = {
		held = NOWHERE,
		seed = seed,
	}
}

@(private = "file")
add :: proc(v: ^View, kind: Elem_Kind, text: string, action := Action.None, arg := 0) {
	v.elems[v.count] = {kind, action, arg, text}
	v.count += 1
}

make_view :: proc(a: ^App) -> (v: View) {
	g := &a.game
	add(&v, .Title, TITLE)
	switch a.screen {
	case .Title:
		add(&v, .Text, "Five in a row, on a honeycomb. It's a tidy little place, and it won't stay that way.")
		if g.played > 0 {add(&v, .Stat, fmt.tprintf("Best: %d · Finished: %d", g.best, g.played))}
		add(&v, .Button, g.playing && !g.over ? "Carry on" : "Start", .Play)
		add(&v, .Button, "How to Play", .How_To_Play)
	case .How_To_Play:
		for line in HOW_TO_PLAY {add(&v, .Text, line)}
		add(&v, .Button, "Back", .Menu)
	case .Play:
		add(&v, .Stat, g.best > 0 ? fmt.tprintf("Score: %d · Best: %d", g.score, g.best) : fmt.tprintf("Score: %d", g.score))
		if a.sound == .Best {
			add(&v, .Cheer, fmt.tprintf("Yer best yet: %d!", g.score))
		} else if a.cleared > 0 {
			add(&v, .Cheer, cheer(a), .None, a.won)
		}
		if g.over {
			full := empties(&g.board) == 0
			add(&v, .Good, fmt.tprintf("%s Ye scored %d%s", full ? "No room left." : "That's enough of that.", g.score,
				g.score < g.best ? "." : g.score == 0 ? ", which is hard to do worse than." : ", and that's yer best."))
			add(&v, .Button, "Another (N)", .New)
			add(&v, .Button, "Menu", .Menu)
			return
		}
		next := 0
		#reverse for n in g.next {next = next * 8 + int(n)}
		add(&v, .Next, "Coming next:", .None, next)
		if a.asking {
			add(&v, .Text, fmt.tprintf("End it here, with %d?", g.score))
			add(&v, .Button, "End it", .Really_End)
			add(&v, .Button, "Keep going", .Put_Down)
			return
		}
		switch {
		case a.blocked:
			add(&v, .Text, "It can't get there. There are pieces in the way.")
		case a.held != NOWHERE:
			add(&v, .Text, reach(&g.board, a.held) == 0 ? "That one's boxed in. Pick another." : "Where to?")
		case a.won > 0:
			add(&v, .Good, fmt.tprintf("That's %d.", a.won))
		case:
			add(&v, .Text, "Pick a piece to move.")
		}
		if g.can_undo {add(&v, .Button, "Take it back (T)", .Take_Back)}
		add(&v, .Button, "End it here", .End)
		add(&v, .Button, "Menu", .Menu)
	}
	return
}

cheer :: proc(a: ^App) -> string {
	if a.lucky {return "Ye didn't even do that!"}
	switch a.cleared {
	case 5: return "Fyvinaro!"
	case 6: return "Six! Showing off."
	case 7: return "Seven! Steady on."
	case 8: return "Eight! Who taught ye that?"
	}
	return fmt.tprintf("%d at once! Ye planned that.", a.cleared)
}

// --- The comb

Cell_Flag :: enum u8 {
	Held,
	Open, // the held piece can get there
	Came, // just came down
	Gone, // the piece shown has just been cleared, and the cell is empty
}

show_comb :: proc(a: ^App) -> bool {return a.screen == .Play}

// What the page draws on a cell: a piece, or the ghost of one just cleared.
cell_look :: proc(a: ^App, cell: int, open: Set) -> (piece: u8, f: bit_set[Cell_Flag;i32]) {
	piece = a.game.board[cell]
	if piece == EMPTY && a.gone[cell] != EMPTY {
		piece = a.gone[cell]
		f += {.Gone}
	}
	if cell == a.held {f += {.Held}}
	if has(open, cell) {f += {.Open}}
	if has(a.came, cell) {f += {.Came}}
	return
}

open_cells :: proc(a: ^App) -> Set {
	return a.held == NOWHERE ? 0 : reach(&a.game.board, a.held)
}

// --- Clicks

click :: proc(a: ^App, action: Action, arg := 0) {
	g := &a.game
	held := a.held
	a.held = NOWHERE // anything but a cell puts the piece down
	a.asking, a.blocked = false, false
	a.gone, a.came, a.won = {}, 0, 0
	a.cleared, a.lucky, a.sound = 0, false, .None
	was_over, best := g.over, g.best
	defer if g.over && !was_over {a.sound = g.score > best ? .Best : .Over}
	#partial switch action {
	case .How_To_Play:
		a.screen = .How_To_Play
	case .Menu:
		a.screen = .Title
	case .Play:
		if !g.playing || g.over {start(a)}
		a.screen = .Play
	}
	if a.screen != .Play {return}
	#partial switch action {
	case .Cell:
		if g.over || arg < 0 || arg >= CELLS {return}
		if g.board[arg] != EMPTY {
			if arg != held {a.held = arg}
			a.sound = .Pick
			return
		}
		if held == NOWHERE {return}
		was := g.board
		was[arg], was[held] = was[held], EMPTY
		score := g.score
		gone, ok := move(g, held, arg, &a.gone)
		if !ok {
			a.held = held
			a.blocked = true
			a.sound = .Blocked
			return
		}
		a.won = int(g.score - score)
		a.cleared = count(gone)
		a.lucky = gone != 0 && lines(&was) == 0
		a.sound = gone != 0 ? .Line : .Put
		for c in 0 ..< CELLS {
			if was[c] == EMPTY && g.board[c] != EMPTY {a.came |= 1 << uint(c)}
		}
	case .Take_Back:
		if take_back(g) {a.sound = .Back}
	case .End:
		a.asking = !g.over
	case .Really_End:
		finish(g)
	case .New:
		if g.over {start(a)}
	}
}

@(private = "file")
start :: proc(a: ^App) {
	a.seed += u64(a.game.played) + 1
	new_game(&a.game, a.seed)
	a.sound = .Start
}
