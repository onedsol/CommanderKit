# TCPowerPack

A portable launcher for Total Commander PowerPack 1.6. It replaces `TCPowerPack.exe`, a 32-bit
Delphi 7 program by BuKoX that always starts the 32-bit `totalcmd.exe`. This version starts the
Total Commander that matches the system: 64-bit on 64-bit Windows, 32-bit on 32-bit Windows.

## What it does

It is portable: no installation, no registry, and nothing written outside its own folder.
Copy the whole TC PowerPack folder anywhere, such as another drive, a USB stick or another PC,
and run `TCPowerPack.exe`. Every path is worked out at start-up from where the exe is.

It starts Total Commander as

    <exe> /I="<folder>\conf\pp_conf.ini" /F="<folder>\conf\pp_ftp.ini" <your arguments>

with the quoting you typed preserved. The working directory is the launcher folder.

### Which Total Commander starts

The first rule that applies wins:

1. `/32` or `/64` as the first argument. The switch is removed before the rest is passed on.
2. `Exe=` in `TCPowerPack.ini`.
3. `Platform=auto|64|32` in `TCPowerPack.ini`. The default is `auto`: `TOTALCMD64.EXE` on 64-bit
   Windows (x64 or ARM64) and `TOTALCMD.EXE` on 32-bit Windows.

If the chosen program is missing, or Windows says it can't run on this machine, the launcher
tries the other one. `TOTALCMD64.EXE` is only tried on 64-bit Windows. For example, `/64` on
32-bit Windows starts `TOTALCMD.EXE`. On Windows 10 on ARM, which can't run x64 programs, it
also starts `TOTALCMD.EXE`.

The launcher is a 32-bit program so that one exe runs on every Windows. Starting the 64-bit
Total Commander from it works normally.

See `TCPowerPack.ini.sample` for every setting. The settings file takes the exe's name, so
a renamed launcher reads its own ini.

### Differences from the original

- It ignores the `allUsersInstall` registry value and the `%APPDATA%\TC PowerPack` per-user configs.
- It starts the 64-bit program where possible.
- Paths are absolute, built from the exe's location.
- It uses `CreateProcessW` instead of `WinExec`.

## Keeping the folder portable

Total Commander expands `%COMMANDER_PATH%` to the folder that holds the program. Any path in
`conf\*.ini` that is written as an absolute path, such as `C:\Users\...\TC PowerPack\...`, breaks
when the folder moves. Write those paths with `%COMMANDER_PATH%` instead.

## Build

You need RAD Studio / Delphi 13. The Community edition has no command-line compiler, so build
in the IDE:

1. Open `src\TCPowerPack.dproj`.
2. Choose the Win32 platform and the Release configuration, then run Build.
3. The output goes to `build\Win32\Release\TCPowerPack.exe`.

The project's version info and manifest come from `src\TCPowerPack.rc`. The IDE's own Version
Info and Manifest options are switched off, so keep them off to avoid duplicate resources. The
icon (`src\TCPowerPack.ico`, the original PowerPack icon at 16 and 32 px) is also linked from
the `.rc` file as `MAINICON`, so leave the IDE's Application icon setting alone.

## Install

Copy `TCPowerPack.exe`, and optionally `TCPowerPack.ini`, into the folder with `TOTALCMD.EXE`
and `TOTALCMD64.EXE`. In the PowerPack folder, it replaces the original `TCPowerPack.exe`, so
keep a copy of the original. Nothing else is needed.

## Plugins

64-bit Total Commander loads only 64-bit plugins. For a plugin listed as `x.wcx`, it looks for
`x.wcx64` in the same folder. In PowerPack 1.6, 38 of the 153 plugin files have a 64-bit version.
The rest do not load under the 64-bit program. Start with `/32` to use them.

## License

The launcher's source is under the MIT License. See [LICENSE](LICENSE).

The icon (`src/TCPowerPack.ico`) is from TC PowerPack 1.6 by Adam Bukowinski [BuKoX] and is not
covered by the MIT License. Total Commander is shareware by Christian Ghisler and is not part of
this repository.
