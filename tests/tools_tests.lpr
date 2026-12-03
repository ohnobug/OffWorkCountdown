program ToolsTests;
{$mode objfpc}{$H+}{$codepage utf8}
uses SysUtils, Windows, Classes, IniFiles, ToolsConfig, AppConfig;
var Count:Integer=0; M,K:UINT; C,D:TDesktopToolsConfig; ErrorText,OldBase,TempBase:string;
    I:TMemIniFile;G:TGUID;
procedure Check(Value:Boolean; const Name:string);
begin Inc(Count); if not Value then begin WriteLn('FAIL: ',Name); Halt(1); end; end;
begin
  Check(ParseHotkey('F1',M,K) and (M=0) and (K=VK_F1),'default screenshot key');
  Check(ParseHotkey('F2',M,K) and (K=VK_F2),'default recorder key');
  Check(ParseHotkey('F3',M,K) and (K=VK_F3),'default streaming key');
  Check(ParseHotkey('Ctrl+Alt+A',M,K) and (M=MOD_CONTROL or MOD_ALT) and (K=Ord('A')),'modified key');
  Check(ParseHotkey('shift + f11',M,K) and (M=MOD_SHIFT) and (K=VK_F11),'case and spaces');
  Check(not ParseHotkey('F12',M,K),'reserved debugger key rejected');
  Check(not ParseHotkey('Ctrl+Ctrl+A',M,K),'duplicate modifier rejected');
  Check(not ParseHotkey('Ctrl+Alt',M,K),'missing key rejected');
  Check(not ParseHotkey('F0',M,K),'invalid function key rejected');
  Check(not ParseHotkey('A+B',M,K),'multiple keys rejected');
  OldBase:=SysUtils.GetEnvironmentVariable('LOCALAPPDATA');
  CreateGUID(G);TempBase:=ExpandFileName('lib\tests\tools-config-'+GUIDToString(G));
  Windows.SetEnvironmentVariable('LOCALAPPDATA',PChar(TempBase));
  try
    C:=LoadToolsConfig;
    Check((C.ScreenshotKey='F1')and(C.RecordKey='F2')and(C.LiveKey='F3'),'defaults without config');
    Check(ValidateToolsConfig(C,ErrorText),'default configuration valid');
    D:=C;D.ScreenshotKey:='';D.RecordKey:='';D.LiveKey:='';Check(ValidateToolsConfig(D,ErrorText),'empty shortcuts disable global registration without losing actions');
    C.RecordKey:='f1'; Check(not ValidateToolsConfig(C,ErrorText),'case-insensitive key collision');
    C.RecordKey:='F2'; C.LivePort:=80; Check(not ValidateToolsConfig(C,ErrorText),'privileged stream port rejected');
    C.LivePort:=8765; C.LiveQuality:=100; Check(not ValidateToolsConfig(C,ErrorText),'invalid image quality rejected');
    C.LiveQuality:=75; C.ScreenshotKey:='Ctrl+Alt+S'; C.RecordFPS:=25;
    C.ScreenshotDir:=TempBase+'\截图 folder'; C.RecordDir:=TempBase+'\录屏 folder';
    SaveToolsConfig(C); D:=LoadToolsConfig;
    Check((D.ScreenshotKey=C.ScreenshotKey)and(D.RecordFPS=25),'settings persist');
    Check((D.RecordDir=C.RecordDir)and(D.ScreenshotDir=C.ScreenshotDir),'Unicode folders persist');
    Check(not FileExists(ExtractFilePath(ConfigFileName)+'tools.ini.tmp'),'atomic config replacement');
    Check(not FileExists(ConfigFileName),'clock configuration untouched');
    I:=TMemIniFile.Create(ExtractFilePath(ConfigFileName)+'tools.ini');
    try I.WriteInteger('Live','FPS',999); I.WriteInteger('Live','Port',-1); I.UpdateFile; finally I.Free; end;
    D:=LoadToolsConfig;
    Check((D.LiveFPS=15)and(D.LivePort=8765),'corrupt numeric values repaired');
  finally Windows.SetEnvironmentVariable('LOCALAPPDATA',PChar(OldBase)); end;
  WriteLn('PASS: ',Count,' tools configuration and hotkey checks');
end.
