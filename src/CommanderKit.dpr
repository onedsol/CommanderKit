program CommanderKit;

{ Builds with Delphi (src\CommanderKit.dproj) and with Free Pascal
  (scripts\build-launcher.ps1). Version info, manifest and icon come from
  CommanderKit.rc in both. }

{$APPTYPE GUI}  // no console window; Free Pascal's default is a console program
{$IFDEF FPC}
  {$MODE DELPHIUNICODE}
  {$R CommanderKit.rc}
{$ELSE}
  {$R 'CommanderKit.res' 'CommanderKit.rc'}
{$ENDIF}

uses
  Launcher in 'Launcher.pas';

begin
  ExitCode := Run;
end.
