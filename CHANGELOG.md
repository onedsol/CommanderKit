# Changelog

All notable changes to CommanderKit. The version is in `VERSION`; change it with
`scripts\set-version.ps1`, which also moves the Unreleased notes under the new version.

## [Unreleased]

## [1.4.0] - 2026-12-02

### Added
- 22 replacement plugins (32+64-bit, from totalcmd.net, pinned and Defender-scanned) take the place
  of abandoned 32-bit ones: CudaLister (SynWrite listers), WLX Edge Viewer (IEView), TCOfficeView
  (excellence, ListDoc, office), DBFViewer (BaseView, cdbfview), csvtab, EMLView, Audio Tag View
  (Media Factory), OpenOffice Simple Viewer, Fontarium (TTFViewer), DirSizeCalc Charts
  (VisualDirSize), MediaInfo (AudioInfo), Environment Variables Ex, EvtList (EventNT),
  NTFS FileStreams (ntfs4tc), Plugins (PluginManager), RSS Reader, Startups (StartupGuard),
  VirtualPanel (TempPanel), wfx_iOS (T-PoT), TC Wiper (Wipe), CD track (CD-Ripper) and
  decRegWCX (WCReg).
- Four more successors (32+64-bit, pinned): wcx_msi (MSI Plus), Wcrez (ResExtract),
  Audioconverter 1.0 and FATImage (img). 78 of the 86 configured plugins now have a 64-bit
  version; the rest are listed in `docs/plugins-64bit.md`.

### Changed
- `export-config.ps1` registers replacements from the manifest's `replaces` and `file`: lister and
  content entries keep the old detect string (merged entries get none), packers keep their flags,
  and a file system plugin listed twice keeps one entry.
- `import-legacy.ps1` removes plugin folders that neither the configuration nor the manifest
  refers to.
- The Media and Images custom column views use 64-bit plugins: MediaInfo for duration, bitrate,
  channels, codecs, image format and size, ShellDetails for the bit depth (Images' "Other"
  column, progressive/interlaced, becomes "Depth"). MediaInfo also takes the file types of the
  old media and images plugins, plus MP4, MKV, WebM, FLV, TS, Opus and WebP.

### Removed
- AceHelper and ext2fs: the PROC task manager and DiskInternals Reader cover them.
- media.wdx and images.wdx (replaced by MediaInfo), AmpView (mMedia plays the same files),
  xBaseView (DBFViewer), NFOViewer (Lister's DOS character set), Device Manager, Shared files
  and calendar (Windows' own tools).

## [1.3.0] - 2026-12-02

### Added
- The vertical bar between the panels gets CommanderKit icons too (`commanderkit-vertical.bar`);
  `/skin` switches it along with the top bar, and `/skin default` restores `VERTICAL.BAR`.
- 18 totalcmd.net plugins in the manifest as 32+64-bit updates of installed ones (FileX, exeinfo,
  Android ADB, DiskDirExtended, HLP, ICLRead, Total SQX, CHMDir, HTTP Browser, RamCopy, TConsole,
  tcPhonebook, 3dsmax, FileInfo, ICLView, INI editor, mMedia, Office2007), pinned with
  `fetch-plugins.ps1 -Pin`, which scans each package with Windows Defender and records its SHA-256.
  52 of the 100 configured plugins now have a 64-bit version (34 before). FileInfo and mMedia
  come as nested zips; the statically linked FileInfo builds are used (no MFC DLL needed).

### Changed
- `fetch-plugins.ps1` recognises zip, RAR and 7z packages by their contents and keeps the old
  plugin when a package lacks the expected file. Zips that .NET cannot read (other compression
  methods) are unpacked with 7-Zip; a failing package no longer stops the run, and each pin is
  saved at once.
- `build-pack.ps1` cleans `dist\` first: earlier releases for `-Release`, the earlier complete
  pack otherwise, and output from before the rename.
- The toolbar's "copy names to clipboard" button uses the clipboard icon; "copy" is the
  vertical bar's Copy button (document_copy).

## [1.2.0] - 2026-12-02

### Added
- The commanderkit skin, now the default look: the toolbar with Microsoft's Fluent UI System
  Icons (MIT) in CommanderKit teal, built by `scripts\make-skin.ps1` from `skin\`. It ships
  in releases.
- ExeFormat, Services2, RPM 1.7 and CPIO 1.6 installed as 32+64-bit plugins (their RAR
  packages need 7-Zip); Services2 replaces the 32-bit Services plugin.

### Changed
- The base configuration shows the button bar.
- The Skins menu is CommanderKit, tcpck and Default; a pack leaves out skins it does not
  contain (releases have no tcpck).

## [1.1.0] - 2026-12-02

### Added
- Own icon: a teal diskette with a "CK" label, 16 to 256 px, drawn by `scripts\make-icon.ps1`.
- `CommanderKit.exe /skin <name>` switches skins: it closes a running Total Commander, applies
  the skin's icons, button bar and colours to `conf\wincmd.ini`, and starts it again.
  `/skin default` returns to Total Commander's own icons. The user menu's Skins entries use it.

### Fixed
- The skins' button bars pointed at `%COMMANDER_PATH%\skins\...`, which is `totalcmd\` now, so
  their icons were missing; `import-legacy.ps1` rewrites them to `%COMMANDERKIT_ROOT%`.

### Changed
- The base configuration uses Total Commander's own icons and `DEFAULT.BAR` (the `default`
  skin) instead of the smooth skin.

### Removed
- TC PowerPack's `skins.exe` (it edits `pp_conf.ini` and cannot work in CommanderKit) and its icon.
- The smooth, futurist and wincmd skins: their icon libraries are 16-bit (NE) files that
  64-bit Total Commander cannot load. tcpck (icons by samlab.ws) stays, in local packs only.

## [1.0.0] - 2026-12-02

First release of CommanderKit, a portable 32/64-bit pack for Total Commander, inspired by and
based on TC PowerPack 1.6 (2006) by BuKoX.

### Launcher
- `CommanderKit.exe` starts `TOTALCMD64.EXE` on 64-bit Windows (x64 and ARM64) and
  `TOTALCMD.EXE` on 32-bit Windows; `/32`, `/64`, `Platform=` and `Exe=` override the choice.
- Portable: no registry, nothing written outside the pack folder.
- Total Commander lives in `totalcmd\`; the launcher sets `COMMANDERKIT_ROOT` and keeps `wincmd.key`
  in sync, so updating Total Commander means replacing that folder.
- Builds with Free Pascal (about 50 KB) and Delphi.

### Pack
- Configuration cleaned of personal data; 31 obsolete or built-in plugins removed.
- 14 plugins updated to current 32+64-bit versions from ghisler.com, among them Exif 2.8,
  SFTP 3.10, xz 1.3, Imagine 2.3.0 and WebDAV 3.2. ExeFormat, Services2, RPM and CPIO are
  RAR packages and need 7-Zip to install.
- `CommanderKit.txt` lists the versions of the pack, launcher, Total Commander and plugins.

### Build
- Scripts to export settings, fetch plugins and build the pack or a release zip.
- GitHub Actions builds every push and publishes releases from version tags.
