# Design

## The user's (December 25, 2026)

- "Fyvinaro is like MapleTop Softwares No Mess 3.1 game for the palm pilot, but on a hex grid."
- The name is just Fyvinaro, with no "of SPLORR!!".
- December 26, 2026, after playing it: "looks good, but needs more pomp and ceremony when making 5 in a row. also needs some sounds. but the game is solidly there."

## From NoMess, by way of a web clone's rules

- Move one piece a turn to an empty cell it can reach without passing over others.
- Five or more alike in a line go away. A move that clears nothing brings down the next pieces, which are shown beforehand.

## The agent's, told to the user and open to change

- A comb of 61 cells, five to a side. Lines run three ways.
- **Six colours**, three pieces landing at a time, six to start with. Measured with `odin/bot_test.odin` over 40 games each: a simple careful bot lasts about 55 turns with seven colours and 82 with six; with five or four its games ran too long to finish measuring. Random moves last 19 turns whatever the number.
- The score is the pieces cleared times one more for each past four: 5, 12, 21, 32, 45.
- One move can be taken back. The same move again brings the same pieces down in the same places.
- Ending a game early counts its score. Best and games finished are kept.
- Each colour has its own shape.
- One difficulty, and none of NoMess's Cookies mode (bombs and jokers).
- The fuss over a line: its pieces go off in turn with a rising note each, then a fanfare; a hop runs through the rest, and the words and points go up over the comb. Six or more bring confetti, more for each piece. A new best gets its own. The next move never has to wait for any of it, and it is only words for anybody who asks for reduced motion.
- Sounds for picking up, putting down, no way through, taking back, starting and ending, all made in the page. M or the link at the bottom turns them off. No music.
- All wording.
