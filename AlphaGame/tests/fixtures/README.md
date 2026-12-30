# Native campaign witnesses

`campaign-base.json`, `campaign-market.json`, `campaign-roof.json`, and
`campaign-garden.json` contain lists of independent attempts. Each row names a
room `id`, an optional `case`, ordered `commands`, a terminal `phase` (`clear`
or `miss`), its exact `tick`, and an optional expected `reason`.
Each command is `[tick, verb, ...args]`. Commands sharing a tick are passed in
array order as one batch. In L30 these labels only order the input; its actual
clock and terminal tick are always zero. The witnesses show possible outcomes,
not the only allowed solutions.

Run from the checkout using the pinned Godot console executable:

```powershell
$godot = '..\GodotTools\versions\4.5.1-stable\editor\Godot_v4.5.1-stable_win64_console.exe'
& $godot --headless --path .\AlphaGame --script res://tests/verify_campaign.gd
```

With the project's runtime assets already imported, run the optional full route
smoke in the actual game shell:

```powershell
& $godot --headless --disable-render-loop --fixed-fps 60 --path .\AlphaGame `
  --script res://tests/verify_campaign.gd -- --shell --transient
```

This second command supplies the resolved intents to Flow and lets normal
physics callbacks consume them. It checks deliberate Next/Finish, including the
gift gate, without using a real save profile. It is not a pointer, audio, or
browser test.
