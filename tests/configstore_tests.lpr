program ConfigStoreTests;
{$mode objfpc}{$H+}{$codepage utf8}
uses Classes,SysUtils,Windows,fpjson,jsonparser,ConfigStore;

type
  TWriter=class(TThread)
    Index:Integer;Error:string;
    procedure Execute;override;
  end;
var Base,OriginalEnv,ProfileRoot,Path,Folder,Archive,LegacyINI:string;Checks,I,J:Integer;
  O,A,B:TJSONObject;D,V:TJSONData;S,T:TJsonSettings;H:THandle;Failed:Boolean;
  Threads:array[0..3]of TWriter;Processes:array[0..2]of TProcessInformation;

procedure Check(OK:Boolean;const Text:string);
begin Inc(Checks);if not OK then raise Exception.Create(Text);WriteLn('PASS ',Text);end;
function W(const S:string):UnicodeString;inline;
begin Result:=UTF8Decode(S);end;
procedure InitUTF8;
begin SetMultiByteConversionCodePage(CP_UTF8);SetMultiByteRTLFileSystemCodePage(CP_UTF8);DefaultSystemCodePage:=CP_UTF8;end;
procedure WriteFileText(const Name,Text:string);
var Handle:THandle;N:DWORD;
begin
  ForceDirectories(ExtractFileDir(Name));Handle:=CreateFileW(PWideChar(W(Name)),GENERIC_WRITE,0,nil,CREATE_ALWAYS,FILE_ATTRIBUTE_NORMAL,0);
  if Handle=INVALID_HANDLE_VALUE then RaiseLastOSError;
  try if Length(Text)>0 then if not WriteFile(Handle,Text[1],Length(Text),N,nil)or(N<>DWORD(Length(Text)))then RaiseLastOSError;
  finally CloseHandle(Handle);end;
end;
function ReadFileText(const Name:string):string;
var Stream:TFileStream;
begin Stream:=TFileStream.Create(Name,fmOpenRead or fmShareDenyNone);try SetLength(Result,Stream.Size);if Length(Result)>0 then Stream.ReadBuffer(Result[1],Length(Result));finally Stream.Free;end;end;
function RawRoot:TJSONObject;
begin Result:=TJSONObject(GetJSON(ReadFileText(Path),True));end;
procedure Profile(const Name:string);
begin ProfileRoot:=Base+'\'+Name;SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(W(ProfileRoot)));Path:=UnifiedConfigFileName;Folder:=ExtractFileDir(Path);end;
function FirstFolder(const Pattern:string):string;
var Search:TSearchRec;
begin Result:='';if FindFirst(Pattern,faDirectory,Search)=0 then try repeat
  if(Search.Attr and faDirectory)<>0 then begin Result:=ExtractFilePath(Pattern)+Search.Name;Break;end;
until FindNext(Search)<>0;finally SysUtils.FindClose(Search);end;end;
function FirstFile(const Pattern:string):string;
var Search:TSearchRec;
begin Result:='';if FindFirst(Pattern,faAnyFile,Search)=0 then try Result:=ExtractFilePath(Pattern)+Search.Name;finally SysUtils.FindClose(Search);end;end;
procedure TWriter.Execute;
var K:Integer;Settings:TJsonSettings;
begin
  try Settings:=TJsonSettings.Create('threaded');
    try for K:=1 to 12 do begin Settings.WriteInteger('group','thread'+IntToStr(Index),K);Settings.UpdateFile;end;
    finally Settings.Free;end;
  except on E:Exception do Error:=E.Message;end;
end;
procedure Worker(Index:Integer);
var K:Integer;Settings:TJsonSettings;
begin
  Settings:=TJsonSettings.Create('processes');try for K:=1 to 12 do begin Settings.WriteInteger('group','process'+IntToStr(Index),K);Settings.UpdateFile;end;finally Settings.Free;end;
end;
procedure StartChild(const Exe,Arguments:string;out Info:TProcessInformation);
var Startup:TStartupInfoW;Cmd,App:UnicodeString;
begin
  FillChar(Startup,SizeOf(Startup),0);Startup.cb:=SizeOf(Startup);Startup.dwFlags:=STARTF_USESHOWWINDOW;Startup.wShowWindow:=SW_HIDE;
  FillChar(Info,SizeOf(Info),0);App:=W(Exe);Cmd:=W('"'+Exe+'" '+Arguments);
  if not CreateProcessW(PWideChar(App),PWideChar(Cmd),nil,nil,False,CREATE_NO_WINDOW,nil,nil,Startup,Info)then RaiseLastOSError;
end;
procedure FinishChild(var Info:TProcessInformation);
var Code,Wait:DWORD;
begin
  try Wait:=WaitForSingleObject(Info.hProcess,30000);Check(Wait=WAIT_OBJECT_0,'configuration child exits normally');
    if not GetExitCodeProcess(Info.hProcess,Code)then RaiseLastOSError;Check(Code=0,'configuration child reports success');
  finally CloseHandle(Info.hThread);CloseHandle(Info.hProcess);FillChar(Info,SizeOf(Info),0);end;
end;

begin
  if ParamStr(1)='--ansi-path'then begin
    DefaultSystemCodePage:=936;SetMultiByteConversionCodePage(936);SetMultiByteRTLFileSystemCodePage(936);
    O:=TJSONObject.Create;try O.Add('ok',True);SaveConfigValue('ansiPath',O);finally O.Free;end;Halt(0);
  end;
  InitUTF8;
  if ParamStr(1)='--worker'then begin Worker(StrToInt(ParamStr(2)));Halt(0);end;
  if ParamStr(1)='--portable'then begin
    if not PortableConfigMode then Halt(2);S:=TJsonSettings.Create('tools');
    try S.WriteString('Screenshot','Directory','screenshots\中文');S.UpdateFile;finally S.Free;end;Halt(0);
  end;
  OriginalEnv:=SysUtils.GetEnvironmentVariable('LOCALAPPDATA');Base:=ExpandFileName('lib\tests\configstore-'+IntToStr(GetCurrentProcessId)+'-中文 🙂');Checks:=0;
  try
    try
      Profile('new');Check(not PortableConfigMode,'normal test executable uses per-user configuration');
      S:=TJsonSettings.Create('app');try Check(S.ReadInteger('Schedule','StartMinute',540)=540,'missing values use typed defaults');finally S.Free;end;
      D:=LoadConfigValue('absent');Check(D=nil,'missing generic section is nil');Check(not FileExists(Path),'pure new-profile reads create no file');
      O:=TJSONObject.Create;try O.Add('empty','');O.Add('leading','001');O.Add('emoji','中文🙂');O.Add('escaped','line1'+#10+'"\line2');SaveConfigValue('future',O);
        O.Strings['emoji']:='mutated caller';finally O.Free;end;
      O:=LoadConfigObject('future');try Check((O.Strings['emoji']='中文🙂')and(O.Strings['leading']='001')and(O.Strings['empty']=''),'save clones caller data and preserves Unicode/empty/leading zeros');O.Strings['emoji']:='mutated read';finally O.Free;end;
      O:=LoadConfigObject('future');try Check(O.Strings['emoji']='中文🙂','load returns an independent clone');Check(O.Strings['escaped']='line1'+#10+'"\line2','JSON escaping round-trips exactly');finally O.Free;end;
      O:=RawRoot;try Check(O.Get('schemaVersion',0)=1,'new root declares schema version 1');finally O.Free;end;
      Check(FileExists(Path+'.bak'),'first committed configuration has a valid recovery copy');
      S:=TJsonSettings.Create('app');T:=TJsonSettings.Create('app');
      try S.WriteString('Labels','Code','001');S.WriteString('Labels','Empty','');S.WriteInt64('Income','Cents',1234567890123);S.WriteBool('Display','Visible',True);S.UpdateFile;
        T.WriteInteger('Schedule','StartMinute',570);T.UpdateFile;
      finally S.Free;T.Free;end;
      S:=TJsonSettings.Create('app');try Check((S.ReadString('labels','code','x')='001')and(S.ReadString('Labels','Empty','fallback')=''),'text fields preserve empty and leading zeros');
        Check((S.ReadInt64('income','cents',0)=1234567890123)and S.ReadBool('DISPLAY','visible',False)and(S.ReadInteger('schedule','startminute',0)=570),'typed values and INI case-insensitive lookup work');
      finally S.Free;end;
      O:=LoadConfigObject('future');try Check(O.Get('emoji','')='中文🙂','dirty-field saves preserve unrelated root partitions');finally O.Free;end;

      Profile('legacy');ForceDirectories(Folder);
      LegacyINI:='[sChEdUlE]'+LineEnding+'StartMinute=570'+LineEnding+'[Labels]'+LineEnding+'End='+LineEnding+'Code=001'+LineEnding+'[FutureGroup]'+LineEnding+'Unicode=保留🙂'+LineEnding;
      WriteFileText(Folder+'\settings.ini',LegacyINI);WriteFileText(Folder+'\tools.ini','[Screenshot]'+LineEnding+'Hotkey=Ctrl+Alt+A'+LineEnding+'Directory=..\截图 空间'+LineEnding+'SaveHistory=0'+LineEnding);
      WriteFileText(Folder+'\widgets.json','{"instances":[{"id":"one","x":-1920,"name":"圆盘🙂"}],"unknown":42}');
      WriteFileText(Folder+'\cursor.json','{"selected":0,"hotx0":17,"hoty0":23,"enabled":false}');
      WriteFileText(Folder+'\share.json','{"root":"..\\共享目录","upload":true,"port":18765}');
      WriteFileText(Folder+'\recording-frame.json','{"width":801,"height":601}');
      WriteFileText(Folder+'\media-library.json','[{"path":"..\\录屏\\一.mp4","durationMS":9123,"width":1280,"height":720}]');
      WriteFileText(Folder+'\backup-only.json.bak','{"restored":true}');
      WriteFileText(Folder+'\damaged.json','{broken');WriteFileText(Folder+'\damaged.json.bak','{"fromBackup":91}');
      S:=TJsonSettings.Create('app');try Check((S.ReadInteger('SCHEDULE','startminute',0)=570)and(S.ReadString('labels','end','fallback')='')and(S.ReadString('Labels','Code','')='001'),'legacy INI imports typed lookup without coercing original strings');
        S.WriteInteger('Schedule','StartMinute',600);S.UpdateFile;
      finally S.Free;end;
      S:=TJsonSettings.Create('app');try Check(S.ReadString('FutureGroup','Unicode','')='保留🙂','typed write preserves migrated unknown INI groups');finally S.Free;end;
      S:=TJsonSettings.Create('tools');try Check((S.ReadString('Screenshot','Hotkey','')='Ctrl+Alt+A')and(S.ReadString('Screenshot','Directory','')='..\截图 空间')and not S.ReadBool('Screenshot','SaveHistory',True),'legacy hotkeys, relative paths and bool strings remain intact');finally S.Free;end;
      O:=LoadConfigObject('widgets');try Check((O.Arrays['instances'].Objects[0].Get('x',0)=-1920)and(O.Get('unknown',0)=42),'widget instances and unknown legacy fields migrate');finally O.Free;end;
      O:=LoadConfigObject('cursor');try Check((O.Get('hotx0',0)=17)and(O.Get('hoty0',0)=23),'all cursor values migrate without reinitialization');finally O.Free;end;
      O:=LoadConfigObject('share');try Check(O.Get('upload',False)and(O.Get('root','')='..\共享目录'),'share configuration migrates without path expansion');finally O.Free;end;
      O:=LoadConfigObject('recording-frame');try Check(O.Get('width',0)=801,'hyphenated root partitions keep their names');finally O.Free;end;
      D:=LoadConfigValue('mediaLibrary');try Check((D is TJSONArray)and(TJSONArray(D).Objects[0].Get('durationMS',0)=9123)and(TJSONArray(D).Objects[0].Get('path','')='..\录屏\一.mp4'),'media library remains a raw array with exact relative paths');finally D.Free;end;
      O:=LoadConfigObject('backup-only');try Check(O.Get('restored',False),'legacy missing primary recovers from its only JSON backup');finally O.Free;end;
      O:=LoadConfigObject('damaged');try Check(O.Get('fromBackup',0)=91,'legacy corrupt primary recovers from a valid backup');finally O.Free;end;
      Archive:=FirstFolder(Folder+'\legacy-config-*');Check((Archive<>'')and not FileExists(Folder+'\settings.ini')and not FileExists(Folder+'\media-library.json'),'successful migration archives inactive originals');
      Check((ReadFileText(Archive+'\settings.ini')=LegacyINI)and(ReadFileText(Archive+'\damaged.json')='{broken'),'archived valid and corrupt originals remain byte-for-byte recoverable');
      WriteFileText(Folder+'\settings.ini','[Schedule]'+LineEnding+'StartMinute=999');S:=TJsonSettings.Create('app');try Check(S.ReadInteger('Schedule','StartMinute',0)=600,'migration runs once and never reimports a stale legacy file');finally S.Free;end;
      O:=LoadConfigObject('futureAdded');try O.Add('kept',True);SaveConfigValue('futureAdded',O);finally O.Free;end;
      D:=LoadConfigValue('mediaLibrary');try Check((D is TJSONArray)and(TJSONArray(D).Count=1),'new generic partition writes retain the media array');finally D.Free;end;

      Profile('failure');O:=TJSONObject.Create;try O.Add('generation',1);SaveConfigValue('recovery',O);O.Integers['generation']:=2;SaveConfigValue('recovery',O);finally O.Free;end;
      WriteFileText(Path,'{"broken');O:=LoadConfigObject('recovery');try Check(O.Get('generation',0)=1,'invalid unified primary loads last valid backup');finally O.Free;end;
      Check(FirstFile(Path+'.corrupt-*')<>'','corrupt unified bytes are preserved as evidence');
      O:=TJSONObject.Create;try O.Add('repaired',True);SaveConfigValue('afterRecovery',O);finally O.Free;end;
      A:=RawRoot;B:=TJSONObject(GetJSON(ReadFileText(Path+'.bak'),True));try Check(A.Objects['recovery'].Get('generation',0)=1,'save repairs a corrupt primary using recovered fields');Check(B.Objects['recovery'].Get('generation',0)=1,'recovery never overwrites a valid backup with invalid primary');finally A.Free;B.Free;end;
      DeleteFileW(PWideChar(W(Path)));O:=LoadConfigObject('recovery');try Check(O.Get('generation',0)=1,'missing unified primary recovers from backup');finally O.Free;end;
      O:=TJSONObject.Create;try O.Add('existing',True);SaveConfigValue('baseline',O);finally O.Free;end;
      LegacyINI:=ReadFileText(Path);H:=CreateFileW(PWideChar(W(Path)),GENERIC_READ,FILE_SHARE_READ,nil,OPEN_EXISTING,FILE_ATTRIBUTE_NORMAL,0);
      Check(H<>INVALID_HANDLE_VALUE,'failure fixture locks the active document against replacement');
      S:=TJsonSettings.Create('app');try S.WriteString('Labels','Retry','retained pending update');Failed:=False;
        try S.UpdateFile;except on Exception do Failed:=True;end;
        Check(Failed,'failed atomic rename reports an error');Check(ReadFileText(Path)=LegacyINI,'failed save leaves the previous active document byte-for-byte intact');
        Check(not FileExists(Path+'.tmp'),'failed save cleans only its own temporary file');CloseHandle(H);H:=INVALID_HANDLE_VALUE;
        S.UpdateFile;
      finally if H<>INVALID_HANDLE_VALUE then CloseHandle(H);S.Free;end;
      S:=TJsonSettings.Create('app');try Check(S.ReadString('Labels','Retry','')='retained pending update','a failed settings update can retry without losing pending changes');finally S.Free;end;
      WriteFileText(Path,'bad primary');WriteFileText(Path+'.bak','bad backup');WriteFileText(Folder+'\settings.ini','[Schedule]'+LineEnding+'StartMinute=888');
      S:=TJsonSettings.Create('app');try Check(S.ReadInteger('Schedule','StartMinute',540)=540,'damaged unified files never resurrect stale pre-migration configuration');finally S.Free;end;
      Check((FirstFile(Path+'.corrupt-*')<>'')and(FirstFile(Path+'.bak.corrupt-*')<>''),'both damaged unified generations preserve their evidence');

      Profile('concurrent');O:=TJSONObject.Create;try O.Add('unknown','preserve across contention');SaveConfigValue('future',O);finally O.Free;end;
      for I:=0 to High(Threads)do begin Threads[I]:=TWriter.Create(True);Threads[I].Index:=I;Threads[I].Start;end;
      for I:=0 to High(Processes)do StartChild(ExpandFileName(ParamStr(0)),'--worker '+IntToStr(I),Processes[I]);
      for I:=0 to High(Threads)do try Threads[I].WaitFor;Check(Threads[I].Error='','writer thread completes without lost-write errors');finally Threads[I].Free;end;
      for I:=0 to High(Processes)do FinishChild(Processes[I]);
      S:=TJsonSettings.Create('threaded');try for I:=0 to 3 do Check(S.ReadInteger('group','thread'+IntToStr(I),0)=12,'parallel settings preserve thread key '+IntToStr(I));finally S.Free;end;
      S:=TJsonSettings.Create('processes');try for I:=0 to 2 do Check(S.ReadInteger('group','process'+IntToStr(I),0)=12,'parallel settings preserve process key '+IntToStr(I));finally S.Free;end;
      O:=LoadConfigObject('future');try Check(O.Get('unknown','')='preserve across contention','concurrent updates preserve unknown partitions');finally O.Free;end;
      Check(not FileExists(Path+'.tmp'),'cross-process completion leaves no active temporary document');

      Profile('ANSI路径');StartChild(ExpandFileName(ParamStr(0)),'--ansi-path',Processes[0]);FinishChild(Processes[0]);O:=LoadConfigObject('ansiPath');try Check(O.Get('ok',False),'core wide paths work in an ACP936 child process without global UTF8 initialization');finally O.Free;end;
      SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(W('lib\tests\configstore-relative-'+IntToStr(GetCurrentProcessId))));Check(UnifiedConfigFileName=ExpandFileName('lib\tests\configstore-relative-'+IntToStr(GetCurrentProcessId)+'\OffWorkCountdown\config.json'),'relative environment roots are normalized to an absolute path');
      Archive:=Base+'\便携 测试';ForceDirectories(Archive);Check(CopyFileW(PWideChar(W(ExpandFileName(ParamStr(0)))),PWideChar(W(Archive+'\configstore-test.exe')),False),'portable worker copies without changing the common executable');WriteFileText(Archive+'\portable.ini','');StartChild(Archive+'\configstore-test.exe','--portable',Processes[0]);FinishChild(Processes[0]);
      O:=TJSONObject(GetJSON(ReadFileText(Archive+'\data\config.json'),True));try Check(O.Objects['tools'].Objects['Screenshot'].Get('Directory','')='screenshots\中文','portable mode stores configuration next to the executable and keeps relative paths');finally O.Free;end;
      WriteLn('PASS ',Checks,' unified configuration core checks');
    except on E:Exception do begin WriteLn('FAIL ',E.ClassName,': ',E.Message);DumpExceptionBackTrace(Output);ExitCode:=1;end;end;
  finally SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(W(OriginalEnv)));end;
end.
