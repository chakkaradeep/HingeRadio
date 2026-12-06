# MUTING on the volume wheel: the mute click — short design

Supersedes the Where, How, Look, Kept and VoiceOver parts of `2026-12-05-muting-design.md`. The rule in `mix` stays.

## Why

With MUTING as a tappable lamp, one of the three lamps could be tapped and two could not, and that was
confusing. The owner asked for muting to be "one click before turn off" on the volume wheel instead,
with haptics strong enough that a person knows by feel that they are there.

## What

- **The mute step.** The first step of the VOLUME wheel above OFF is muting. Turning down: louder
  steps, then the mute step, then the click to OFF. In the mute step the radio is on, the static and
  the whistle between stations are silent, and so is the station: the step is a true mute. Above
  the step, the sound is back.
- **Wide.** The step is twice a normal volume step: from the on click (`wheelOnFrom` 0.15) up to
  0.25. There is no soft tick inside it.
- **Feel going in (from above).** A double knock: two sharp taps at full strength about 70 ms apart
  (Core Haptics), with a double click sound. Nothing else on the radio feels like it.
- **Feel coming out (upwards).** One heavy knock, with the firm stop sound.
- **Switching on or off at the step.** The power click, as now (the power click wins). Switched on
  into the step, the lit MUTING lamp says where you are.
- **Look.** The MUTING lamp is a plain light like POWER and TUNED: amber while the wheel is in the
  mute step (so only with the radio on), label in ink when lit and grey otherwise. No lamp can be
  tapped. On the VOLUME scale the track between the on click and the top of the step is amber.
- **VoiceOver.** The volume wheel's value says "Muting" in the step ("Muting, 20 percent"). Its
  adjust steps of 0.1 reach the step on the way down.
- **Kept?** Not on its own any more: the radio opens switched off, and muting is wherever the wheel
  is. The setting saved by the tappable lamp (`HingeRadioMuting`) is removed at launch, as the old
  band setting is.

## Approaches considered

1. **Mute click on the volume wheel** (chosen by the owner): every lamp is then for show only; muting
   lives on the control that already means "quieter, then off".
2. MUTING as a key beside the + key: a clear rule, but the folded outer screen has no key row.
3. POWER tappable too: smaller, but TUNED stays the odd one out.

At first a station still played quietly in the step. On the phone the owner found that did not feel like muting and asked for it to mute all the time, for consistency: the step now silences the station too.

## Left to the builder

- The Core Haptics pattern details (sharpness, the second tap's timing within 60-80 ms) and the
  fallback where Core Haptics is not available (two heavy impacts).
- How the double click sound is scheduled.
- The amber band's thickness on the scale.
