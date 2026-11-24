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

In the Windows Zebar bar, click the clock to expand the animated Singularity
observatory as a borderless extension of the bar. Click the clock again, the close
button, or outside the panel to collapse it. Its separate module uses the active
bar theme.
Use the observatory's expand/restore button to fill the screen below the bar
with an Interstellar-style Gargantua scene.
Network, disk, RAM, CPU, and calendar dropdowns share its background, curved
shoulders, and unfold animation. Switching between them morphs one panel.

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

## Export Uncommitted Changes (PowerShell 7+)

Run from this repository or one of its subdirectories:

```powershell
.\export-git-changes.ps1
```

Copies the current working-tree contents of staged, unstaged, and untracked
(non-ignored) files into the repository's ignored `output` directory.
Deleted files and non-file entries are skipped with a warning.

- `README.md` becomes `README.md.txt`.
- `glazewm/README.md` becomes `README.md.glazewm.txt`.
- `glazewm/reus/styles.css` becomes `styles.css.glazewm.reus.txt`.

Copies preserve file bytes. Repeated runs overwrite matching exports but leave
older exports in place. Filename collisions stop the export before copying.
Each export also writes `paths.nul`, a UTF-8 manifest of alternating
NUL-terminated export filenames and original repository-relative paths.

## Import Exported Changes

Copy `paths.nul` and the exported files you want to restore into the ignored
`input` directory at the destination repository root. Exports created before
the manifest was added must be regenerated.

Run inside the destination repository:

```powershell
.\import-git-changes.ps1
```

On Linux/macOS (Bash):

```sh
bash ./import-git-changes.sh
```

Both scripts use the manifest to restore exact paths, including dotted names
and hidden folders. They create missing parent directories and overwrite
existing files without changing file bytes or staging changes. Input files
remain in place; manifest entries without an input file are not restored.
Files without a manifest mapping, duplicate mappings, unsafe paths, and
destination links stop the import before copying. Keep only files from the
matching export in `input`; stale exports may not appear in the manifest.

## Notes

- Do not install `aerospace` on Windows.
- Do not install `glazewm` on macOS.
- If Stow reports conflicts, move or back up the existing target files first.
