program PortableProbe;
{$mode objfpc}{$H+}
uses SysUtils, Classes, AppConfig, ToolsConfig, RecordingLibrary;
var C:TDesktopToolsConfig; Clock:TClockConfig; Root,IndexPath,Movie:string; F:TFileStream; L:TRecordingLibrary;
procedure Check(OK:Boolean; const Name:string);
begin if not OK then begin WriteLn('FAIL: '+Name); Halt(1); end; WriteLn('PASS: '+Name); end;
begin
  Root:=ExtractFilePath(ExpandFileName(ParamStr(0))); Check(IsPortableMode,'portable marker enabled');
  Check(ConfigFileName=Root+'data\settings.ini','settings stay beside executable');
  C:=LoadToolsConfig;
  Check((C.ScreenshotDir=Root+'screenshots')and(C.RecordDir=Root+'recordings'),'media folders resolve beside executable');
  IndexPath:=Root+'data\media-library.json'; Movie:=C.RecordDir+'\sample.mp4';
  if ParamStr(1)='seed' then
  begin
    Clock:=LoadConfig; SaveConfig(Clock); SaveToolsConfig(C); ForceDirectories(C.RecordDir);
    F:=TFileStream.Create(Movie,fmCreate); F.Free;
    L:=TRecordingLibrary.Create(IndexPath); try L.Add(Movie,1234,320,180); finally L.Free; end;
  end;
  L:=TRecordingLibrary.Create(IndexPath);
  try L.Refresh(C.RecordDir,''); Check((L.Count=1)and(L[0].FileName=Movie)and(L[0].DurationMS=1234),'media index resolves after directory relocation');
  finally L.Free; end;
end.
