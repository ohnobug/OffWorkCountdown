program PortableV16Tests;
{$mode objfpc}{$H+}{$codepage utf8}
uses Interfaces,Forms,Windows,Classes,SysUtils,AppConfig,ToolsConfig,V16Storage,WidgetModel,CursorThemes,NativeShare;
var Root,Shared:string;C:TDesktopToolsConfig;Clocks:TClockCollection;Clock:TClockInstance;Cursor:TCursorManager;Share:TNativeShare;SC:TShareConfig;N:Integer;
procedure Check(OK:Boolean;const S:string);begin Inc(N);if not OK then raise Exception.Create(S);WriteLn('PASS ',S);end;
begin
  Application.Initialize;Root:=ExtractFilePath(ExpandFileName(ParamStr(0)));Shared:=Root+'共享文件';
  Check(IsPortableMode,'portable marker is present');Check(ConfigFileName=Root+'data\config.json','all settings are beside executable');
  Clocks:=TClockCollection.Create;Cursor:=TCursorManager.Create(False);Share:=TNativeShare.Create;
  try
    C:=LoadToolsConfig;
    if ParamStr(1)='seed' then begin
      C.ScreenshotDir:=Root+'screenshots';C.RecordDir:=Root+'recordings';C.ScreenshotKey:='';C.RecordKey:='';C.LiveKey:='';SaveToolsConfig(C);
      Clock:=Clocks.Add(33);Clock.Name:='独立圆盘';Clock.Zone:='Tokyo Standard Time';Clock.Locked:=True;Clock.ClickThrough:=True;Clocks.Save;
      Cursor.SelectTheme(0);Cursor.Scale:=125;Cursor.SetHotspot(5,7,8);Cursor.Save;
      ForceDirectories(Shared);SC.Root:=Shared;SC.Address:='127.0.0.1';SC.Port:=18764;SC.Upload:=True;SC.Enabled:=False;Share.Configure(SC);
    end;
    C:=LoadToolsConfig;Check((C.ScreenshotDir=Root+'screenshots')and(C.RecordDir=Root+'recordings'),'media paths follow relocated root');
    Check((Clocks.Count=1)and(Clocks.Item(0).Name='独立圆盘')and Clocks.Item(0).Locked and Clocks.Item(0).ClickThrough,'clock collection restores independent configuration');
    Check((Cursor.Count=25)and(Cursor.Selected=0)and(Cursor.Scale=125),'cursor theme and scale restore without global application');
    Check((Share.Config.Root=Shared)and Share.Config.Upload and not Share.Running,'share directory follows relocated root and remains stopped');
    Check((StatePath('widgets')=ConfigFileName)and(StatePath('cursor')=ConfigFileName)and(StatePath('share')=ConfigFileName),'clock, cursor and share use the same JSON file');
    Check(not FileExists(Root+'data\settings.ini')and not FileExists(Root+'data\tools.ini')and not FileExists(Root+'data\widgets.json')and not FileExists(Root+'data\cursor.json')and not FileExists(Root+'data\share.json'),'no separate legacy configuration files are generated');
    Check(not FileExists(Root+'runtime\ffmpeg.exe')and not FileExists(Root+'runtime\ffprobe.exe'),'portable recording has no external video encoder');
    Check(not FileExists(Root+'runtime\python\python.exe'),'portable core starts without Python');
  finally Share.Free;Cursor.Free;Clocks.Free;end;
  WriteLn('PASS ',N,' portable V16 checks');
end.
