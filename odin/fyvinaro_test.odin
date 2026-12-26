#+build !js
package fyvinaro

import "core:strings"
import "core:testing"

PAGE :: #load("../web/index.html", string)

expect :: testing.expect
expect_value :: testing.expect_value

@(private = "file")
shows :: proc(a: ^App, text: string) -> bool {
	v := make_view(a)
	for e in v.elems[:v.count] {
		if strings.contains(e.text, text) {return true}
	}
	return false
}

@(private = "file")
offers :: proc(a: ^App, action: Action) -> bool {
	v := make_view(a)
	for e in v.elems[:v.count] {
		if e.action == action {return true}
	}
	return false
}

// A game with nothing on the comb but what the test puts there.
@(private = "file")
bare :: proc() -> (g: Game) {
	new_game(&g, 1)
	g.board = {}
	g.board[60] = 6
	return
}

@(test)
the_comb_is_put_together_right :: proc(t: ^testing.T) {
	for c in 0 ..< CELLS {
		q, r := place_of(c)
		expect_value(t, cell_at(q, r), c)
	}
	expect_value(t, cell_at(5, 0), -1)
	expect_value(t, cell_at(3, 3), -1)
	b: Board
	b[30] = 1
	expect_value(t, count(reach(&b, 30)), CELLS - 1)
}

@(test)
fives_go_whichever_way_they_run :: proc(t: ^testing.T) {
	for a in AXES {
		for n in 4 ..= 9 {
			b: Board
			for i in 0 ..< n {b[cell_at((i - 4) * a.x, (i - 4) * a.y)] = 3}
			expect_value(t, count(lines(&b)), n < LINE ? 0 : n)
			b[cell_at(0, 0)] = 4 // the fifth of them; breaks it unless it's after nine
			expect_value(t, count(lines(&b)), 0)
		}
	}
	// Two fives that cross share a piece.
	b: Board
	for i in -2 ..= 2 {
		b[cell_at(i, 0)] = 2
		b[cell_at(0, i)] = 2
	}
	expect_value(t, count(lines(&b)), 9)
	expect_value(t, [5]int{worth(5), worth(6), worth(7), worth(8), worth(9)}, [5]int{5, 12, 21, 32, 45})
}

@(test)
pieces_go_round_but_not_over :: proc(t: ^testing.T) {
	g := bare()
	// A wall along the middle row, with a gap at the right end.
	for q in -4 ..= 3 {g.board[cell_at(q, 0)] = u8(1 + (q + 4) % 2)}
	top, bottom := cell_at(0, -2), cell_at(0, 2)
	g.board[top] = 5
	expect(t, can_move(&g, top, bottom))
	g.board[cell_at(4, 0)] = 6
	expect(t, !can_move(&g, top, bottom))
	expect(t, can_move(&g, top, cell_at(1, -2)))
	expect(t, !can_move(&g, top, cell_at(0, 0)), "taken")
	expect(t, !can_move(&g, bottom, top), "nothing there")
	expect(t, !can_move(&g, top, -1) && !can_move(&g, top, 61) && !can_move(&g, -1, top) && !can_move(&g, 99, top))
}

@(test)
a_line_scores_and_nothing_comes_down :: proc(t: ^testing.T) {
	g := bare()
	for i in 0 ..< 4 {g.board[cell_at(i - 2, 0)] = 3}
	g.board[cell_at(0, -3)] = 3
	next := g.next
	was := g.now
	gone, ok := move(&g, cell_at(0, -3), cell_at(2, 0))
	expect(t, ok && count(gone) == 5)
	expect_value(t, g.score, 5)
	expect_value(t, g.next, next)
	expect_value(t, count(empties(&g.board)), CELLS - 1)
	expect(t, take_back(&g) && !take_back(&g))
	expect_value(t, g.now, was)
}

@(test)
otherwise_three_come_down :: proc(t: ^testing.T) {
	g := bare()
	g.next = {1, 2, 4}
	_, ok := move(&g, 60, 0)
	expect(t, ok)
	expect_value(t, count(empties(&g.board)), CELLS - 4)
	have: [COLOURS + 1]int
	for v in g.board {have[v] += 1}
	expect(t, have[1] == 1 && have[2] == 1 && have[4] == 1 && have[6] == 1)
	// The same move after taking it back brings the same ones down in the same places.
	after := g.now
	take_back(&g)
	move(&g, 60, 0)
	expect_value(t, g.now, after)
}

@(test)
games_end_when_the_comb_is_full :: proc(t: ^testing.T) {
	seed: u64 = 3
	for i in 0 ..< 200 {
		g: Game
		new_game(&g, u64(i))
		expect_value(t, count(empties(&g.board)), CELLS - START)
		turns := 0
		for !g.over {
			from := rand(&seed, CELLS)
			if g.board[from] == EMPTY {continue}
			open := reach(&g.board, from)
			to := rand(&seed, CELLS)
			if !has(open, to) {continue}
			before := count(empties(&g.board))
			gone, ok := move(&g, from, to)
			expect(t, ok && sound(&g) && lines(&g.board) == 0)
			if gone == 0 {expect_value(t, count(empties(&g.board)), max(0, before - LAND))}
			turns += 1
		}
		expect(t, empties(&g.board) == 0 && g.played == 1 && g.best == g.score && turns >= (CELLS - START) / LAND)
		expect(t, !take_back(&g))
	}
}

@(test)
the_comb_is_never_left_bare :: proc(t: ^testing.T) {
	g := bare()
	g.board = {}
	for i in 0 ..< 4 {g.board[cell_at(i - 2, 0)] = 3}
	g.board[cell_at(0, -3)] = 3
	move(&g, cell_at(0, -3), cell_at(2, 0))
	expect_value(t, count(empties(&g.board)), CELLS - LAND)
	expect(t, sound(&g))
}

@(test)
the_screens_work :: proc(t: ^testing.T) {
	a: App
	app_init(&a, 4)
	expect(t, shows(&a, "Start") && !shows(&a, "Best"))
	click(&a, .Cell, 3) // not from here
	expect(t, !a.game.playing)
	click(&a, .Play)
	g := &a.game
	g.board = {}
	g.board[0], g.board[60] = 1, 2
	click(&a, .Cell, 30)
	expect_value(t, a.held, NOWHERE)
	click(&a, .Cell, 0)
	expect_value(t, a.held, 0)
	expect_value(t, count(open_cells(&a)), CELLS - 2)
	click(&a, .Cell, 60) // changes hands
	expect_value(t, a.held, 60)
	click(&a, .Cell, 60)
	expect_value(t, a.held, NOWHERE)
	click(&a, .Cell, 60)
	click(&a, .Cell, 30)
	expect(t, a.held == NOWHERE && g.board[60] != 2 && count(a.came) == LAND)
	expect(t, offers(&a, .Take_Back))
	click(&a, .Take_Back)
	expect(t, g.board[60] == 2 && !offers(&a, .Take_Back))

	// A corner shut off by its three neighbours.
	g.board = {}
	g.board[0], g.board[1], g.board[5], g.board[6] = 1, 2, 3, 4
	click(&a, .Cell, 0)
	expect(t, shows(&a, "boxed in"))
	click(&a, .Cell, 1)
	click(&a, .Cell, 0)
	click(&a, .Cell, 40)
	expect(t, a.held == 0 && shows(&a, "in the way"))

	// A line, and what the page is told about it.
	g.board = {}
	g.board[60] = 6
	for i in 0 ..< 4 {g.board[i] = 3} // the top row has five
	g.board[30] = 3
	click(&a, .Cell, 30)
	click(&a, .Cell, 4)
	expect(t, a.won == 5 && shows(&a, "That's 5.") && a.came == 0)
	expect(t, a.cleared == 5 && !a.lucky && a.sound == .Line && shows(&a, "Fyvinaro!"))
	piece, flags := cell_look(&a, 4, 0)
	expect(t, piece == 3 && flags == {.Gone})

	click(&a, .End)
	expect(t, shows(&a, "End it here, with 5?") && !g.over)
	click(&a, .Put_Down)
	expect(t, !a.asking)
	click(&a, .End)
	click(&a, .Really_End)
	expect(t, bool(g.over) && g.best == 5 && shows(&a, "yer best"))
	expect(t, a.sound == .Best && shows(&a, "Yer best yet: 5!"))
	click(&a, .New)
	expect(t, !g.over && g.score == 0 && g.best == 5 && g.played == 1)
}

// A line that landing pieces finish still shows every piece it took, the landed one too.
@(test)
lucky_lines_show_what_landed :: proc(t: ^testing.T) {
	found := 0
	for seed in 0 ..< 400 {
		a: App
		app_init(&a, 1)
		click(&a, .Play)
		g := &a.game
		g.seed = u64(seed)
		g.board = {}
		for i in 0 ..< 4 {g.board[i] = 3} // cell 4 finishes the top row
		g.board[60] = 6
		g.next = {3, 3, 3}
		click(&a, .Cell, 60)
		click(&a, .Cell, 50)
		if a.cleared == 0 {
			expect(t, a.sound == .Put)
			continue
		}
		found += 1
		expect(t, a.lucky && a.sound == .Line && shows(&a, "didn't even do that") && has(a.came, 4) == false)
		for i in 0 ..< 5 {
			piece, flags := cell_look(&a, i, 0)
			expect(t, piece == 3 && .Gone in flags)
		}
	}
	expect(t, found > 5)
}

@(test)
broken_saves_are_refused :: proc(t: ^testing.T) {
	g: Game
	expect(t, sound(&g))
	new_game(&g, 9)
	expect(t, sound(&g))
	good := g
	g.board[3] = COLOURS + 1
	expect(t, !sound(&g))
	g = good
	g.next[0] = 0
	expect(t, !sound(&g))
	g = good
	g.board = {}
	expect(t, !sound(&g))
	g = good
	g.can_undo = true // there is nothing to go back to
	expect(t, !sound(&g))
}

@(test)
the_page_tables_match :: proc(t: ^testing.T) {
	expect(t, strings.contains(PAGE, `const KIND = ["h1", "text", "stat", "good", "button", "next", "cheer"];`))
	expect(t, strings.contains(PAGE, `const SOUND = ["", "pick", "put", "blocked", "line", "back", "over", "best", "start"];`))
	expect_value(t, len(Sound), 9)
	expect(t, strings.contains(PAGE, `const FLAG = ["held", "open", "came", "gone"];`))
	expect_value(t, [?]int{int(Action.Take_Back), int(Action.New), int(Action.Put_Down), int(Action.Cell)}, [?]int{6, 9, 5, 4})
	expect(t, strings.contains(PAGE, `const KEYS = { t: 6, n: 9 }, PUT_DOWN = 5, CELL = 4;`))
	expect_value(t, strings.count(PAGE, `<g id="piece-`), COLOURS)
}
