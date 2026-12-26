#+build !js
package fyvinaro

@(require) import "core:fmt"
@(require) import "core:slice"
@(require) import "core:testing"

// Two bots, to see how hard the comb is. Not part of the usual tests:
//   odin test odin -o:speed -define:BOT=true -define:COLOURS=6 -define:ODIN_TEST_NAMES=fyvinaro.measure
BOT :: #config(BOT, false)

// How promising a board is: windows of five with only one colour in them, more so the fuller.
@(private = "file")
promise :: proc(b: ^Board, windows: [][LINE]int) -> (sum: int) {
	for w in windows {
		n, colour := 0, u8(EMPTY)
		for c in w {
			v := b[c]
			if v == EMPTY {continue}
			if colour != EMPTY && v != colour {n = 0; break}
			colour = v
			n += 1
		}
		sum += n * n * n
	}
	return
}

when BOT {
	@(test)
	measure :: proc(t: ^testing.T) {
		windows: [dynamic][LINE]int
		defer delete(windows)
		for c in 0 ..< CELLS {
			q, r := place_of(c)
			for a in AXES {
				w: [LINE]int
				ok := true
				for i in 0 ..< LINE {
					w[i] = cell_at(q + i * a.x, r + i * a.y)
					ok &&= w[i] >= 0
				}
				if ok {append(&windows, w)}
			}
		}
		GAMES :: 40
		LONG :: 1500
		for careful in ([2]bool{false, true}) {
			scores, turns: [GAMES]int
			seed: u64 = 77
			for i in 0 ..< GAMES {
				g: Game
				new_game(&g, u64(i + 1))
				for !g.over && turns[i] < LONG {
					best, from, to := min(int), -1, -1
					for c in 0 ..< CELLS {
						if g.board[c] == EMPTY {continue}
						open := reach(&g.board, c)
						for d in 0 ..< CELLS {
							if !has(open, d) {continue}
							v := rand(&seed, 1000)
							if careful {
								b := g.board
								b[d], b[c] = b[c], EMPTY
								v = promise(&b, windows[:]) * 10 + rand(&seed, 10) + (lines(&b) != 0 ? 100000 : 0)
							}
							if v > best {best, from, to = v, c, d}
						}
					}
					if from < 0 {break}
					move(&g, from, to)
					turns[i] += 1
				}
				scores[i] = int(g.score)
			}
			slice.sort(scores[:])
			slice.sort(turns[:])
			fmt.printfln("colours %d, landing %d, %s: score median %d (low %d, high %d), turns median %d (low %d, high %d)", COLOURS, LAND, careful ? "careful" : "random ",
				scores[GAMES / 2], scores[GAMES / 10], scores[GAMES - 1], turns[GAMES / 2], turns[GAMES / 10], turns[GAMES - 1])
		}
	}
}
