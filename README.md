# dotfiles

Personal dotfiles managed with GNU Stow.

[Prerequisites](prerequisits.md)

## Layout

Each top-level directory is a Stow package. Run commands from this repo root and
target `$HOME`.

- `agents` - AI coding agents config: instructions, skills, agents
- `pwsh` - PowerShell config and scripts
- `windows-terminal` - Windows Terminal config
- `zsh` - Zsh and Oh My Zsh config
- `aerospace` - macOS-only Aerospace config
- `glazewm` - Windows-only GlazeWM and Zebar config

## Link

Preview first. This shows what Stow would create, skip, or complain about
without changing anything:

```sh
stow --simulate --verbose --target "$HOME" zsh
```

Link common config:

```sh
stow --target "$HOME" zsh
```

Link platform-specific config:

```sh
# macOS
stow --target "$HOME" aerospace
```

For **Windows** GlazeWM, use the PowerShell Stow helper so links are visible to
Windows apps:

```powershell
.\stow-win.ps1 --simulate --verbose --target "$HOME" glazewm
.\stow-win.ps1 --target "$HOME" glazewm
```

From another directory, pass the repo path explicitly:

```powershell
D:\dev\dotfiles\stow-win.ps1 --dir "D:\dev\dotfiles" --target "$HOME" glazewm
```

## Check Existing Links

Use a verbose dry run for one package:

```sh
stow --simulate --verbose=2 --target "$HOME" zsh
```

Useful output:

- `LINK: ...` means Stow would create a new link.
- `Skipping ... as it already points to ...` means the link is already correct.
- `CONFLICT` means a real file or different link already exists at the target.

Check the actual symlink target directly:

```sh
ls -l "$HOME/.zshrc"
ls -l "$HOME/.config/aerospace/aerospace.toml"
```

On PowerShell, use:

```powershell
Get-Item "$HOME/.zshrc"
Get-Item "$HOME/.glzr" | Format-List FullName,LinkType,Target
```

### Windows (`stow-win.ps1`)

`stow-win.ps1` links each top-level item in a package directly into the target:
directories become junctions and files become symlinks. Dry-run the packages
to check them:

```powershell
.\stow-win.ps1 --simulate --verbose --target "$HOME" agents glazewm
```

- `Skipping ... as it already points to ...` means the link is already correct.
- `LINK: ...` means the link is missing and would be created.
- `CONFLICT: ...` means a real file/folder or a different link is in the way.
  When there are conflicts, only those are printed and the exit code is `1`.

List all links in `$HOME` that point into this repo (run from the repo root):

```powershell
Get-ChildItem -Force $HOME |
  Where-Object { $_.LinkType -and "$($_.Target)" -like "$PWD*" } |
  Format-Table Name, LinkType, Target -AutoSize
```

## Unlink

**Linux/MacOS:**

```sh
stow --target "$HOME" -D zsh codex
stow --target "$HOME" -D aerospace
```

**Windows (Powershell):**

```powershell
.\stow-win.ps1 --target "$HOME" -D glazewm
```

Package-specific docs live in each package's top-level `README.md`, which Stow
does not link:

- [glazewm](glazewm/README.md) - GlazeWM profiles, Zebar, tacky-borders, AutoTile

## Notes

- Do not install `aerospace` on Windows.
- Do not install `glazewm` on macOS.
- If Stow reports conflicts, move or back up the existing target files first.
