# Prerequisites

## Windows

### Links

- #### [tacky-borders](https://github.com/luke-you/tacky-borders/releases)
  > Place executable under `~/apps/tacky-borders/tacky-borders.exe`

- #### [JetBrains Mono](https://download.jetbrains.com/fonts/)

- #### [JetBrains Mono Nerd Font](https://www.nerdfonts.com/font-downloads#:~:text=2.304%0A%E2%80%A2%20Info%3A-,JetBrains,-officially%20created%20font)
  > Install the `JetBrainsMono Nerd Font` (with ligatures) (16 font faces)

### Winget

#### PowerShell

```pwsh
winget install --id Microsoft.PowerShell --source winget --scope user
```

#### Windows Terminal

```pwsh
winget install --id Microsoft.WindowsTerminal --source winget --scope user
```

#### Glazewm (installs in Global scope only)

```pwsh
winget install --id glzr-io.glazewm --source winget
```