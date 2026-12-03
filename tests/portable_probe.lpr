program PortableProbe;
{$mode objfpc}{$H+}
uses SysUtils, Classes, Windows, AppConfig, ToolsConfig, RecordingLibrary, ConfigStore, fpjson;
var C:TDesktopToolsConfig; Clock:TClockConfig; Root,IndexPath,Movie:string; F:TFileStream; L:TRecordingLibrary; Data:TJSONData;
procedure Check(OK:Boolean; const Name:string);
begin if not OK then begin WriteLn('FAIL: '+Name); Halt(1); end; WriteLn('PASS: '+Name); end;
begin
  SetMultiByteConversionCodePage(CP_UTF8);SetMultiByteRTLFileSystemCodePage(CP_UTF8);DefaultSystemCodePage:=CP_UTF8;
  Root:=ExtractFilePath(ExtractFileDir(ConfigFileName)); Check(IsPortableMode,'portable marker enabled');
  Check(ConfigFileName=Root+'data\config.json','single JSON configuration stays beside executable');
  Check(ToolsRoot=ExcludeTrailingPathDelimiter(Root),'tool assets resolve beside the executable in Unicode paths');
  C:=LoadToolsConfig;
  if(C.ScreenshotDir<>Root+'screenshots')or(C.RecordDir<>Root+'recordings')then begin
    WriteLn('Expected root: ',Root);WriteLn('Screenshot directory: ',C.ScreenshotDir);WriteLn('Recording directory: ',C.RecordDir);
  end;
  Check((C.ScreenshotDir=Root+'screenshots')and(C.RecordDir=Root+'recordings'),'media folders resolve beside executable');
  IndexPath:=ConfigFileName; Movie:=C.RecordDir+'\sample.mp4';
  if ParamStr(1)='seed' then
  begin
    Clock:=LoadConfig; SaveConfig(Clock); SaveToolsConfig(C); ForceDirectories(C.RecordDir);
    F:=TFileStream.Create(Movie,fmCreate); F.Free;
    L:=TRecordingLibrary.Create(IndexPath); try L.Add(Movie,1234,320,180); finally L.Free; end;
  end;
  L:=TRecordingLibrary.Create(IndexPath);
  try L.Refresh(C.RecordDir,''); Check((L.Count=1)and(L[0].FileName=Movie)and(L[0].DurationMS=1234),'media index resolves after directory relocation');
  finally L.Free; end;
  Data:=LoadConfigValue('mediaLibrary');try Check((Data is TJSONArray)and(TJSONArray(Data).Count=1),'portable media index is stored inside config.json');finally Data.Free;end;
end.
