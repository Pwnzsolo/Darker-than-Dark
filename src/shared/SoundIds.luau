--!strict
-- Our own uploaded sounds: cue name (shared/Cues) -> asset ids, one for each take. A cue that isn't here plays its
-- stand-in. What to make and the prompts: docs/specs/SPEC_SOUND.md; every id also goes in assets/ASSETS.md.
local ids: { [string]: { string } } = {}
return table.freeze(ids)
