program ConfigAdapterTests;
{$mode objfpc}{$H+}{$codepage utf8}
uses SysUtils,Classes,Windows,fpjson,AppConfig,ToolsConfig,V16Storage,ConfigStore;
var Base,Folder,Previous,ExpectedShot:string;G:TGUID;C:TClockConfig;T:TDesktopToolsConfig;O:TJSONObject;Checks:Integer;
procedure Check(OK:Boolean;const S:string);begin Inc(Checks);if not OK then raise Exception.Create(S);WriteLn('PASS ',S);end;
procedure WriteUTF8(const Path,Data:string);
var F:THandle;Written:DWORD;
begin F:=CreateFileW(PWideChar(UTF8Decode(Path)),GENERIC_WRITE,0,nil,CREATE_ALWAYS,FILE_ATTRIBUTE_NORMAL,0);if F=INVALID_HANDLE_VALUE then RaiseLastOSError;try if Length(Data)>0 then if not WriteFile(F,Data[1],Length(Data),Written,nil)or(Written<>DWORD(Length(Data)))then RaiseLastOSError;finally CloseHandle(F);end;end;
begin
 SetMultiByteConversionCodePage(CP_UTF8);SetMultiByteRTLFileSystemCodePage(CP_UTF8);DefaultSystemCodePage:=CP_UTF8;
 CreateGUID(G);Previous:=SysUtils.GetEnvironmentVariable('LOCALAPPDATA');Base:=ExpandFileName('lib\tests\统一配置适配-'+GUIDToString(G));SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(Base)));Folder:=IncludeTrailingPathDelimiter(Base)+'OffWorkCountdown';ForceDirectories(Folder);ExpectedShot:=Base+'\截图 空间';
 try
  WriteUTF8(Folder+'\settings.ini','[Schedule]'+LineEnding+'StartMinute=570'+LineEnding+'EndMinute=1140'+LineEnding+'MorningMinutes=180'+LineEnding+'AfternoonMinutes=270'+LineEnding+'WorkDaysMask=31'+LineEnding+'[Income]'+LineEnding+'DailyPayCents=34567'+LineEnding+'[Labels]'+LineEnding+'Start=准备'+LineEnding+'End='+LineEnding+'Income=所得'+LineEnding+'Currency='+LineEnding);
  WriteUTF8(Folder+'\tools.ini','[Screenshot]'+LineEnding+'Hotkey=F8'+LineEnding+'Directory='+ExpectedShot+LineEnding+'SaveHistory=0'+LineEnding+'[Recording]'+LineEnding+'Hotkey=F9'+LineEnding+'FPS=24'+LineEnding+'[Live]'+LineEnding+'Hotkey=F10'+LineEnding+'MaxViewers=7'+LineEnding);
  WriteUTF8(Folder+'\widgets.json','{"instances":[{"id":"adapter-test","template":33,"name":"独立圆盘","enabled":false}]}');
  WriteUTF8(Folder+'\cursor.json','{"selected":0,"scale":125,"enabled":false,"animated":true}');
  WriteUTF8(Folder+'\share.json','{"port":18765,"upload":true,"enabled":false,"root":".\\共享目录"}');
  C:=LoadConfig;T:=LoadToolsConfig;
  Check((C.StartMinute=570)and(C.EndMinute=1140)and(C.MorningMinutes=180)and(C.AfternoonMinutes=270),'legacy paid schedule migrates through typed adapter');
  Check((C.DailyPayCents=34567)and(C.StartLabel='准备')and(C.EndLabel='')and(C.IncomeLabel='所得')and(C.CurrencyText=''),'legacy Chinese and empty labels remain exact');
  Check((T.ScreenshotKey='F8')and(T.RecordKey='F9')and(T.LiveKey='F10')and(T.RecordFPS=24)and(T.LiveMaxViewers=7)and not T.SaveScreenshotHistory,'legacy hotkeys, numbers and bools migrate');
  Check((T.RecordStopKey='F9')and(T.LiveStopKey='F10')and(T.RecordPauseKey='Ctrl+F2'),'legacy start keys also initialize their stop action without losing custom keys');
  Check(T.ScreenshotDir=ExpectedShot,'legacy Chinese path remains UTF-8');
  Check((ConfigFileName=Folder+'\config.json')and(StatePath('widgets')=ConfigFileName)and(StatePath('share')=ConfigFileName),'all typed and generic adapters share one path');
  O:=LoadState('widgets');try Check((O.Arrays['instances'].Count=1)and(O.Arrays['instances'].Objects[0].Get('name','')='独立圆盘'),'legacy widget array is preserved');finally O.Free;end;
  O:=LoadState('cursor');try Check(O.Get('scale',0)=125,'legacy cursor config is preserved');finally O.Free;end;
  O:=LoadState('share');try Check(O.Get('upload',False)and(O.Get('port',0)=18765),'legacy share config is preserved');finally O.Free;end;
  O:=TJSONObject.Create;try O.Add('未知分区','保留');SaveState('futureSection',O);finally O.Free;end;
  C.X:=-2560;SaveConfig(C);T.RecordFPS:=60;SaveToolsConfig(T);
  C:=LoadConfig;T:=LoadToolsConfig;Check((C.X=-2560)and(T.RecordFPS=60)and(C.EndLabel=''),'typed adapters save without overwriting each other');
  O:=LoadState('futureSection');try Check(O.Get('未知分区','')='保留','typed saves preserve unknown root sections');finally O.Free;end;
  O:=LoadState('widgets');try Check(O.Arrays['instances'].Objects[0].Get('id','')='adapter-test','typed saves preserve generic widget state');finally O.Free;end;
  Check(not FileExists(Folder+'\settings.ini')and not FileExists(Folder+'\tools.ini')and not FileExists(Folder+'\widgets.json')and not FileExists(Folder+'\cursor.json')and not FileExists(Folder+'\share.json'),'successful migration archives all old config files');
  WriteLn('PASS ',Checks,' unified adapter migration checks');
 finally SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(Previous)));end;
end.
