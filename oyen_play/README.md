# Oyen play

Interactive Oyen, Momo and Tobi, artboard `Oyen Play`, 1280 x 720. Local only: `rive.yaml` has no push target.

| Do | Button | Keyboard |
| --- | --- | --- |
| Change character | Purple face, top left. It shows who comes next | C |
| Walk left or right | Blue arrows: tap for a step, hold to keep going | Left / Right, or A / D |
| Run | Orange button: turtle walks, rabbit runs | Tap Left / Right twice and hold the second one, or Shift to switch |
| Run even faster | Tap the two blue arrows in turn, quickly. Quicker taps, more speed | Left, Right, Left, Right, or A, D, A, D |
| Slide in a crouch while moving, duck while standing | Pink down | Down, or S |
| Jump | Green up | Space, Up, or W |
| Turn him round | Drag him left or right. Let go in full swing and he spins on | |
| Make him dizzy | Spin him hard, or round and round for long | |
| Tickle him (giggle) | Tap him | |
| Make him look | Move the cursor | |
| Go to the racing arena | Red flag button, top left | R |
| Sound on or off | Purple speaker, top left | M |

The pet on screen hops out at the top and the next one drops in. All three share the same moves.

Let go while running and he slides to a stop. After 5 seconds of running he tires, slows, stops, takes four heavy breaths and one deep breath. The controls work again after that.

The orange button always wins: pressing it while he runs makes him walk. When the taps stop, he stops within about a second.

A hard spin ends in a dizzy scene of about 5 seconds: he staggers, stars circle his head, then he shakes it off (`FLICK`, `DIZZY_SPEED`, `DIZZY_TURNS`, `DIZZY_TIME`).

Tapping left and right in turn keeps the way he was going, or the first arrow tapped if he stood still. About 4 seconds at that speed wears him out: he slows, sinks onto one knee, then the other, and catches himself on his hands. He pants eight times on hands and knees and takes two deep breaths. Then he puts one foot forward, a hand on that knee, pushes up, brings the other foot beside it and faces us again. Tune it with `DASH`, `DASH_LIMIT`, `ALTERNATE`, `KNEEL_BREATHS` and `KNEEL_DEEP`. The poses are the keys in `DROP` and `STAND`: hips, knees, feet and hands, each with its time.

The shadow spreads when he lands and shrinks when he leaves the ground, in each stride and in jumps.

The field has its own tune, and sounds for steps, jumps, landings, braking, spinning, dizziness, panting and giggling (`hear`).

Left alone, he plays idle actions in random order: giggle, wink, look around, silly face, smile, pout, wave, wiggle, yawn, surprise. Any button stops them. He breathes the whole time. Every mouth morphs into the next.

## The race

| Do | Button | Keyboard |
| --- | --- | --- |
| Pick a racer | Tap Oyen, Momo or Tobi | Left / Right, then Space or Enter |
| Pick a level: Easy, Medium, Hard, World class | Coloured buttons under the title | 1 to 4, or Up / Down |
| Sound on or off | Purple speaker, top left | M |
| Start: 3, 2, 1, GO! | PLAY | Space or Enter |
| Run | Tap the left and right arrows in turn | Left, Right, or A, D |
| Race again, after the end | Orange round arrow | Space or Enter |
| Back to the field | Green house, top left | Esc |

The player runs in the front lane, the other two behind. The same arrow twice counts for half.

- About 1 tap a second walks, 3 runs, 7 sprints (`TEMPO`).
- Sprinting empties the energy bar in about 6 seconds (`ENERGY`). Running fills it slowly, walking or standing fills it faster (`REFILL_RUN`, `REFILL_WALK`).
- Empty bar: he kneels, breathes and stands up again, in a shorter version than in the field (`RACE_BREATHS`, `RACE_DEEP`).
- Each rival gets a random strength within the range of the chosen level (`LEVELS`). They save energy too, but on the lower levels sometimes forget and have to rest. One who is far ahead takes it easier, except at World class.
- The racer that is marked gets a red arrow, a thick white rim and light rising from his disc.
- The board at the top right shows each racer's clock while he runs, best on top. The track has four marks, a quarter of the way each (`QUARTERS`). The red number is how far he was behind the first one at the last mark.
- When the first racer crosses the line, the race pauses for 6.6 seconds and a frame shows the finish: in slow motion from the side, then close up, then from the front (`PHOTO`). The clock stops meanwhile. The last two pictures are posed: the others are put just behind him, wherever they were in the race.
- The end screen shows place and time under each racer. The race stops before the last ones are home: the rivals finish out of sight, and a player who has not finished gets a time worked out from his average speed (`settle`).
- Winning and losing each have a fanfare and a tune of their own.
- A race lasts about 17 to 35 seconds (`LENGTH`). Wins in simulated races, 4 for each box:

| | 2 taps a second | 3 | 4 | Sprint, long rests | Sprint, short rests |
| --- | --- | --- | --- | --- | --- |
| Easy | 1 | 4 | 4 | 4 | not run |
| Medium | 0 | 1 | 3 | 4 | not run |
| Hard | 0 | 0 | 0 | 2 | 4 |
| World class | 0 | 0 | 0 | 0 | 3 |

## Files

- `oyen.luau`: behaviour and poses. Speeds, tiredness and jump height are at the top; idle actions are in `ACTS`.
- `tools/build_play.py`: wires the script to the rig and draws the buttons. Edit this, not `scene.rml`.
- `tools/arena.py`: the arena, crowd, tips, signs and race buttons.
- `tools/rim.py`: the white rim. It copies the outline of each rig with its joints and keys, so the rim follows every pose.
- `tools/sounds.py`: makes all music and effects in `sounds/` from scratch (no samples, needs ffmpeg). Run it after changing a tune. Lengths of the tunes are repeated in `oyen.luau` (`TUNES`).
- `Nunito-Black.ttf`: the font of the signs (open licence, SIL OFL).
- `tools/play.sh`: plays key presses headless and tiles screenshots.
- `../oyen_run_slide/tools/face.py`: glasses and his 13 original mouths. `stance.py` there: hands and knees coming round to the front, and wide arms.
- `../oyen_run_slide/tools/friends.py`: what only Momo and Tobi need (eyelids, lashes, tie, collar, ears, stripes).
- Uses `../oyen_adventure/tools`, `../oyen_run_slide`, `../momo_base` and `../tobi_base`, so keep the five folders together.
- A build takes about 20 seconds. Ids of Momo's rig start at 10000, Tobi's at 20000.

```
python3 tools/build_play.py
rive . --verify
rive .
```
