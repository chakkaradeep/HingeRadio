> **Superseded** by `2026-12-05-mute-click-design.md`. Only "The how, as decided" (the `mix` rule) still stands; the tappable lamp, "Kept" and the VoiceOver button below no longer do.

# MUTING: quiet between stations — short design

## Why

The owner wants the radio quiet while searching for a station. Between stations the app plays its
own static at about a quarter of the set volume (`Mix.swift`: 0.015 + 0.24 under no station), a
tuning whistle near each station, and a faint hiss under a tuned station. That noise is what they
want gone, not the stations.

## What

A MUTING switch, as hi-fi tuners had ("interstation muting"): with it on, the static and the whistle
are silent, and a station fades in as the needle reaches it, as it does now. The wheels' ticks and
the lock click stay, so tuning still feels and sounds alive.

- **Where.** A third lamp after POWER and TUNED, labelled MUTING, on every face that shows the lamps:
  the flex dial, flat, and the standby face (book, tent, shut).
- **How.** A tap on the MUTING lamp or its label switches it. The tap area is at least 44 pt.
- **Look.** An amber lamp, lit while muting is on and the radio is on. Switched off, the radio's
  lamps are all dark; the MUTING label stays ink (not muted grey) while muting is on, so the setting
  can be read with the radio off too. A tap works with the radio off as well.
- **Kept.** The setting is remembered between launches. It starts off on a new install, so the radio
  keeps its static until the person chooses otherwise.
- **VoiceOver.** The lamp is a button, "Muting", value "on" or "off", double-tap to switch.

## Goals, non-goals

- Goal: no static and no whistle with MUTING on, on every face, in every pose.
- Not a mute of the station. Nothing changes for a tuned station except the faint hiss under it,
  which also goes.
- Not on the lock screen or in Control Center.

## Approaches considered

1. **MUTING switch** (chosen by the owner): matches how real radios solved it; static stays for
   those who like it; the lit lamp says why the radio is silent between stations.
2. Always quieter static, no control: simplest, but always on and never silent.
3. Silent only while a finger moves the tuning wheel: no control, but the static is back as soon as
   the needle rests between stations.

## The how, as decided

- The rule lives in RadioCore's `mix(...)`: a `muting` input that sets the static and the whistle
  to 0, tested there.
- The remembered setting sits beside the dial memory (UserDefaults), read at launch.

## Left to the builder

- The amber colour (beside `Face.lampRed` and `Face.lampGreen`).
- Fitting three lamps where two fit now: on the narrowest faces (book standby, flex at the smallest
  width) the three must stay on one line; the station dots on the folded face already drop under
  the lamps when the row is full.
- The exact accessibility hint wording.
