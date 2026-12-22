# tacky-borders

## Desktop freeze investigation (December 2026)

Since GlazeWM, Zebar, and tacky-borders were installed on 2026-10-30, the laptop (Dell Pro Max 16 with Intel Arc 140T, NVIDIA RTX PRO 1000, and DisplayLink) has frozen six times (10/31, 11/17, 12/1 twice, 12/8, 12/9) and needed a forced power-off each time. No unclean shutdowns appear in the event log between the 2026-09-16 OS install and 2026-10-30.

### Symptoms

- The screen and input freeze shortly after a new window opens (VS Code each time on 12/8 and 12/9), while background processes keep running. On 12/8, tacky-borders kept logging window events for two minutes after the screen froze.
- Windows records display watchdog live dumps (`LiveKernelEvent` 0x1A8/0x1B8) and occasional fatal WHEA hardware errors from the BIOS.
- VS Code, py-llama, and VS Code hardware acceleration are ruled out: the 12/9 freeze happened in another workspace with `disable-hardware-acceleration: true`.

### Trigger: Fast Startup

Fast Startup is enabled (`HiberbootEnabled = 1`), so shutting down from Win+X or Start signs out and hibernates the kernel and drivers. The next boot is a Fast Startup boot (boot type `0x1`), which restores the GPU and display drivers' previous state and starts GlazeWM and its companions at sign-in.

- Shutdowns from Win+X or Start (11/30, 12/7, 12/8) were followed by Fast Startup boots, and each of those days had a freeze.
- Shutdowns from the Zebar Shut Down button (`shutdown.exe /s /t 0`, a full shutdown) on 12/2–12/5 were followed by full boots and no freezes.

### Suspect: V2 rendering backend

With `rendering_backend: V2`, `tacky-borders.log` repeatedly shows `a directx operation failed; exiting thread` and `recreating render devices` after resume, lid close, and monitor changes. These happened on 12/8 at 11:19 and 11:58, before the 12:04 freeze.

The upstream issue [luke-you/tacky-borders#29](https://github.com/luke-you/tacky-borders/issues/29) reports a blank screen that needed a forced power-off on a hybrid Intel and NVIDIA laptop, only with the V2 backend. The maintainer explains that V2 attaches to the Windows composition engine through DirectComposition, "so when tacky-borders has issues, the composition engine does too". The reporter found the Legacy backend stable.

Neither autotile's nor Zebar's `errors.log` has entries near the freezes.

### Mitigations

1. `config.yaml` uses `rendering_backend: Legacy`. Effects and animations were already disabled, so no visible features are lost.
2. Avoid Fast Startup boots. Fast Startup is enforced by company policy, so ask IT to disable it for this device. Until then, use Restart or the Zebar Shut Down button instead of Shut down from Win+X or Start, or run `shutdown /s /t 0` for a full shutdown.
3. If the desktop still freezes after a full boot, stop launching companions one at a time from [companions.ps1](../glazewm/companions.ps1): tacky-borders first, then Zebar, then autotile.

Re-enable VS Code hardware acceleration in `%USERPROFILE%\.vscode\argv.json` once the freezes stop.
