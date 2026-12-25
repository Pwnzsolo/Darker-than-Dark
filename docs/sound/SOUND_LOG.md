# Sound log

Every file here is a **placeholder**, to be replaced with paid-plan ElevenLabs sounds. Nobody had listened to the code-made ones when this was written (2026-12-25).

- **Replacing one:** use the same file name, then change its row below. `docs/sound/SOUND_LIST.md` has the draft prompts.
- **Format:** MP3, mono, 44.1 kHz, 160 kbit/s. MP3 can add up to about 50 ms before the sound starts, depending on the player. If hits feel late in the game, export the final ones as Ogg, which has no such gap.
- **Level:** the loudest 50 ms aims for -14 dB, with the peak kept near -1.5 dB. Quiet cues such as footsteps are as loud as the hits, so set their volume in `Cues`.
- **Remaking the placeholders:** `python3 tools/sound/make_placeholders.py` writes the same sounds again. Give cue names to make only those. It overwrites files of the same name, so don't run it for cues that already have final sounds.

## From ElevenLabs, free plan (no commercial use, needs credit)

Source clip: `assets/sounds/source/elevenlabs_sword_hit.mp3`. Michael heard it on 2026-12-25 and likes the style.

- Prompt: "Heavy steel sword striking flesh and leather armor, single meaty thud with a short metallic edge, dry, close-mic"
- Model `eleven_text_to_sound_v3`, 0.8 seconds, prompt influence 0.5, loop off, 1 take, about 3 credits, 2026-12-25
- Generation `DN3lip1UG5lYNR5SeUYR` in flow `Si0zDxeObqAGMEqfnAx4`
- `hit_flesh_1` is that clip, trimmed and levelled. `hit_flesh_2` to `hit_flesh_4` are the same clip at 1.09, 0.92 and 0.85 times the pitch and speed.

A second clip, for `swing_light` (about 3 credits), came out as a low thump instead of a swish and isn't used.

## Files

| File | Made with | Seconds | Sound starts after (ms) | Peak dB | Loudest 50 ms dB |
|---|---|---|---|---|---|
| `swing_light_1.mp3` | Code | 0.32 | 13 | -3.1 | -14.4 |
| `swing_light_2.mp3` | Code | 0.34 | 11 | -2.6 | -14.4 |
| `swing_light_3.mp3` | Code | 0.35 | 13 | -2.9 | -14.5 |
| `swing_heavy_1.mp3` | Code | 0.66 | 43 | -4.6 | -14.4 |
| `swing_heavy_2.mp3` | Code | 0.65 | 28 | -4.3 | -14.5 |
| `swing_heavy_3.mp3` | Code | 0.65 | 23 | -4.2 | -14.5 |
| `bow_shot_1.mp3` | Code | 0.36 | 0 | -2.3 | -14.4 |
| `bow_shot_2.mp3` | Code | 0.36 | 0 | -2.2 | -14.4 |
| `bow_shot_3.mp3` | Code | 0.36 | 0 | -2.1 | -14.5 |
| `hit_flesh_1.mp3` | ElevenLabs, free plan | 0.46 | 12 | -2.0 | -15.5 |
| `hit_flesh_2.mp3` | ElevenLabs, free plan | 0.42 | 11 | -1.7 | -15.6 |
| `hit_flesh_3.mp3` | ElevenLabs, free plan | 0.50 | 13 | -1.9 | -15.5 |
| `hit_flesh_4.mp3` | ElevenLabs, free plan | 0.53 | 13 | -2.0 | -15.4 |
| `hit_bone_1.mp3` | Code | 0.35 | 0 | -1.9 | -16.1 |
| `hit_bone_2.mp3` | Code | 0.36 | 0 | -1.9 | -16.6 |
| `hit_bone_3.mp3` | Code | 0.36 | 0 | -2.0 | -14.8 |
| `hit_stone_1.mp3` | Code | 0.42 | 0 | -1.9 | -16.3 |
| `hit_stone_2.mp3` | Code | 0.40 | 0 | -1.9 | -14.9 |
| `hit_stone_3.mp3` | Code | 0.38 | 0 | -2.0 | -15.7 |
| `hit_slime_1.mp3` | Code | 0.33 | 0 | -5.9 | -14.4 |
| `hit_slime_2.mp3` | Code | 0.34 | 0 | -3.8 | -14.4 |
| `hit_slime_3.mp3` | Code | 0.26 | 0 | -7.1 | -14.4 |
| `hit_ghost_1.mp3` | Code | 0.60 | 0 | -4.5 | -14.5 |
| `hit_ghost_2.mp3` | Code | 0.60 | 0 | -4.2 | -14.4 |
| `block_1.mp3` | Code | 0.36 | 0 | -3.8 | -14.4 |
| `block_2.mp3` | Code | 0.37 | 0 | -4.1 | -14.4 |
| `block_3.mp3` | Code | 0.38 | 0 | -2.9 | -14.4 |
| `perfect_block_1.mp3` | Code | 1.20 | 0 | -5.1 | -14.4 |
| `perfect_block_2.mp3` | Code | 1.20 | 0 | -5.4 | -14.4 |
| `guard_break_1.mp3` | Code | 0.83 | 0 | -4.9 | -14.5 |
| `guard_break_2.mp3` | Code | 0.79 | 0 | -2.9 | -14.5 |
| `knocked_down_1.mp3` | Code | 0.50 | 0 | -4.1 | -14.4 |
| `knocked_down_2.mp3` | Code | 0.54 | 0 | -4.8 | -14.4 |
| `slammed_1.mp3` | Code | 0.85 | 0 | -4.0 | -14.4 |
| `slammed_2.mp3` | Code | 0.82 | 0 | -4.6 | -14.5 |
| `shoved_1.mp3` | Code | 0.32 | 0 | -4.5 | -14.4 |
| `shoved_2.mp3` | Code | 0.31 | 0 | -5.4 | -14.4 |
| `rooted_1.mp3` | Code | 0.94 | 3 | -3.3 | -14.4 |
| `backstab_1.mp3` | Code | 0.41 | 17 | -4.5 | -14.4 |
| `backstab_2.mp3` | Code | 0.41 | 19 | -3.3 | -14.4 |
| `wind_up_1.mp3` | Code | 0.75 | 0 | -1.9 | -15.8 |
| `wind_up_2.mp3` | Code | 0.75 | 0 | -2.3 | -14.4 |
| `step_stone_1.mp3` | Code | 0.20 | 0 | -2.0 | -18.0 |
| `step_stone_2.mp3` | Code | 0.20 | 0 | -1.9 | -15.4 |
| `step_stone_3.mp3` | Code | 0.21 | 0 | -2.0 | -16.6 |
| `step_stone_4.mp3` | Code | 0.23 | 0 | -2.0 | -15.8 |
| `step_stone_5.mp3` | Code | 0.21 | 0 | -1.9 | -15.6 |
| `step_stone_6.mp3` | Code | 0.22 | 0 | -2.0 | -16.7 |
| `step_wood_1.mp3` | Code | 0.30 | 0 | -2.5 | -14.4 |
| `step_wood_2.mp3` | Code | 0.30 | 0 | -5.6 | -14.4 |
| `step_wood_3.mp3` | Code | 0.31 | 0 | -3.6 | -14.4 |
| `step_wood_4.mp3` | Code | 0.30 | 0 | -4.0 | -14.4 |
| `step_wood_5.mp3` | Code | 0.31 | 0 | -4.5 | -14.4 |
| `step_wood_6.mp3` | Code | 0.29 | 0 | -3.7 | -14.4 |
| `step_carpet_1.mp3` | Code | 0.26 | 0 | -2.0 | -14.4 |
| `step_carpet_2.mp3` | Code | 0.25 | 0 | -4.6 | -14.4 |
| `step_carpet_3.mp3` | Code | 0.26 | 0 | -4.0 | -14.4 |
| `step_carpet_4.mp3` | Code | 0.26 | 0 | -4.9 | -14.5 |
| `step_grass_1.mp3` | Code | 0.26 | 0 | -4.2 | -14.5 |
| `step_grass_2.mp3` | Code | 0.27 | 0 | -4.3 | -14.5 |
| `step_grass_3.mp3` | Code | 0.26 | 0 | -3.8 | -14.4 |
| `step_grass_4.mp3` | Code | 0.27 | 0 | -2.8 | -14.4 |
| `step_armour_1.mp3` | Code | 0.34 | 0 | -2.9 | -14.4 |
| `step_armour_2.mp3` | Code | 0.31 | 0 | -2.2 | -14.4 |
| `step_armour_3.mp3` | Code | 0.31 | 0 | -2.2 | -14.4 |
| `step_armour_4.mp3` | Code | 0.34 | 0 | -2.6 | -14.4 |
