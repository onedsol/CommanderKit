# TC PowerPack 1.6 plugins and 64-bit Total Commander

Status of the 131 plugins configured in `conf\pp_conf.ini` of TC PowerPack 1.6 (now `conf\wincmd.ini` in CommanderKit), checked on
2026-12-01 for Total Commander 11.58 64-bit. 64-bit TC only loads 64-bit plugins
(`.wcx64` / `.wlx64` / `.wfx64` / `.wdx64`).

Sources: ghisler.com/plugins.htm (official list), totalcmd.net (community plugin hub), the
authors' own sites and GitHub. The ghisler.ch forum could not be read automatically, so
anything that exists only in forum threads is marked unconfirmed. Ten key ghisler.com
entries were re-checked independently and all matched.

## Summary

| Action | Count | Meaning |
|---|---|---|
| Update | 39 | A newer version with 64-bit support exists |
| Replace | 38 | Abandoned; a modern 64-bit plugin does the same job |
| Current | 12 | Already the latest, already 64-bit |
| Remove: obsolete | 24 | For hardware or software that is gone (old phones, Flash, Nero, IE...) |
| Remove: built into TC 11 | 4 | Total Commander does this itself now |
| Keep 32-bit | 13 | Still useful, no 64-bit version exists; use `CommanderKit.exe /32` |
| Unknown | 1 | Could not be identified |

Confidence: **H** confirmed on the official page, **M** indirect or partly confirmed,
**L** unconfirmed.

## 1. Update (39)

### From ghisler.com / totalcommander.ch (official host)

| Plugin | Type | Installed | Latest | Download | Size | Conf |
|---|---|---|---|---|---|---|
| Exif | WDX | ? | 2.8 (2026-06-07) | https://plugins.ghisler.com/content/wdx_exif.zip | 140 KB | H |
| SFTP (Ghisler) | WFX | ? | 3.10 (2026-07-06) | https://www.totalcommander.ch/win/fs/sftpplug.zip | 791 KB | H |
| xz | WCX | ? | 1.3 (2026-11-29) | https://plugins.ghisler.com/plugins/wcx_xz13.zip | 459 KB | H |
| WebDAV (davplug) | WFX | 2.3 | 3.2 (2021) | https://plugins.ghisler.com/fsplugins/webdav.zip | 777 KB | M |
| Z (Unix compress) | WCX | 0.2 | 1.0 | https://plugins.ghisler.com/plugins/zplugin.zip | 88 KB | H |
| AviWcx | WCX | 1.2 | 1.5 | https://plugins.ghisler.com/plugins/aviwcx.zip | 385 KB | H |
| Imagine (64-bit) | WLX | 1.0.9 | 2.3.0 (2025) | https://plugins.ghisler.com/lsplugins/wlx_imagine_x64.zip | 1.8 MB | H |
| Imagine (32-bit) | WLX | 1.0.9 | 2.3.0 (2025) | https://plugins.ghisler.com/lsplugins/wlx_imagine.zip | 1.4 MB | H |
| WPD / Windows Media Audio 2 | WFX | ? | 1.4 (2019) | https://plugins.ghisler.com/fsplugins/wpdplug.zip | 147 KB | H |
| DirSizeCalc | WDX | 2.20 | 2.21 | https://plugins.ghisler.com/content/wdx_dirsizecalc.zip | 314 KB | H |
| ExeFormat | WDX | ? | 0.6b (2012) | https://plugins.ghisler.com/content/wdx_exeformat.rar | 130 KB | H |
| ShellDetails | WDX | 1.23 | 1.26 (2019) | https://plugins.ghisler.com/content/wdx_shelldetails.zip | 131 KB | H |
| TextSearch | WDX | 1.0 | 1.4.3 | https://plugins.ghisler.com/content/wdx_textsearch.zip | 474 KB | M |
| MakeBat | WCX | ? | 1.5 (2015) | https://plugins.ghisler.com/plugins/makebat.zip | 133 KB | M |
| LZMA | WCX | ? | 2.1 (2012) | https://plugins.ghisler.com/plugins/wcx_lzma21.zip | 197 KB | M |
| RPM + CPIO | WCX | 1.1 / 1.0 | 1.7 (covers both) | https://plugins.ghisler.com/plugins/wcx_rpm_cpio.zip | 309 KB | H |
| CatalogMaker | WCX | ? | 4.1.3 (2022) | https://plugins.ghisler.com/plugins/catalogmaker.zip | 694 KB | H |

### From the authors' own sites

| Plugin | Type | Installed | Latest | Download | Size | Conf |
|---|---|---|---|---|---|---|
| PROC (PROCFS) | WFX | ? | 3.0 (2013) | https://www.diskinternals.com/download/diskinternals_procfs.zip | 467 KB | M |
| DiskInternals Reader | WFX | 1.6 | page says 4.25 | https://eu.diskinternals.com/download/DiskInternals_Reader.zip | 15 MB | M |
| xPDFSearch (tgotic fork) | WDX | 1.07 | 1.48 | https://github.com/tgotic/xPDFSearch/releases | ? | M |

DiskInternals Reader: the 15 MB file may be the standalone Reader rather than the TC plugin. Check before installing.

### From totalcmd.net (community hub)

| Plugin | Type | Installed | Latest | Page | Size | Conf |
|---|---|---|---|---|---|---|
| FileX | WDX | 1.0 | 2.2 | https://totalcmd.net/plugring/FileX.html | 79 KB | H |
| exeinfo | WDX | 1.0.1 | 1.10 | https://totalcmd.net/plugring/wdx_exeinfo.html | 200 KB | M |
| Android ADB | WFX | 5.6 | 8.7 | https://totalcmd.net/plugring/android_adb.html | 7.2 MB | M |
| DiskDirExtended | WCX | 1.67 | 1.68 (x64 build) | https://totalcmd.net/plugring/diskdir_extended.html | 153 KB | H |
| HLP | WCX | 1.0.2 | 1.0.2 + x64 | https://totalcmd.net/plugring/hlp.html | 167 KB | H |
| ICLRead | WCX | 1.2 | 1.5.4.4 (2020) | https://totalcmd.net/plugring/iclread.html | 606 KB | H |
| Total SQX | WCX | 1.05 | 2.11 (2016) | https://totalcmd.net/plugring/totalsqx.html | 1.2 MB | H |
| CHMDir | WCX | 0.41 | 0.41 + x64 | https://totalcmd.net/plugring/chmdir.html | 435 KB | H |
| AES | WCX | 0.6.2 | 0.6.3 unofficial x64 port | https://totalcmd.net/plugring/wcx_aes.html | 2.0 MB | H |
| HTTP Browser | WFX | ? | 1.3.1.1 (2024) | https://totalcmd.net/plugins/http2 | 5.3 MB | H |
| RamCopy | WFX | 1.3 | 1.3.1.1 (2019) | https://totalcmd.net/plugins/RamCopy2 | 376 KB | H |
| TConsole | WFX | 2.0 | 2.7 (2015) | https://totalcmd.net/plugins/tconsole | 318 KB | H |
| tcPhonebook | WFX | ? | 0.9.5.2 (2015) | https://totalcmd.net/plugins/tcPhonebook | 2.0 MB (x64) | H |
| 3dsmax | WLX | 1.2.1 | 1.3.0.1 (2012) | https://totalcmd.net/plugins/3dsmaxwlx | 157 KB | H |
| FileInfo | WLX | 2.21 | 2.23 (2017) | https://totalcmd.net/plugins/fileinfo | 1.0 MB | H |
| ICLView | WLX | 2009 | 2023-03-25 | https://totalcmd.net/plugins/iclview | 2.0 MB | H |
| INI editor (inied) | WLX | 1.1 | 2.0 | https://totalcmd.net/plugins/inied | 1.5 MB | H |
| mMedia | WLX | 2.46 | 2.62 (2014) | https://totalcmd.net/plugins/mmedia | 1.0 MB | H |
| Office2007 (x64) | WLX | 0.0.6.2 | 0.0.6.5 (2019) | https://totalcmd.net/plugins/office2007wlx_64 | 321 KB | H |

Cautions:
- **AES:** an unofficial beta 64-bit port. Its page itself warns "Be careful", and VirusTotal shows 2 of 64 detections. TC's own ZIP AES encryption is an alternative.
- **CHMDir:** the x64 build is unsafe for packing or deleting. Use it read-only.
- **Android ADB:** forum reports say the x64 build crashes or was pulled; unconfirmed.
- **Total SQX:** VirusTotal shows 3 of 62 detections, likely false positives on old Delphi code.

## 2. Replace (38)

| Old plugin | Type | Replacement (64-bit) | Page | Size | Conf |
|---|---|---|---|---|---|
| SynWrite (Syn2), SynPlus, SynUs | WLX | CudaLister 1.8.6 | https://totalcmd.net/plugins/CudaLister | 4.7 MB | H |
| IEView | WLX | WLX Edge Viewer 1.2.11 (Chromium-based) | https://totalcmd.net/plugins/wlx-edge-viewer | 4.0 MB | H |
| excellence, ListDoc, office | WLX | TCOfficeView 2.4.1 (needs MS Office) | https://totalcmd.net/plugins/tcofficeview | 592 KB | H |
| BaseView, cdbfview | WLX | DBFViewer 1.4.2 | https://totalcmd.net/plugins/dbfviewer | 5.1 MB | H |
| csv | WLX | csvtab 2.1.3.1 | https://totalcmd.net/plugins/tc-csvtab | 463 KB | H |
| eml | WLX | EMLView 1.2.7.1 | https://totalcmd.net/plugins/eml_view | 1.4 MB | H |
| factory (Media Factory) | WLX | Audio Tag View 1.6.2 (views only) | https://totalcmd.net/plugins/audiotagview | 2.5 MB | H |
| OpenOffice (OOView) | WLX | OpenOffice Simple Viewer 1.2.0 | https://totalcmd.net/plugins/OOSimpleViewer | 1.5 MB | M |
| TTFViewer | WLX | Fontarium 1.10.1 | https://totalcmd.net/plugins/fontarium | 926 KB | H |
| VisualDirSize | WLX | DirSizeCalc Charts 1.10 | https://totalcmd.net/plugins/dirsizecalc_charts | 434 KB | H |
| AudioInfo, Media | WDX | MediaInfo 26.10 | https://totalcmd.net/plugring/mediainfo64.html | 4.9 MB | H |
| ImageInfo (images.wdx) | WDX | Exif 2.8 (see Update) | ghisler.com | | M |
| old SecureFTP (plugin_sftp) | WFX | official SFTP 3.10 (see Update) | ghisler.com | | H |
| AceHelper | WFX | PROC 3.0 (see Update) | diskinternals.com | | M |
| ext2fs | WFX | DiskInternals Reader (see Update) | diskinternals.com | | H |
| UnInstTC | WFX | Uninstaller64, already installed | | | H |
| wmdmplug | WFX | WPD plugin, already installed | | | H |
| Services | WFX | Services2 0.8.1 | https://plugins.ghisler.com/fsplugins/wfx_services2.rar | 1.0 MB | H |
| envvar | WFX | Environment Variables Ex 2.0 | https://totalcmd.net/plugins/envvars2 | 449 KB | H |
| EventNT | WFX | EvtList 0.9.1 | https://totalcmd.net/plugins/EvtList | 391 KB | H |
| ntfs4tc | WFX | NTFS FileStreams 2.0.6b | https://totalcmd.net/plugins/NTFSFileStreams2 | 1.7 MB | M |
| PluginManager | WFX | "Plugins" 1.8.3 (or TC's own Configuration > Plugins) | https://totalcmd.net/plugins/plugins | 635 KB | H |
| RSS reader | WFX | RSS Reader 1.0.7 (different author) | https://totalcmd.net/plugins/wfx_rss | 313 KB | M |
| StartupGuard | WFX | Startups 0.4.0 | https://totalcmd.net/plugins/Startups | 1.1 MB | H |
| TempPanel | WFX | VirtualPanel 2.0.7 | https://totalcmd.net/plugins/virtualpanel | 168 KB | H |
| T-PoT (iPod/iPhone) | WFX | wfx_iOS 1.3 (same author) | https://totalcmd.net/plugins/wfx_iOS | 1.5 MB | H |
| Wipe | WFX | TC Wiper 1.0.2 beta | https://totalcmd.net/plugins/tc_wiper | 323 KB | H |
| CD Ripper | WFX | CD track 1.0.1.11 | https://totalcmd.net/plugins/tc-cd | 798 KB | M |
| HA | WCX | hawcx 1.2.0-beta1 | https://github.com/indrekis/HA_TCMD_plugin/releases | ? | M |
| img | WCX | FATImage 1.5.1-beta2 | https://github.com/indrekis/FATImage_TCMD_plugin/releases | ? | M |
| WCReg (.reg files) | WCX | decRegWCX 2014.07.07 | https://totalcmd.net/plugring/decReg.html | 840 KB | H |
| AudioConverter | WCX | newer Audioconverter by rg_software | forum thread only | ? | L |

## 3. Current (12)

iso 1.7.9, deb 1.0, GifWcx 1.3, unlzx 2.2, cdocprop 1.10, Back2Life 2.7, Registry 5.2,
Uninstaller64 1.01, VirtualDisk 1.3.3, HTMLView 1.2.6 (probably), LinkInfo 1.52, tc_jad 1.1.

## 4. Remove: obsolete (24)

| Plugin | Why |
|---|---|
| NokiaFS, MotoP2K, SGHFS, SymbFS | Phones from the 2000s, needing PC Suite, Symbian Connect and similar |
| CanonCam | Old Canon SDK; use the WPD plugin or a card reader |
| neropanel, TCBurner, complex | CD burning via Nero or old drivers |
| TWinAmp | Winamp remote control |
| POP3Plugin | POP3 without SSL |
| NetworkAlt | Page says Windows XP/2000 only |
| LanSeeker, fsnetstat | NetBIOS scanning and netstat; Windows and TC cover these |
| versions | Checked the PowerPack website's plugin lists, which no longer exist |
| IECache | Internet Explorer cache; IE is retired |
| flashview, SWFView, swflst | Flash Player is end-of-life |
| Playlist, arcview | TC's own Lister and archive handling cover these |
| tcCalendar | 32-bit only, marginal use |
| dbx | Outlook Express mail; keep 32-bit only if you still have DBX files |
| dsp | Visual C++ 6 project files |
| PPMd | Single-file PPMd format; TC's 7z handles PPMd inside archives |

## 5. Remove: built into TC 11 (4)

| Plugin | TC 11 feature |
|---|---|
| checksum | Files > Create/Verify checksums (CRC, MD5, SHA, SHA3) |
| bzip2dll | TC unpacks BZIP2 itself (history.txt; not stated on plugins.htm) |
| 7zip | TC 11 packs, unpacks and deletes in 7z internally |
| filesys | Ghisler's sample plugin; its fields match TC's built-in `tc` fields |

## 6. The remaining 32-bit-only plugins (16, re-checked 2026-12-02)

| Plugin | Type | Decision |
|---|---|---|
| msi-plus | WCX | Replaced by wcx_msi (Ladislav Zezula, 32+64-bit, prebuilt zip in its GitHub repository) |
| ResExtract | WCX | Replaced by Wcrez 2.0 (totalcmd.net, 32+64-bit) |
| AudioConverter | WCX | Replaced by Audioconverter 1.0 (rg_software, totalcmd.net; basic conversion through SoX) |
| img | WCX | Replaced by FATImage 1.5.1-beta2 (totalcmd.net, 32+64-bit; it can write, so keep backups) |
| AmpView | WLX | Removed: mMedia (64-bit, already in the pack) plays the same files |
| xBaseView | WLX | Removed: DBFViewer covers DBF (its MDB and other formats are lost) |
| NFOViewer | WLX | Removed: Lister shows NFO files with the DOS character set (key S) |
| Device Manager | WFX | Removed: devmgmt.msc |
| Shared Files (netmon) | WFX | Removed: fsmgmt.msc or `openfiles` |
| calendar | WFX | Removed: little use |
| aes | WCX | Kept 32-bit: the only 64-bit build is an unofficial 2013 beta port (VirusTotal 2/64). TC's own ZIP AES-256 encryption is the alternative |
| HA | WCX | Kept 32-bit: hawcx 1.2.0-beta1 (github.com/indrekis) is a beta with reported stalls |
| mbox | WCX | Kept 32-bit: no 64-bit version |
| DBLister (WLX + WFX) | WLX/WFX | Kept 32-bit: no 64-bit version |
| ADO Data Sources | WFX | Kept 32-bit: no 64-bit version |
| badcopy | WFX | Kept 32-bit: no 64-bit version |

The ones kept work only when Total Commander is started with `CommanderKit.exe /32`, or with
`Platform=32` in `CommanderKit.ini`.

The **Wcx6432** wrapper can load 32-bit packer plugins in 64-bit TC. Forum reports say it is
slow and cannot pack.

## 7. Unknown (1)

| Plugin | Note |
|---|---|
| BOOP (WFX, 64-bit) | Not found on ghisler.com, totalcmd.net or the forum |

## Notes

- In Lister, **press 8** to show a file through Windows' own preview handlers (Explorer's
  preview pane). With Office or a PDF reader installed, this covers several viewer plugins.
- Installed file versions do not always match release numbers. Some PowerPack builds were
  custom, so check each plugin's readme before replacing it.
- Packages from community authors (totalcmd.net, GitHub forks) are third-party code. Scan them,
  for example with VirusTotal, before installing.
