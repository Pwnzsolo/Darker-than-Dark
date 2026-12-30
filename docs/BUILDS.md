# Builds

Playable builds are numbered `Lewter-<major>.<minor>.rbxl` and live in `build\` (git-ignored). Every build Michael is
asked to play gets the next number and a row here. The highest number is the one to play. Major goes up when Michael
says a stage is finished. Files made before 1.1 keep their old names and are kept only as history.

| Version | Date | Branch | What is in it | Known gaps |
|---|---|---|---|---|
| 1.1 | 2026-12-25 | `claude/sound-cues` (3531e21) | Three floors, all five classes, talents and choosing abilities, stalls, parties and the queue, the first 66 placeholder sounds. Was `lewter-everything.rbxl` | Fights not tested in this combined version; abilities never used with a second player |
| 1.2 | 2026-12-25 | `claude/party-pvp` | Everything in 1.1, plus fairer fights between players (D-047), visible shields, health bars over teammates, loot clicks that no longer get lost, and progress saving (D-046), which only lasts while the server runs until the game is published | Tested with two players on one PC only (T-060); saving never tried on real DataStores; not tested on touch or with three or more players |
| 1.3 | 2026-12-29 | `claude/project-thread-ruxvrr` | Everything in 1.2 (sounds and fairer fights between players included), plus the Necromancer, Paladin and Shadow Knight (D-048), the closing darkness and floor bosses (D-049), shrines, bringing a teammate back, trapped and mimic chests (D-050), merchant and daily quests (D-053), The Old Cellars, emotes, the trophy wall and the Halloween mansion (D-056 to D-058). Trading (D-054) is in it but switched off | Opens and starts in Studio without script errors; village, both dungeon entrances and the Halloween decorations looked at alone. None of the new things has been played. New sounds are stand-ins |
| 1.4 | 2026-12-29 | `claude/project-thread-ob2qk0` | Everything in 1.3, plus our own ElevenLabs sounds for every cue: 322 files, uploaded to Roblox. They replace the 66 placeholders and the stand-ins | Opens and starts in Studio without script errors, and all 322 sounds load. Checked alone in the village only, by log: nobody has heard the sounds in the game yet, so loudness, timing and how they mix are unknown. Roblox was still reviewing 93 of the files when they went up. None of the new things in 1.3 has been played |
