unit Launcher;

{ CommanderKit launcher: starts Total Commander with the pack's configuration.

  CommanderKit is inspired by and based on TC PowerPack 1.6 (2006) by Adam Bukowinski
  [BuKoX], and this launcher replaces its TCPowerPack.exe. That launcher read
  allUsersInstall from the registry, kept per-user configs in %APPDATA%\TC PowerPack\ and
  always ran the 32-bit totalcmd.exe. This one is portable only: it reads no registry and
  writes nothing outside its own folder. Every path is worked out at start-up from where
  the exe sits, so the folder can be copied anywhere.

  It is built as Win32 so it runs on every Windows, and picks the Total Commander that
  matches the system: TOTALCMD64.EXE on 64-bit Windows (x64 or ARM64), TOTALCMD.EXE on
  32-bit Windows. It runs
    <exe> /I="<dir>\conf\wincmd.ini" /F="<dir>\conf\wcx_ftp.ini" <params>
  A pack converted from TC PowerPack keeps working: when conf\wincmd.ini is missing,
  conf\pp_conf.ini and conf\pp_ftp.ini are used.

  Choice of exe, first match wins:
    1. /32 or /64 as the first parameter (removed before passing the rest on)
    2. Exe= in the ini file
    3. Platform=auto|64|32 in the ini file (default auto)
  When the chosen exe is missing, or cannot run on this machine, the other one is
  tried; TOTALCMD64.EXE is only tried on 64-bit Windows.

  Total Commander is looked for in the totalcmd\ subfolder first (TCDir= in the ini
  overrides), then next to the launcher. Nothing of the pack lives in totalcmd\, so it can
  be emptied and replaced by a new Total Commander version. For that:
    - COMMANDERKIT_ROOT is set to the launcher folder; the configuration refers to the
      pack's plugins, skins and tools as %COMMANDERKIT_ROOT%\..., since %COMMANDER_PATH%
      is totalcmd\
    - wincmd.key is kept next to the launcher and copied into the Total Commander folder
      when it is missing or older there

  Settings come from an ini file named after the exe (CommanderKit.ini).

  The unit compiles with Delphi and with Free Pascal. It calls the Unicode (W) Windows
  functions directly and has its own small string helpers, because Free Pascal 3.2's
  Windows and SysUtils units map to the ANSI versions. }

{$IFDEF FPC}
  {$MODE DELPHIUNICODE}
{$ENDIF}

interface

function Run: Integer;

implementation

uses
  {$IFDEF FPC} Windows {$ELSE} Winapi.Windows {$ENDIF};

const
  AppTitle = 'CommanderKit';
  ConfFile = 'wincmd.ini';
  FtpFile = 'wcx_ftp.ini';
  LegacyConfFile = 'pp_conf.ini';   // names used by TC PowerPack 1.6
  LegacyFtpFile = 'pp_ftp.ini';
  Exe32 = 'TOTALCMD.EXE';
  Exe64 = 'TOTALCMD64.EXE';
  TCDirName = 'totalcmd';
  KeyFile = 'wincmd.key';
  RootVar = 'COMMANDERKIT_ROOT';
  IniSection = 'Launcher';
  PathDelim = '\';

  MachineAmd64 = $8664;
  MachineArm64 = $AA64;
  ProcessorAmd64 = 9;
  ProcessorIA64 = 6;
  ProcessorArm64 = 12;
  ErrorBadExeFormat = 193;           // ERROR_BAD_EXE_FORMAT
  ErrorExeMachineTypeMismatch = 216; // ERROR_EXE_MACHINE_TYPE_MISMATCH

type
  TIsWow64Process2 = function(hProcess: THandle; out ProcessMachine,
    NativeMachine: Word): BOOL; stdcall;

{ --- string and path helpers }

function Trim(const S: string): string;
var
  First, Last: Integer;
begin
  First := 1;
  Last := Length(S);
  while (First <= Last) and (S[First] <= ' ') do
    Inc(First);
  while (Last >= First) and (S[Last] <= ' ') do
    Dec(Last);
  Result := Copy(S, First, Last - First + 1);
end;

function LastDelimiter(const S: string; C: Char): Integer;
begin
  Result := Length(S);
  while (Result > 0) and (S[Result] <> C) do
    Dec(Result);
end;

function ExtractFilePath(const FileName: string): string;
begin
  Result := Copy(FileName, 1, LastDelimiter(FileName, PathDelim));
end;

function IncludeTrailingPathDelimiter(const S: string): string;
begin
  Result := S;
  if (Result = '') or (Result[Length(Result)] <> PathDelim) then
    Result := Result + PathDelim;
end;

function ExcludeTrailingPathDelimiter(const S: string): string;
begin
  Result := S;
  if (Result <> '') and (Result[Length(Result)] = PathDelim) then
    SetLength(Result, Length(Result) - 1);
end;

function IsAbsolutePath(const S: string): Boolean;
begin
  Result := ((Length(S) >= 2) and (S[2] = ':')) or (Copy(S, 1, 2) = '\\');
end;

function SameTextAscii(const A, B: string): Boolean;
var
  I: Integer;
  CA, CB: Char;
begin
  Result := Length(A) = Length(B);
  I := 1;
  while Result and (I <= Length(A)) do
  begin
    CA := A[I];
    CB := B[I];
    if (CA >= 'a') and (CA <= 'z') then
      Dec(CA, 32);
    if (CB >= 'a') and (CB <= 'z') then
      Dec(CB, 32);
    Result := CA = CB;
    Inc(I);
  end;
end;

{ --- Windows wrappers }

procedure ShowError(const Msg: string);
begin
  MessageBoxW(0, PWideChar(Msg), AppTitle, MB_OK or MB_ICONERROR);
end;

function SysErrorMessage(Code: DWORD): string;
var
  Buf: array[0..1023] of WideChar;
  Len: DWORD;
begin
  Len := FormatMessageW(FORMAT_MESSAGE_FROM_SYSTEM or FORMAT_MESSAGE_IGNORE_INSERTS, nil,
    Code, 0, @Buf[0], Length(Buf), nil);
  SetString(Result, PWideChar(@Buf[0]), Len);
  Result := Trim(Result);
end;

function ModuleFileName: string;
var
  Buf: array[0..32767] of WideChar;
  Len: DWORD;
begin
  Len := GetModuleFileNameW(0, @Buf[0], Length(Buf));
  SetString(Result, PWideChar(@Buf[0]), Len);
end;

function ExpandFileName(const S: string): string;
var
  Buf: array[0..32767] of WideChar;
  Part: PWideChar;
  Len: DWORD;
begin
  Len := GetFullPathNameW(PWideChar(S), Length(Buf), @Buf[0], Part);
  if (Len = 0) or (Len >= DWORD(Length(Buf))) then
    Exit(S);
  SetString(Result, PWideChar(@Buf[0]), Len);
end;

function ExpandEnv(const S: string): string;
var
  Len: DWORD;
begin
  Len := ExpandEnvironmentStringsW(PWideChar(S), nil, 0);
  if Len = 0 then
    Exit(S);
  SetLength(Result, Len);
  ExpandEnvironmentStringsW(PWideChar(S), PWideChar(Result), Len);
  SetLength(Result, Len - 1);
end;

{ File's last-write time as a number; False when there is no such file. }
function GetFileTime64(const FileName: string; out Time: Int64): Boolean;
var
  Data: TWin32FindDataW;
  H: THandle;
begin
  H := FindFirstFileW(PWideChar(FileName), Data);
  Result := H <> INVALID_HANDLE_VALUE;
  if not Result then
    Exit;
  FindClose(H);
  Result := Data.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY = 0;
  Time := Int64(Data.ftLastWriteTime.dwHighDateTime) shl 32 or Data.ftLastWriteTime.dwLowDateTime;
end;

function FileExists(const FileName: string): Boolean;
var
  Time: Int64;
begin
  Result := GetFileTime64(FileName, Time);
end;

function ReadIni(const IniFile, Key, Default: string): string;
var
  Buf: array[0..1023] of WideChar;
  Len: DWORD;
begin
  Len := GetPrivateProfileStringW(IniSection, PWideChar(Key), PWideChar(Default), @Buf[0],
    Length(Buf), PWideChar(IniFile));
  SetString(Result, PWideChar(@Buf[0]), Len);
  Result := Trim(Result);
end;

{ --- launcher logic }

{ True on x64, ARM64 and IA64 Windows, also when this exe runs as 32-bit under WOW64. }
function Is64BitWindows: Boolean;
{$IFDEF CPU64BITS}
begin
  Result := True;
end;
{$ELSE}
var
  IsWow64Process2: TIsWow64Process2;
  ProcessMachine, NativeMachine: Word;
  SI: TSystemInfo;
begin
  { IsWow64Process2 (Windows 10 1511+) also reports ARM64 hosts correctly. }
  IsWow64Process2 := TIsWow64Process2(GetProcAddress(GetModuleHandleW('kernel32.dll'),
    PAnsiChar('IsWow64Process2')));
  if Assigned(IsWow64Process2) and
    IsWow64Process2(GetCurrentProcess, ProcessMachine, NativeMachine) then
    Exit((NativeMachine = MachineAmd64) or (NativeMachine = MachineArm64));
  GetNativeSystemInfo({$IFDEF FPC}@{$ENDIF}SI);
  Result := (SI.wProcessorArchitecture = ProcessorAmd64) or
    (SI.wProcessorArchitecture = ProcessorIA64) or
    (SI.wProcessorArchitecture = ProcessorArm64);
end;
{$ENDIF}

{ Command line after the program name, quoting left exactly as typed. }
function CommandLineTail: string;
var
  P: PWideChar;
begin
  P := GetCommandLineW;
  if P^ = '"' then
  begin
    Inc(P);
    while (P^ <> #0) and (P^ <> '"') do
      Inc(P);
    if P^ = '"' then
      Inc(P);
  end
  else
    while (P^ <> #0) and (P^ > ' ') do
      Inc(P);
  while (P^ <> #0) and (P^ <= ' ') do
    Inc(P);
  Result := P;
end;

{ Removes a leading /32 or /64 switch and returns 32 or 64; 0 when there is none. }
function TakeSwitch(var Tail: string): Integer;
var
  S: string;
begin
  Result := 0;
  if (Length(Tail) < 3) or ((Length(Tail) > 3) and (Tail[4] > ' ')) then
    Exit;
  S := Copy(Tail, 1, 3);
  if S = '/32' then
    Result := 32
  else if S = '/64' then
    Result := 64;
  if Result <> 0 then
    Tail := Trim(Copy(Tail, 4, MaxInt));
end;

{ Expands %VARS%; a relative path is taken relative to Dir. }
function ResolvePath(const Dir, Path: string): string;
var
  S: string;
begin
  S := ExpandEnv(Path);
  if IsAbsolutePath(S) then
    Result := ExpandFileName(S)
  else
    Result := ExpandFileName(IncludeTrailingPathDelimiter(Dir) + S);
end;

function StartProcess(const Exe, CmdLine, WorkDir: string): Boolean;
var
  SI: TStartupInfoW;
  PI: TProcessInformation;
  Buf: string;
begin
  Buf := CmdLine;
  UniqueString(Buf);
  FillChar(SI, SizeOf(SI), 0);
  FillChar(PI, SizeOf(PI), 0);
  SI.cb := SizeOf(SI);
  Result := CreateProcessW(PWideChar(Exe), PWideChar(Buf), nil, nil, False, 0, nil,
    PWideChar(WorkDir), SI, PI);
  if Result then
  begin
    CloseHandle(PI.hThread);
    CloseHandle(PI.hProcess);
  end;
end;

{ Total Commander in the totalcmd\ subfolder, or next to the launcher (flat layout). }
function FindTCDir(const Dir, Configured: string): string;
begin
  if Configured <> '' then
    Exit(IncludeTrailingPathDelimiter(ResolvePath(Dir, Configured)));
  Result := Dir + TCDirName + PathDelim;
  if not FileExists(Result + Exe64) and not FileExists(Result + Exe32) then
    Result := Dir;
end;

{ Copies the licence key from the launcher folder to TCDir when missing or older there,
  so emptying totalcmd\ for an update does not lose it. }
procedure SyncLicenseKey(const Dir, TCDir: string);
var
  Src, Dst: string;
  SrcTime, DstTime: Int64;
begin
  Src := Dir + KeyFile;
  Dst := TCDir + KeyFile;
  if SameTextAscii(Src, Dst) or not GetFileTime64(Src, SrcTime) then
    Exit;
  if not GetFileTime64(Dst, DstTime) or (SrcTime > DstTime) then
    CopyFileW(PWideChar(Src), PWideChar(Dst), False);
end;

{ --- skins

  CommanderKit.exe /skin <name> applies skins\<name>\ to the configuration and (re)starts
  Total Commander: files.dll becomes the file icon library (IconLib), drives.dll the drive
  icons (DriveLib), <name>.bar the button bar, <name>-vertical.bar the vertical bar between
  the panels (else the pack's VERTICAL.BAR) and the [colors] section of <name>.tpl the panel
  colours. /skin default goes back to Total Commander's own icons, DEFAULT.BAR and
  VERTICAL.BAR.
  Total Commander saves its settings when it closes, so a running copy is closed first. }

const
  SkinSwitch = '/skin';
  DefaultSkin = 'default';
  TCWindowClass = 'TTOTAL_CMD';
  CloseTimeoutMs = 15000;
  WM_CLOSE_ = $0010;
  SYNCHRONIZE_ = $00100000;
  PROCESS_QUERY_LIMITED_INFORMATION_ = $1000;

{ Imported here because Delphi's and Free Pascal's Windows units declare them differently }
function CKEnumWindows(lpEnumFunc: Pointer; lParam: LPARAM): BOOL; stdcall;
  external 'user32.dll' name 'EnumWindows';
function CKGetWindowThreadProcessId(hWnd: HWND; lpdwProcessId: PDWORD): DWORD; stdcall;
  external 'user32.dll' name 'GetWindowThreadProcessId';
function CKGetClassNameW(hWnd: HWND; lpClassName: PWideChar; nMaxCount: Integer): Integer; stdcall;
  external 'user32.dll' name 'GetClassNameW';
function CKPostMessageW(hWnd: HWND; Msg: UINT; wParam: WPARAM; lParam: LPARAM): BOOL; stdcall;
  external 'user32.dll' name 'PostMessageW';
function CKQueryFullProcessImageNameW(hProcess: THandle; dwFlags: DWORD; lpExeName: PWideChar;
  var lpdwSize: DWORD): BOOL; stdcall; external 'kernel32.dll' name 'QueryFullProcessImageNameW';

var
  { EnumWindows callback state }
  FoundWindows: array of HWND;
  FoundPids: array of DWORD;
  SearchDir: string;

function UpperW(const S: string): string;
begin
  Result := S;
  UniqueString(Result);
  if Result <> '' then
    CharUpperBuffW(PWideChar(Result), Length(Result));
end;

function ProcessImage(Pid: DWORD): string;
var
  H: THandle;
  Buf: array[0..1023] of WideChar;
  Len: DWORD;
begin
  Result := '';
  H := OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION_, False, Pid);
  if H = 0 then
    Exit;
  Len := Length(Buf);
  if CKQueryFullProcessImageNameW(H, 0, @Buf[0], Len) then
    SetString(Result, PWideChar(@Buf[0]), Len);
  CloseHandle(H);
end;

{ Collects Total Commander main windows whose program lives in SearchDir }
function CollectTCWindow(Wnd: HWND; Param: LPARAM): BOOL; stdcall;
var
  ClassBuf: array[0..63] of WideChar;
  ClassName: string;
  Pid: DWORD;
  N: Integer;
begin
  Result := True;
  N := CKGetClassNameW(Wnd, @ClassBuf[0], Length(ClassBuf));
  SetString(ClassName, PWideChar(@ClassBuf[0]), N);
  if ClassName <> TCWindowClass then
    Exit;
  Pid := 0;
  CKGetWindowThreadProcessId(Wnd, @Pid);
  if Copy(UpperW(ProcessImage(Pid)), 1, Length(SearchDir)) <> SearchDir then
    Exit;
  N := Length(FoundWindows);
  SetLength(FoundWindows, N + 1);
  SetLength(FoundPids, N + 1);
  FoundWindows[N] := Wnd;
  FoundPids[N] := Pid;
end;

{ Closes the Total Commander copies running from TCDir; True when none is left }
function CloseRunningTC(const TCDir: string; out WasRunning: Boolean): Boolean;
var
  I: Integer;
  H: THandle;
begin
  SetLength(FoundWindows, 0);
  SetLength(FoundPids, 0);
  SearchDir := UpperW(TCDir);
  CKEnumWindows(@CollectTCWindow, 0);
  WasRunning := Length(FoundWindows) > 0;
  Result := True;
  if not WasRunning then
    Exit;
  for I := 0 to High(FoundWindows) do
    CKPostMessageW(FoundWindows[I], WM_CLOSE_, 0, 0);
  for I := 0 to High(FoundPids) do
  begin
    H := OpenProcess(SYNCHRONIZE_, False, FoundPids[I]);
    if H <> 0 then
    begin
      if WaitForSingleObject(H, CloseTimeoutMs) <> WAIT_OBJECT_0 then
        Result := False;
      CloseHandle(H);
    end;
  end;
end;

procedure WriteConf(const ConfIni, Section, Key, Value: string);
begin
  if Value = '' then
    WritePrivateProfileStringW(PWideChar(Section), PWideChar(Key), nil, PWideChar(ConfIni))
  else
    WritePrivateProfileStringW(PWideChar(Section), PWideChar(Key), PWideChar(Value), PWideChar(ConfIni));
end;

{ Copies the key=value lines of Section in IniFile into the [Colors] section of ConfIni }
procedure CopyColors(const IniFile, Section, ConfIni: string);
var
  Buf: array[0..8191] of WideChar;
  Len: DWORD;
  P: PWideChar;
  Line: string;
  Eq: Integer;
begin
  Len := GetPrivateProfileSectionW(PWideChar(Section), @Buf[0], Length(Buf), PWideChar(IniFile));
  if Len = 0 then
    Exit;
  P := @Buf[0];
  while P^ <> #0 do
  begin
    Line := P;
    Inc(P, Length(Line) + 1);
    Eq := Pos('=', Line);
    if Eq > 1 then
      WriteConf(ConfIni, 'Colors', Trim(Copy(Line, 1, Eq - 1)), Trim(Copy(Line, Eq + 1, MaxInt)));
  end;
end;

{ Removes a leading "/skin <name>" from Tail and returns the name; '' when there is none }
function TakeSkin(var Tail: string): string;
var
  P, Start: Integer;
begin
  Result := '';
  if not SameTextAscii(Copy(Tail, 1, Length(SkinSwitch)), SkinSwitch) or
    (Length(Tail) <= Length(SkinSwitch)) or (Tail[Length(SkinSwitch) + 1] > ' ') then
    Exit;
  P := Length(SkinSwitch) + 1;
  while (P <= Length(Tail)) and (Tail[P] <= ' ') do
    Inc(P);
  if (P <= Length(Tail)) and (Tail[P] = '"') then
  begin
    Inc(P);
    Start := P;
    while (P <= Length(Tail)) and (Tail[P] <> '"') do
      Inc(P);
    Result := Copy(Tail, Start, P - Start);
    Inc(P);
  end
  else
  begin
    Start := P;
    while (P <= Length(Tail)) and (Tail[P] > ' ') do
      Inc(P);
    Result := Copy(Tail, Start, P - Start);
  end;
  Tail := Trim(Copy(Tail, P, MaxInt));
end;

{ Applies the skin; False when the user cancels or Total Commander does not close }
function ApplySkin(const Dir, ConfIni, TCDir, Skin: string): Boolean;
const
  DefaultColors: array[0..6] of string = ('InverseCursor=0', 'InverseSelection=0',
    'BackColor=-1', 'ForeColor=-1', 'MarkColor=-1', 'CursorColor=-1', 'CursorText=-1');
var
  SkinDir, Rel, Value: string;
  Running, IsDefault: Boolean;
  I, Eq: Integer;
begin
  Result := False;
  IsDefault := SameTextAscii(Skin, DefaultSkin);
  SkinDir := Dir + 'skins' + PathDelim + Skin + PathDelim;
  if not IsDefault and not FileExists(SkinDir + Skin + '.tpl') and
    not FileExists(SkinDir + 'files.dll') and not FileExists(SkinDir + Skin + '.bar') then
  begin
    ShowError('Skin not found: ' + Skin + sLineBreak + SkinDir);
    Exit;
  end;

  { Close a running Total Commander first, or it would overwrite the change when it exits }
  if not CloseRunningTC(TCDir, Running) then
  begin
    ShowError('Total Commander did not close, so the skin "' + Skin + '" was not applied.');
    Exit;
  end;

  if IsDefault then
  begin
    WriteConf(ConfIni, 'Configuration', 'IconLib', '');
    WriteConf(ConfIni, 'Configuration', 'DriveLib', '');
    WriteConf(ConfIni, 'Buttonbar', 'Buttonbar', '%' + RootVar + '%\DEFAULT.BAR');
    WriteConf(ConfIni, 'ButtonbarVertical', 'Buttonbar', '%' + RootVar + '%\VERTICAL.BAR');
    for I := 0 to High(DefaultColors) do
    begin
      Eq := Pos('=', DefaultColors[I]);
      WriteConf(ConfIni, 'Colors', Copy(DefaultColors[I], 1, Eq - 1), Copy(DefaultColors[I], Eq + 1, MaxInt));
    end;
  end
  else
  begin
    { Stored with %COMMANDERKIT_ROOT% so the pack stays portable }
    Rel := '%' + RootVar + '%\skins\' + Skin + '\';
    if FileExists(SkinDir + 'files.dll') then Value := Rel + 'files.dll' else Value := '';
    WriteConf(ConfIni, 'Configuration', 'IconLib', Value);
    if FileExists(SkinDir + 'drives.dll') then Value := Rel + 'drives.dll' else Value := '';
    WriteConf(ConfIni, 'Configuration', 'DriveLib', Value);
    if FileExists(SkinDir + Skin + '.bar') then Value := Rel + Skin + '.bar'
    else Value := '%' + RootVar + '%\DEFAULT.BAR';
    WriteConf(ConfIni, 'Buttonbar', 'Buttonbar', Value);
    { The vertical bar between the panels: <name>-vertical.bar, or the pack's VERTICAL.BAR }
    if FileExists(SkinDir + Skin + '-vertical.bar') then Value := Rel + Skin + '-vertical.bar'
    else Value := '%' + RootVar + '%\VERTICAL.BAR';
    WriteConf(ConfIni, 'ButtonbarVertical', 'Buttonbar', Value);
    CopyColors(SkinDir + Skin + '.tpl', 'colors', ConfIni);
  end;
  Result := True;
end;

function StartTC(const Exe, ConfIni, FtpIni, Tail, WorkDir: string): Boolean;
var
  CmdLine: string;
begin
  SyncLicenseKey(WorkDir, ExtractFilePath(Exe));
  CmdLine := '"' + Exe + '" /I="' + ConfIni + '" /F="' + FtpIni + '"';
  if Tail <> '' then
    CmdLine := CmdLine + ' ' + Tail;
  Result := StartProcess(Exe, CmdLine, WorkDir);
end;

function Run: Integer;
var
  ExePath, IniFile, Dir, TCDir, ConfDir, ConfIni, FtpIni, Tail, Wanted, Primary,
  Fallback: string;
  ExeSetting, ConfSetting, PlatformSetting, TCDirSetting, Skin: string;
  Switch: Integer;
  OS64, Want64: Boolean;
  Err: DWORD;
begin
  Result := 1;
  ExePath := ModuleFileName;
  Dir := ExtractFilePath(ExePath);
  { Settings file named after the exe: CommanderKit.exe reads CommanderKit.ini }
  IniFile := Copy(ExePath, 1, LastDelimiter(ExePath, '.') - 1) + '.ini';

  ExeSetting := ReadIni(IniFile, 'Exe', '');
  ConfSetting := ReadIni(IniFile, 'ConfDir', 'conf');
  PlatformSetting := ReadIni(IniFile, 'Platform', 'auto');
  TCDirSetting := ReadIni(IniFile, 'TCDir', '');
  ConfDir := IncludeTrailingPathDelimiter(ResolvePath(Dir, ConfSetting));
  ConfIni := ConfDir + ConfFile;
  FtpIni := ConfDir + FtpFile;
  { A pack converted from TC PowerPack 1.6 still has pp_conf.ini / pp_ftp.ini }
  if not FileExists(ConfIni) and FileExists(ConfDir + LegacyConfFile) then
  begin
    ConfIni := ConfDir + LegacyConfFile;
    FtpIni := ConfDir + LegacyFtpFile;
  end;
  TCDir := FindTCDir(Dir, TCDirSetting);
  { Inherited by Total Commander and its plugins }
  SetEnvironmentVariableW(RootVar, PWideChar(ExcludeTrailingPathDelimiter(Dir)));

  Tail := CommandLineTail;
  Switch := TakeSwitch(Tail);
  Skin := TakeSkin(Tail);
  if (Skin <> '') and not ApplySkin(Dir, ConfIni, TCDir, Skin) then
    Exit;
  OS64 := Is64BitWindows;
  Fallback := '';

  if (Switch = 0) and (ExeSetting <> '') then
    Primary := ResolvePath(Dir, ExeSetting)
  else
  begin
    if Switch <> 0 then
      Want64 := Switch = 64
    else if PlatformSetting = '64' then
      Want64 := True
    else if PlatformSetting = '32' then
      Want64 := False
    else
      Want64 := OS64;

    if Want64 then
    begin
      Primary := TCDir + Exe64;
      Fallback := TCDir + Exe32;
    end
    else
    begin
      Primary := TCDir + Exe32;
      if OS64 then
        Fallback := TCDir + Exe64;
    end;
  end;

  Wanted := Primary;
  if not FileExists(Primary) then
  begin
    Primary := Fallback;
    Fallback := '';
  end;
  if (Primary = '') or not FileExists(Primary) then
  begin
    ShowError('Total Commander was not found:' + sLineBreak + Wanted);
    Exit;
  end;

  if not StartTC(Primary, ConfIni, FtpIni, Tail, Dir) then
  begin
    { e.g. /64 on 32-bit Windows, or x64 on ARM64 Windows 10 }
    Err := GetLastError;
    if ((Err = ErrorBadExeFormat) or (Err = ErrorExeMachineTypeMismatch)) and
      (Fallback <> '') and FileExists(Fallback) and
      StartTC(Fallback, ConfIni, FtpIni, Tail, Dir) then
      Exit(0);
    ShowError('Cannot start ' + Primary + sLineBreak + SysErrorMessage(Err));
    Exit;
  end;
  Result := 0;
end;

end.
