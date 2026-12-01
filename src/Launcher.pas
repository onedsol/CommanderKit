unit Launcher;

{ Portable replacement for TCPowerPack.exe 1.6 (BuKoX).

  The original launcher read allUsersInstall from the registry, kept per-user configs in
  %APPDATA%\TC PowerPack\ and always ran the 32-bit totalcmd.exe. This version is
  portable only: it reads no registry and writes nothing outside its own folder. Every
  path is worked out at start-up from where the exe sits, so the folder can be copied
  anywhere.

  It is built as Win32 so it runs on every Windows, and picks the Total Commander that
  matches the system: TOTALCMD64.EXE on 64-bit Windows (x64 or ARM64), TOTALCMD.EXE on
  32-bit Windows. It runs
    <exe> /I="<dir>\conf\pp_conf.ini" /F="<dir>\conf\pp_ftp.ini" <params>

  Choice of exe, first match wins:
    1. /32 or /64 as the first parameter (removed before passing the rest on)
    2. Exe= in the ini file
    3. Platform=auto|64|32 in the ini file (default auto)
  When the chosen exe is missing, or cannot run on this machine, the other one is
  tried; TOTALCMD64.EXE is only tried on 64-bit Windows.

  Total Commander is looked for in the totalcmd\ subfolder first (TCDir= in the ini
  overrides), then next to the launcher. Nothing of the pack lives in totalcmd\, so it can
  be emptied and replaced by a new Total Commander version. For that:
    - TCPP_ROOT is set to the launcher folder; the configuration refers to the pack's
      plugins, skins and tools as %TCPP_ROOT%\..., since %COMMANDER_PATH% is totalcmd\
    - wincmd.key is kept next to the launcher and copied into the Total Commander folder
      when it is missing or older there

  Settings come from an ini file named after the exe (TCPowerPack.ini). }

interface

function Run: Integer;

implementation

uses
  Winapi.Windows, System.SysUtils, System.IniFiles;

const
  AppTitle = 'TC PowerPack';
  ConfFile = 'pp_conf.ini';
  FtpFile = 'pp_ftp.ini';
  Exe32 = 'TOTALCMD.EXE';
  Exe64 = 'TOTALCMD64.EXE';
  TCDirName = 'totalcmd';
  KeyFile = 'wincmd.key';
  RootVar = 'TCPP_ROOT';

  MachineAmd64 = $8664;
  MachineArm64 = $AA64;
  ProcessorArm64 = 12;

type
  TIsWow64Process2 = function(hProcess: THandle; out ProcessMachine,
    NativeMachine: Word): BOOL; stdcall;

procedure ShowError(const Msg: string);
begin
  MessageBox(0, PChar(Msg), AppTitle, MB_OK or MB_ICONERROR);
end;

function ProgramDir: string;
begin
  Result := ExtractFilePath(ParamStr(0));
end;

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
  @IsWow64Process2 := GetProcAddress(GetModuleHandle(kernel32), 'IsWow64Process2');
  if Assigned(IsWow64Process2) and
    IsWow64Process2(GetCurrentProcess, ProcessMachine, NativeMachine) then
    Exit((NativeMachine = MachineAmd64) or (NativeMachine = MachineArm64));
  GetNativeSystemInfo(SI);
  Result := (SI.wProcessorArchitecture = PROCESSOR_ARCHITECTURE_AMD64) or
    (SI.wProcessorArchitecture = PROCESSOR_ARCHITECTURE_IA64) or
    (SI.wProcessorArchitecture = ProcessorArm64);
end;
{$ENDIF}

{ Command line after the program name, quoting left exactly as typed. }
function CommandLineTail: string;
var
  P: PChar;
begin
  P := GetCommandLine;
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
  if SameText(S, '/32') then
    Result := 32
  else if SameText(S, '/64') then
    Result := 64;
  if Result <> 0 then
    Tail := TrimLeft(Copy(Tail, 4, MaxInt));
end;

function ExpandEnv(const S: string): string;
var
  Len: DWORD;
begin
  Len := ExpandEnvironmentStrings(PChar(S), nil, 0);
  if Len = 0 then
    Exit(S);
  SetLength(Result, Len);
  ExpandEnvironmentStrings(PChar(S), PChar(Result), Len);
  SetLength(Result, Len - 1);
end;

{ Expands %VARS%; a relative path is taken relative to Dir. }
function ResolvePath(const Dir, Path: string): string;
var
  S: string;
begin
  S := ExpandEnv(Path);
  if ExtractFileDrive(S) <> '' then
    Result := ExpandFileName(S)
  else
    Result := ExpandFileName(IncludeTrailingPathDelimiter(Dir) + S);
end;

function StartProcess(const Exe, CmdLine, WorkDir: string): Boolean;
var
  SI: TStartupInfo;
  PI: TProcessInformation;
  Buf: string;
begin
  Buf := CmdLine;
  UniqueString(Buf);
  FillChar(SI, SizeOf(SI), 0);
  SI.cb := SizeOf(SI);
  Result := CreateProcess(PChar(Exe), PChar(Buf), nil, nil, False, 0, nil,
    PChar(WorkDir), SI, PI);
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
  SrcAge, DstAge: TDateTime;
begin
  Src := Dir + KeyFile;
  Dst := TCDir + KeyFile;
  if SameText(Src, Dst) or not FileAge(Src, SrcAge) then
    Exit;
  if not FileAge(Dst, DstAge) or (SrcAge > DstAge) then
    CopyFile(PChar(Src), PChar(Dst), False);
end;

function StartTC(const Exe, ConfDir, Tail, WorkDir: string): Boolean;
begin
  SyncLicenseKey(WorkDir, ExtractFilePath(Exe));
  Result := StartProcess(Exe, TrimRight(Format('"%s" /I="%s" /F="%s" %s',
    [Exe, ConfDir + ConfFile, ConfDir + FtpFile, Tail])), WorkDir);
end;

function Run: Integer;
var
  Dir, TCDir, ConfDir, Tail, Wanted, Primary, Fallback: string;
  ExeSetting, ConfSetting, PlatformSetting, TCDirSetting: string;
  Ini: TIniFile;
  Switch: Integer;
  OS64, Want64: Boolean;
  Err: DWORD;
begin
  Result := 1;
  Dir := ProgramDir;

  Ini := TIniFile.Create(ChangeFileExt(ParamStr(0), '.ini'));
  try
    ExeSetting := Trim(Ini.ReadString('Launcher', 'Exe', ''));
    ConfSetting := Trim(Ini.ReadString('Launcher', 'ConfDir', 'conf'));
    PlatformSetting := Trim(Ini.ReadString('Launcher', 'Platform', 'auto'));
    TCDirSetting := Trim(Ini.ReadString('Launcher', 'TCDir', ''));
  finally
    Ini.Free;
  end;
  ConfDir := IncludeTrailingPathDelimiter(ResolvePath(Dir, ConfSetting));
  TCDir := FindTCDir(Dir, TCDirSetting);
  { Inherited by Total Commander and its plugins }
  SetEnvironmentVariable(RootVar, PChar(ExcludeTrailingPathDelimiter(Dir)));

  Tail := CommandLineTail;
  Switch := TakeSwitch(Tail);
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

  if not StartTC(Primary, ConfDir, Tail, Dir) then
  begin
    { e.g. /64 on 32-bit Windows, or x64 on ARM64 Windows 10 }
    Err := GetLastError;
    if ((Err = ERROR_BAD_EXE_FORMAT) or (Err = ERROR_EXE_MACHINE_TYPE_MISMATCH)) and
      (Fallback <> '') and FileExists(Fallback) and
      StartTC(Fallback, ConfDir, Tail, Dir) then
      Exit(0);
    ShowError('Cannot start ' + Primary + sLineBreak + SysErrorMessage(Err));
    Exit;
  end;
  Result := 0;
end;

end.
