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

Temporary workaround for [zebar#285](https://github.com/glzr-io/zebar/issues/285)
(fixed on master, not in 3.3.1): the script also kills Zebar's child processes
(WebView2 and widget helpers such as `gpu-sampler.ps1`) and waits for port 6124
to free, so Zebar restarts cleanly after `alt+shift+e`. Remove it once a release
containing the fix is installed.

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

The bar shows the C: drive summary; clicking it lists all disks plus cloud storage quotas (for example OneDrive) reported to Windows by sync providers. Click the
network indicator for receive/transmit rates, or the date for a month calendar.

The GPU indicator shows the busiest adapter's 3D load; click it for per-adapter memory use. GPU sampling is shared by all bars, and cloud quota results are cached for 60 seconds.

Open the clock's Singularity panel and hold **Shut Down** for three seconds with the mouse, touch, or Space/Enter. The button fills and its power ring completes; releasing early cancels the hold. Save your work first. Press **Escape** during the animation to cancel. The sequence captures screens locally, uses gray impact frames, and dispatches a non-forced Windows shutdown only after black. Open the eye toggle (**Preview**) to run the same animation without dispatching shutdown. The black hole centers on the monitor under the cursor. The WPF renderer is compiled once and cached in `%LOCALAPPDATA%\singularity-shutdown`.

Expand Gargantua to cover its monitor; bars on the other monitors show black. Click any black overlay or press **Escape** to close it. If the originating bar stops responding, the overlays clear within about six seconds.

Drag across calendar days to select an inclusive range with a rounded live border and day counts. A dot marks today's date, including within a selection. Business days are Monday–Friday; holidays are not excluded. The panel expands below the calendar on selection or when clicking its chevron. Use the start/end date pickers there for ranges spanning multiple months; month navigation preserves selection. Keyboard users can select a day with Enter/Space and Shift-select another day to extend the range. Use **Clear** or click any highlighted day to reset the selection; dragging from a highlighted day starts a new range.

Restart Zebar after installing new fonts.

## tacky-borders

Config lives at [.glzr/tacky-borders/config.yaml](.glzr/tacky-borders/config.yaml).
It uses the Legacy rendering backend; see the [desktop freeze investigation](.glzr/tacky-borders/README.md) for why.
`companions.ps1` sets `TACKY_BORDERS_CONFIG_HOME` before starting tacky-borders.
Set the variable in the shell before running CLI commands:

```powershell
$env:TACKY_BORDERS_CONFIG_HOME = "$HOME\.glzr\tacky-borders"
& "$HOME\apps\tacky-borders\tacky-borders.exe" get-state
```
