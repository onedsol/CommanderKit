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

### Pack layout

```
TC PowerPack\
  TCPowerPack.exe       launcher
  TCPowerPack.ini       optional settings
  wincmd.key            your licence (optional)
  conf\  plugins\  skins\  Tools\  *.BAR
  totalcmd\             Total Commander, exactly as installed
```

Total Commander lives in its own `totalcmd\` folder, and nothing of the pack is stored there.
**To update Total Commander, delete everything in `totalcmd\` and copy or install the new
version into it.** Settings, plugins, skins and tools are outside `totalcmd\` and are not
touched.

Two things make this work:

- The launcher sets `TCPP_ROOT` to its own folder, and the configuration refers to the pack's
  files as `%TCPP_ROOT%\plugins\...`, `%TCPP_ROOT%\skins\...` and so on. `%COMMANDER_PATH%`
  points to `totalcmd\`, so it is used only for Total Commander's own files. Start Total
  Commander through `TCPowerPack.exe`, because a direct start does not set `TCPP_ROOT`.
- `wincmd.key` is kept next to the launcher. The launcher copies it into `totalcmd\` when it is
  missing or older there, so it is back after an update.

The launcher looks for Total Commander in `totalcmd\` first, then next to itself, so a pack with
Total Commander in the same folder (the original layout) still works. `TCDir=` in
`TCPowerPack.ini` points it somewhere else.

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

Any path in `conf\*.ini` that is written as an absolute path, such as
`C:\Users\...\TC PowerPack\...`, breaks when the folder moves. Write paths to the pack's files
with `%TCPP_ROOT%` instead, and paths to Total Commander's own files with `%COMMANDER_PATH%`.
`export-config.ps1` converts `%COMMANDER_PATH%` paths to the pack's folders automatically.

Keep the pack in a folder whose path uses only characters of the Windows code page (on a
Western European Windows: letters such as `é` and `ü` are fine, `日本` is not). Total Commander
does not load plugins from other folders, whichever way their path is written.

## Build

The launcher builds with Free Pascal from the command line, or with Delphi in the IDE. Both
put it in `build\Win32\Release\TCPowerPack.exe`, which `build-pack.ps1` uses.

### Free Pascal (no IDE)

You need Free Pascal 3.2 for Win32 (i386-win32) with `windres`. Both come with the Lazarus and
FPC installers for Windows; the script finds them in `C:\lazarus`, `C:\FPC`, Program Files or
the PATH, or takes `-Fpc <path to fpc.exe>`.

    .\scripts\build-launcher.ps1

The Free Pascal build is about 50 KB.

### Delphi (RAD Studio 13)

1. Open `src\TCPowerPack.dproj`.
2. Choose the Win32 platform and the Release configuration, then run Build.

The project's version info and manifest come from `src\TCPowerPack.rc`. The IDE's own Version
Info and Manifest options are switched off, so keep them off to avoid duplicate resources. The
icon (`src\TCPowerPack.ico`, the original PowerPack icon at 16 and 32 px) is also linked from
the `.rc` file as `MAINICON`, so leave the IDE's Application icon setting alone.

### Writing code for both compilers

`Launcher.pas` uses only the `Windows` unit and calls the Unicode (`...W`) Windows functions
directly, with its own small string and path helpers. Free Pascal 3.2's `Windows`, `SysUtils`
and `IniFiles` units use the ANSI versions, which would break folders whose names are outside
the Windows code page. Keep new code to the same rule, and use `{$IFDEF FPC}` only where the two
compilers really differ.

## Project layout

```
src/          launcher source (Delphi and Free Pascal)
pack/         what goes next to Total Commander
  conf/       default configuration, with personal data removed
  plugins/    plugins.json (committed) and the plugin files (filled in by scripts, not committed)
  *.BAR       button bars
scripts/      build-launcher, export-config, import-legacy, fetch-plugins, build-pack, set-version
totalcmd/     Total Commander itself: install or copy it here (not committed)
docs/         plugins-64bit.md: status of every PowerPack plugin under 64-bit TC
dist/         build output (not committed)
VERSION       the pack's version (MAJOR.MINOR.PATCH)
CHANGELOG.md  what changed in each version
```

Only text files are committed: the launcher source, the configuration, the plugin manifest and
the scripts. Total Commander, the plugins, the skins and your licence key stay out of git.

## Making a pack

All scripts run from the repository folder in PowerShell. If scripts are blocked, start them
with `powershell -ExecutionPolicy Bypass -File scripts\<name>.ps1`.

1. **Total Commander:** install it into `totalcmd\`, or copy an existing installation there.
2. **Launcher:** `.\scripts\build-launcher.ps1`, or build in Delphi (see Build).
3. **Configuration (only when you change settings):** after changing settings in your own pack,
   copy them back without personal data:

       .\scripts\export-config.ps1 -From "C:\path\to\your\TC PowerPack"

   This drops history, window positions, panel paths, your directory menu, FTP accounts and the
   plugins listed as obsolete in `docs\plugins-64bit.md`. Review the diff before committing.
4. **Plugins:**

       .\scripts\import-legacy.ps1 -From "C:\path\to\old\TC PowerPack"   # plugins not yet in the manifest, skins, Notepad2
       .\scripts\fetch-plugins.ps1                                      # plugins in pack\plugins\plugins.json

   `fetch-plugins.ps1` checks each download against its SHA-256. It replaces the old plugin's
   files and keeps its settings: a differing new `.ini` is saved as `.ini.new`. RAR packages
   need 7-Zip; without it the script reports them and the old plugin stays.
5. **Build:**

       .\scripts\build-pack.ps1 -LicenseKey "C:\path\to\wincmd.key"     # your complete pack in dist\TC PowerPack
       .\scripts\build-pack.ps1 -Release                                # public zip in dist\

   Every build writes `TCPowerPack.txt` into the pack: the pack, launcher and Total Commander
   versions, every configured plugin with the version and 32/64-bit files actually present, and
   this version's changelog. The user menu's *TC PowerPack Info* opens it. It replaces
   `powerpack_en.txt` of PowerPack 1.6, which described the 2006 pack.

## Versions

The pack has one version, `MAJOR.MINOR.PATCH`, stored in `VERSION`. The launcher carries it as
file version `MAJOR.MINOR.PATCH.0` and product version `MAJOR.MINOR.PATCH`, and the release zip
is named after it. Show or change it with `scripts\set-version.ps1`:

    .\scripts\set-version.ps1            # show: version in each place, mismatches, next versions
    .\scripts\set-version.ps1 patch      # 1.2.3 -> 1.2.4   fixes
    .\scripts\set-version.ps1 minor      # 1.2.3 -> 1.3.0   new features
    .\scripts\set-version.ps1 major      # 1.2.3 -> 2.0.0   incompatible changes
    .\scripts\set-version.ps1 1.4.0      # a given version (lower than the current one only with -Force)

Setting a version updates `VERSION` and `src\TCPowerPack.rc`, and in `CHANGELOG.md` turns the
notes under *Unreleased* into the new version's section with today's date. Write changes under
*Unreleased* as you make them. `build-launcher.ps1`, `build-pack.ps1` and the GitHub workflow refuse to continue
when the launcher and `VERSION` disagree.

Plugin versions are not part of the pack version: `TCPowerPack.txt` reads them from the plugin
files at build time.

## Releasing

`build-pack.ps1 -Release` makes `dist\TCPowerPack-<version>.zip` with the launcher, the
configuration, the button bars, the plugin manifest, `fetch-plugins.ps1`, `README.txt`,
`TCPowerPack.txt` and an empty `totalcmd\` folder. It contains no Total Commander, no plugin files and no licence key,
so it can be attached to a GitHub release. Whoever downloads it installs or copies Total
Commander into `totalcmd\`, runs `scripts\fetch-plugins.ps1` and starts `TCPowerPack.exe`.

Never publish a pack built with `-LicenseKey`.

### Automatic builds (GitHub Actions)

`.github/workflows/build.yml` runs on GitHub's Windows machines. It installs Free Pascal 3.2.2
(Win32), checking the installer's SHA-1, and then runs `build-launcher.ps1` and
`build-pack.ps1 -Release`:

- **Every push to `master` and every pull request:** the release zip is kept as a build
  artifact on the run's page under Actions.
- **A version tag publishes a release:**
  1. `.\scripts\set-version.ps1 patch` (or `minor`, `major`), rebuild the launcher, and commit.
  2. Tag and push:

         git tag v1.0.1
         git push origin v1.0.1

  The workflow checks that the tag matches `VERSION`, then creates the GitHub release
  `TC PowerPack 1.0.1` with `TCPowerPack-1.0.1.zip` attached and the `1.0.1` section of
  `CHANGELOG.md` as its notes.

## Plugins

64-bit Total Commander loads only 64-bit plugins. For a plugin listed as `x.wcx`, it looks for
`x.wcx64` in the same folder. [docs/plugins-64bit.md](docs/plugins-64bit.md) lists every
PowerPack plugin with its 64-bit status, updates and replacements. Plugins that exist only as
32-bit work when Total Commander is started with `/32`.

To add or update a plugin in the manifest, add its official download URL, SHA-256, size and
target folder to `pack\plugins\plugins.json`, and its entry to `pack\conf\pp_conf.ini`.

## License

The launcher's source is under the MIT License. See [LICENSE](LICENSE).

The icon (`src/TCPowerPack.ico`) is from TC PowerPack 1.6 by Adam Bukowinski [BuKoX] and is not
covered by the MIT License. Total Commander is shareware by Christian Ghisler and is not part of
this repository.
