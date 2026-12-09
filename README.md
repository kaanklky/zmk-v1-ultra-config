# zmk-v1-ultra-config

Firmware configuration for the Keychron V1 Ultra 8K (ANSI, Realtek RTL8762G). It builds
the vendor ZMK fork `Keychron/zmk` with our own keymap in `config/`, so the keymap lives in
git instead of only inside the keyboard.

## Layout

- `config/west.yml`: west manifest. `zmk`, `zephyr` and `hal_realtek` are pinned to the exact
  commits of the build that was verified on the keyboard.
- `config/keychron_v1_ultra_ansi.keymap`: the keymap. It replaces the keymap of the shield
  `keychron_v1_ultra_ansi` of the fork (`ZMK_CONFIG`).
- `scripts/build.sh`: builds in Docker on the machine. Needs Docker only.
- `scripts/container-build.sh`: the actual build steps, also used by GitHub Actions.
- `patches/`: patches for the pinned `Keychron/zmk` checkout, applied by the build, see Patches.
- `.github/workflows/build.yml`: builds on every push and uploads `out/` as an artifact.
- `tools/kdfu.py`: USB firmware updater, see `tools/README.md`.
- `windows/usturk.klc`: Windows keyboard layout for the Turkish letters, see Turkish letters.
- `windows/install.ps1`: compiles and installs that layout, see Turkish letters.

## Build

```
./scripts/build.sh
```

The first run downloads about 2 GB of west projects into `zmk/`, `zephyr/` and `modules/`
(git ignored). The result is `out/v1ultra-<build>-<commit>.bin` with a `.sha256` file next to
it. `<build>` is the GitHub Actions run number, or `local` for a local build, and `<commit>`
is the short commit hash with `-dirty` added when the working tree has uncommitted changes.
The same name is used for the artifact in Actions, which is named `v1ultra-firmware-<run>.<attempt>`.
The toolchain is the
Zephyr CI image `ghcr.io/zephyrproject-rtos/ci:v0.26.11`, the same one Keychron builds with.

## Flash

Run on the machine the keyboard is plugged into with a cable (Windows Python, not WSL):

```
python tools/kdfu.py info
python tools/kdfu.py flash out/v1ultra-local-<commit>.bin
python tools/kdfu.py flash out/v1ultra-local-<commit>.bin --yes
```

Keep a known good image to go back to. The updater can flash it again as long as the running
firmware still answers on USB.

## Keymap notes

- The keymap file is the whole keymap, copied from the shield of the fork and then changed.
  Matrix positions are the order of the `RC(row,col)` entries in the shield overlay (87 keys
  per layer, the last 5 are the hardware mode keys).
- Layers: 0 mac, 1 mac Fn, 2 Windows, 3 Windows Fn.
- Right Alt + knob changes the RGB brightness and Right Alt + knob press toggles the RGB
  (Windows layer), through `mod-morph` behaviors defined at the top of the keymap.
- The Keychron Launcher stores its own keymap in the keyboard. At boot the firmware applies a
  stored Launcher key only where it differs from the key generated from this file, so a Launcher
  value wins over this file. Behaviors the Launcher cannot represent (the mod-morph ones)
  show up as empty keys there, and an old Launcher value stored for the same key hides them.
  After flashing a new keymap, use the Launcher keymap reset once and then power cycle the
  keyboard: unplug the cable and move the mode switch to the cable position, which turns the
  keyboard off when no cable is attached, then switch back to 2.4G or Bluetooth. Replugging the
  cable alone does not reboot a keyboard that runs on 2.4G or Bluetooth. The reset deletes the stored keys and
  knobs, so the keymap of this file is active after the reboot. Until the reboot the knob of the
  Windows layer is empty, so a turn falls through to the volume binding of the Mac layer.
- Launcher macros (M1 to M5 on Fn + 1 to 5) are kept in the keyboard, not in this repository.
  A Launcher factory reset or a change of `ZMK_BUILDDATE` in `launcher.h` of the fork deletes them.

## Turkish letters

On the Windows Fn layer, Fn + S, C, G, I, O, U type the letters below. Add Shift for upper case.

| Keys | Letter | With Shift |
| --- | --- | --- |
| Fn + S | ş | Ş |
| Fn + C | ç | Ç |
| Fn + G | ğ | Ğ |
| Fn + I | ı | İ |
| Fn + O | ö | Ö |
| Fn + U | ü | Ü |

The keyboard sends a key that an ANSI board does not physically have, and the Windows layout
in `windows/usturk.klc` (the US layout plus these six keys) turns it into the letter. Right Alt
stays a normal Alt.

| Keys | Key sent | Windows scan code |
| --- | --- | --- |
| Fn + S | `NON_US_BSLH` | 56 |
| Fn + C | `INT1` | 73 |
| Fn + G | `KP_COMMA` | 7e |
| Fn + I | `INT3` | 7d |
| Fn + O | `INT4` | 79 |
| Fn + U | `INT5` | 7b |

Install the layout once per computer:

1. Install Microsoft Keyboard Layout Creator 1.4 from the Microsoft download center. Only its
   compiler is used. Its own Build DLL and Setup Package command crashes on this layout.
2. Copy `windows/usturk.klc` and `windows/install.ps1` into the same local Windows folder.
3. In PowerShell started as administrator, in that folder, run
   `powershell -ExecutionPolicy Bypass -File .\install.ps1`. It compiles the layout, copies
   `usturk.dll` to `System32` and `SysWOW64` and registers it as keyboard layout `a0000409`.
   The compiler only knows a few virtual key names, and two of the borrowed ones have a meaning
   of their own: `ICO_00` (the key for ü) types `00`, and `SEPARATOR` (the key for ö) types a
   comma in terminals and browser based apps. The script changes them in the compiled DLL to
   `OEM_AX` (0xE1) and the unused code 0xE9. Running the script again updates an installed
   layout, the previous DLL is kept as `usturk.dll.*.old`.
4. Restart Windows.
5. In a normal PowerShell, make it the keyboard of English (United States):

```
$list = Get-WinUserLanguageList
$list[0].InputMethodTips.Clear()
$list[0].InputMethodTips.Add('0409:a0000409')
Set-WinUserLanguageList $list -Force
```

To go back to the plain US layout run the same commands with `0409:00000409`. To remove the
layout afterwards delete the registry key
`HKLM\SYSTEM\CurrentControlSet\Control\Keyboard Layouts\a0000409` and the two DLLs.

## Patches

Some things cannot be changed from `config/`, for example values the shield `.conf` of the fork
sets, or the code of the fork itself. Every `patches/*.patch` is applied with `git apply` to the
`zmk` checkout on each build. Before `west update` the build resets the tracked files of that
checkout, so a patch always applies to a clean tree, also when a cached workspace is restored.

To add a patch, edit the file under `zmk/`, run `git -C zmk diff > patches/NNNN-name.patch`
(paths must stay relative to the `zmk` root), then build again. When the `zmk` pin changes, check
that every patch still applies.

- `0001-round-knob-detents.patch`: the knob driver reports 9 degrees per count and the knob code
  needs 36 degrees, so 4 counts, per step. One count is lost on a change of direction, which made
  the first click after a reversal do nothing and, with back and forth turning, nothing at all.
  The patch rounds at three quarters of a step instead of cutting off, so 3 counts also give a step.

## Updating the pinned versions

Change the revisions in `config/west.yml` to the new commits, run `./scripts/build.sh` (it fails
if a patch no longer applies), flash and check that the keyboard and its Launcher still work
before committing.

## Licenses

ZMK is MIT. The Keychron fork contains files under GPL headers and the `hal_realtek` module
ships Realtek libraries under their own terms, so the fork and its modules are fetched by
west and are not copied into this repository. Keep this repository private unless that has
been checked.
