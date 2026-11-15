# glazewm (Windows)

GlazeWM, Zebar, tacky-borders, and AutoTile config. Link from the repo root:

```powershell
.\stow-win.ps1 --target "$HOME" glazewm
```

For AutoTile setup and commands, see [its README](.glzr/autotile/README.md).

## GlazeWM Profiles

The default config is `.glzr/glazewm/config.yaml`. Keep extra profiles next to
it (for example `config-work.yaml`) and use `GLAZEWM_CONFIG_PATH` to choose the
default config:

```powershell
[Environment]::SetEnvironmentVariable("GLAZEWM_CONFIG_PATH", "$HOME\.glzr\glazewm\config-work.yaml", "User")
```

Restart GlazeWM after changing the environment variable. To test a config
without changing the default, pass it at startup:

```powershell
glazewm.exe start --config="C:\path\to\config-work.yaml"
```

## Companions

[companions.ps1](.glzr/glazewm/companions.ps1) starts and stops Zebar and
tacky-borders from GlazeWM. GlazeWM owns both: startup replaces running
instances, and shutdown stops every instance from their configured executables.

## Zebar Colors

Colors are generic palette roles in the `:root` block of
[styles.css](.glzr/zebar/reus/styles.css):
`--bg`, `--bg-elevated`, `--fg`, `--fg-muted`, `--fg-subtle`, `--primary`,
`--secondary`, `--accent`, `--surface`, `--surface-hover`, `--surface-active`,
`--border`, `--danger`, and `--danger-strong`. `--accent` controls both the
clock background and focused/hovered workspace highlight.

Theme files override only these roles and load after `styles.css` in
[with-glazewm.html](.glzr/zebar/reus/with-glazewm.html). Change or remove the
theme `<link>` to switch themes:

- [purple-theme.css](.glzr/zebar/reus/purple-theme.css) - cold purple matched to
  the tacky-borders colors, with coral warnings; keeps the original bar
  background.

The bar shows the C: drive summary; clicking it lists all disks. Click the
network indicator for receive/transmit rates, or the date for a month calendar.

Restart Zebar after installing new fonts.

## tacky-borders

Config lives at [.glzr/tacky-borders/config.yaml](.glzr/tacky-borders/config.yaml).
`companions.ps1` sets `TACKY_BORDERS_CONFIG_HOME` before starting tacky-borders.
Set the variable in the shell before running CLI commands:

```powershell
$env:TACKY_BORDERS_CONFIG_HOME = "$HOME\.glzr\tacky-borders"
& "$HOME\apps\tacky-borders\tacky-borders.exe" get-state
```
