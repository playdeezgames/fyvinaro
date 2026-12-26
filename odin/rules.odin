package fyvinaro

import "core:math/bits"

// The pure game: pieces of several colours on a honeycomb. Move one a turn, along empty cells
// that touch. Five or more alike in a line go away and score. A move that clears nothing brings
// the next pieces down on cells picked at random. When the comb is full it's over. No text, no
// drawing.

RADIUS :: 4
CELLS :: 61
COLOURS :: #config(COLOURS, 6)
LINE :: 5
LAND :: #config(LAND, 3) // how many come down at a time
START :: 6
EMPTY :: 0 // a cell holds EMPTY or a colour from 1

Set :: distinct u64 // cells, one bit each
ALL :: Set(1) << CELLS - 1

AXES := [3][2]int{{1, 0}, {0, 1}, {1, -1}}

Board :: [CELLS]u8

// Everything a move changes, kept so that one can be taken back.
State :: struct {
	seed:  u64, // where the pieces come from; taking a move back takes this back too
	score: i32,
	board: Board,
	next:  [LAND]u8,
}

// Saved as plain bytes.
Game :: struct {
	using now: State,
	before:    State,
	can_undo:  b32,
	playing:   b32, // there is a game
	over:      b32,
	best:      i32,
	played:    i32, // games finished
}

count :: proc(s: Set) -> int {return int(bits.count_ones(u64(s)))}
has :: proc(s: Set, cell: int) -> bool {return cell >= 0 && cell < CELLS && s & (1 << uint(cell)) != 0}

// Cells are numbered along the rows from the top left. q goes right; r down and to the right.
cell_at :: proc(q, r: int) -> int {
	if max(abs(q), abs(r), abs(q + r)) > RADIUS {return -1}
	n := 0
	for row in -RADIUS ..< r {n += 2 * RADIUS + 1 - abs(row)}
	return n + q - max(-RADIUS, -RADIUS - r)
}

place_of :: proc(cell: int) -> (q, r: int) {
	left := cell
	for row in -RADIUS ..= RADIUS {
		wide := 2 * RADIUS + 1 - abs(row)
		if left < wide {return max(-RADIUS, -RADIUS - row) + left, row}
		left -= wide
	}
	return
}

empties :: proc(b: ^Board) -> (s: Set) {
	for v, c in b {
		if v == EMPTY {s |= 1 << uint(c)}
	}
	return
}

// The empty cells the piece at `from` can get to.
reach :: proc(b: ^Board, from: int) -> Set {
	open := empties(b)
	seen: Set
	edge: [CELLS + 1]int
	edge[0] = from
	for i, n := 0, 1; i < n; i += 1 {
		q, r := place_of(edge[i])
		for a in AXES {
			for way in ([2]int{1, -1}) {
				c := cell_at(q + way * a.x, r + way * a.y)
				if has(open &~ seen, c) {
					seen |= 1 << uint(c)
					edge[n] = c
					n += 1
				}
			}
		}
	}
	return seen
}

// Every piece that is in a line of LINE or more of its colour.
lines :: proc(b: ^Board) -> (s: Set) {
	for v, c in b {
		if v == EMPTY {continue}
		q, r := place_of(c)
		for a in AXES {
			back := cell_at(q - a.x, r - a.y)
			if back >= 0 && b[back] == v {continue} // counted from its first piece
			run := Set(1) << uint(c)
			for i := 1;; i += 1 {
				o := cell_at(q + i * a.x, r + i * a.y)
				if o < 0 || b[o] != v {break}
				run |= 1 << uint(o)
			}
			if count(run) >= LINE {s |= run}
		}
	}
	return
}

// Five are worth 5, six 12, seven 21, and a cross of two fives 45: more at once is better.
worth :: proc(pieces: int) -> int {return pieces * (pieces - LINE + 1)}

@(private)
rand :: proc(seed: ^u64, n: int) -> int {
	seed^ += 0x9E3779B97F4A7C15
	z := seed^
	z = (z ~ (z >> 30)) * 0xBF58476D1CE4E5B9
	z = (z ~ (z >> 27)) * 0x94D049BB133111EB
	return int((z ~ (z >> 31)) % u64(n))
}

@(private = "file")
drop :: proc(s: ^State, piece: u8) -> bool {
	open := empties(&s.board)
	if open == 0 {return false}
	skip := rand(&s.seed, count(open))
	for c in 0 ..< CELLS {
		if !has(open, c) {continue}
		if skip == 0 {
			s.board[c] = piece
			break
		}
		skip -= 1
	}
	return true
}

@(private = "file")
draw_next :: proc(s: ^State) {
	for &n in s.next {n = u8(1 + rand(&s.seed, COLOURS))}
}

@(private = "file")
clear_lines :: proc(s: ^State, ghosts: ^Board) -> Set {
	gone := lines(&s.board)
	for c in 0 ..< CELLS {
		if !has(gone, c) {continue}
		if ghosts != nil {ghosts[c] = s.board[c]}
		s.board[c] = EMPTY
	}
	if gone != 0 {s.score += i32(worth(count(gone)))}
	return gone
}

new_game :: proc(g: ^Game, seed: u64) {
	g.now = {seed = seed}
	g.before = {}
	g.can_undo, g.over = false, false
	g.playing = true
	for _ in 0 ..< START {drop(&g.now, u8(1 + rand(&g.seed, COLOURS)))}
	draw_next(&g.now)
}

can_move :: proc(g: ^Game, from, to: int) -> bool {
	return bool(g.playing) && !g.over && from >= 0 && from < CELLS && g.board[from] != EMPTY && has(reach(&g.board, from), to)
}

// Says which cells were cleared, and in `ghosts` what was on them.
move :: proc(g: ^Game, from, to: int, ghosts: ^Board = nil) -> (gone: Set, ok: bool) {
	if !can_move(g, from, to) {return}
	g.before = g.now
	g.can_undo = true
	g.board[to], g.board[from] = g.board[from], EMPTY
	gone = clear_lines(&g.now, ghosts)
	if gone == 0 || empties(&g.board) == ALL { // never leaves nothing to move
		for n in g.next {drop(&g.now, n)}
		draw_next(&g.now)
		gone |= clear_lines(&g.now, ghosts)
		if empties(&g.board) == 0 {finish(g)}
	}
	return gone, true
}

take_back :: proc(g: ^Game) -> bool {
	if !g.can_undo || g.over {return false}
	g.now = g.before
	g.can_undo = false
	return true
}

// The comb is full, or the player has had enough.
finish :: proc(g: ^Game) {
	if !g.playing || g.over {return}
	g.over = true
	g.can_undo = false
	g.played += 1
	g.best = max(g.best, g.score)
}

@(private = "file")
sound_state :: proc(s: ^State) -> bool {
	for v in s.board {if v > COLOURS {return false}}
	for v in s.next {if v < 1 || v > COLOURS {return false}}
	return s.score >= 0
}

// Whether kept bytes make a real game.
sound :: proc(g: ^Game) -> bool {
	if g.best < 0 || g.played < 0 {return false}
	if !g.playing {return true}
	if g.can_undo && !sound_state(&g.before) {return false}
	return sound_state(&g.now) && empties(&g.board) != ALL && (bool(g.over) || empties(&g.board) != 0)
}
