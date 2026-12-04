program V16VisualHost;
{$mode objfpc}{$H+}{$codepage utf8}
{$R ../app.res}
// Isolated interactive QA host. Never reads or writes the user's live config,
// never registers global hotkeys, and does not replace the running application.
uses Interfaces,Forms,SysUtils,Windows,SettingsDialog,AppConfig,DesktopServices,TestWindowIsolation;
var Settings:TClockSettingsForm;Sandbox:string;Page:Integer;
begin
  Sandbox:=ExpandFileName('lib\design-parity\interactive-'+IntToStr(GetCurrentProcessId));
  ForceDirectories(Sandbox);SetEnvironmentVariable('LOCALAPPDATA',PChar(Sandbox));
  Application.Initialize;Application.Title:='V16 设计对照测试';
  InitializeTestDesktopServices;HideTestApplicationWindow;
  Settings:=TClockSettingsForm.CreateSettings(nil,LoadConfig);
  try
    Settings.Caption:='V16 设计对照测试';Settings.Position:=poScreenCenter;
    Page:=StrToIntDef(ParamStr(1),0);Settings.SelectToolPage(Page);
    Settings.Show;
    while Settings.Visible do begin Application.ProcessMessages;Sleep(15);end;
  finally Settings.Free;StopServices;end;
end.
