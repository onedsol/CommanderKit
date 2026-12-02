program TCPowerPack;

{ Builds with Delphi (src\TCPowerPack.dproj) and with Free Pascal
  (scripts\build-launcher.ps1). Version info, manifest and icon come from
  TCPowerPack.rc in both. }

{$APPTYPE GUI}  // no console window; Free Pascal's default is a console program
{$IFDEF FPC}
  {$MODE DELPHIUNICODE}
  {$R TCPowerPack.rc}
{$ELSE}
  {$R 'TCPowerPack.res' 'TCPowerPack.rc'}
{$ENDIF}

uses
  Launcher in 'Launcher.pas';

begin
  ExitCode := Run;
end.
