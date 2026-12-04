program ShareStateTests;
{$mode objfpc}{$H+}{$codepage utf8}
uses Classes,SysUtils,Windows,WinSock,fpjson,NativeShare,V16Storage,AppConfig;
var Base,Folder,OtherFolder,OriginalURL,OriginalDisk,PrimaryPath,PrimaryDisk,ExpectedShare,BackupDisk:string;S:TNativeShare;C,Before:TShareConfig;
  W:TWSAData;Busy:TSocket;A:TSockAddrIn;N,Count:Integer;O:TJSONObject;Files:TSearchRec;Addresses:TStringList;
type TShareArgs=array[0..1023]of PWideChar;PShareArgs=^TShareArgs;
function NativeArgs(Command:PWideChar;out ArgCount:Integer):PShareArgs;stdcall;external 'shell32.dll' name 'CommandLineToArgvW';
function WideArg(Index:Integer):string;
var Args:PShareArgs;Total:Integer;
begin
  Result:='';Args:=NativeArgs(GetCommandLineW,Total);
  if Args=nil then Exit;
  try if(Index>=0)and(Index<Total)and(Index<=High(TShareArgs))then Result:=UTF8Encode(WideString(Args^[Index]));finally LocalFree(HLOCAL(Args));end;
end;
procedure Check(OK:Boolean;const Name:string);
begin Inc(Count);if not OK then raise Exception.Create('FAIL '+Name);WriteLn('PASS ',Name);end;
function ReadText(const Path:string):string;
var L:TStringList;
begin L:=TStringList.Create;try L.LoadFromFile(Path);Result:=L.Text;finally L.Free;end;end;
function Disk:string;
begin Result:=ReadText(StatePath('share'));end;
procedure WriteText(const P,Text:string);
var L:TStringList;
begin L:=TStringList.Create;try L.Text:=Text;L.SaveToFile(P);finally L.Free;end;end;
function FreePort:Integer;
var Sock:TSocket;Addr:TSockAddrIn;Len:Integer;
begin Sock:=socket(AF_INET,SOCK_STREAM,IPPROTO_TCP);try FillChar(Addr,SizeOf(Addr),0);Addr.sin_family:=AF_INET;Addr.sin_addr.S_addr:=htonl(INADDR_LOOPBACK);if bind(Sock,Addr,SizeOf(Addr))<>0 then raise Exception.Create('bind');Len:=SizeOf(Addr);getsockname(Sock,Addr,Len);Result:=ntohs(Addr.sin_port);finally closesocket(Sock);end;end;
procedure InvalidStart(const Candidate:TShareConfig;const Name:string);
var Failed:Boolean;
begin
  Failed:=False;try S.Start(Candidate);except on Exception do Failed:=True;end;
  Check(Failed and S.Running and(S.URL=OriginalURL)and(S.Config.Root=Before.Root)and(S.Config.Port=Before.Port)and(Disk=OriginalDisk),Name);
end;
procedure InvalidFixedPath(const Value:string);
var Failed:Boolean;OldURL,OldPath,OldPreview,OldDisk:string;WasRunning,WasUpload:Boolean;
begin
  OldURL:=S.URL;OldPath:=S.FixedPath;OldPreview:=S.FixedURL;OldDisk:=Disk;WasRunning:=S.Running;WasUpload:=S.UploadAllowed;
  Failed:=False;try S.SetFixedPath(Value);except on Exception do Failed:=True;end;
  Check(Failed and(S.URL=OldURL)and(S.FixedPath=OldPath)and(S.FixedURL=OldPreview)and(Disk=OldDisk)and(S.Running=WasRunning)and(S.UploadAllowed=WasUpload),'invalid fixed path preserves listener, preview, permission and JSON');
end;
procedure Serve;
var Line:string;State:TJSONObject;
begin
  Folder:=ExpandFileName(WideArg(2));ForceDirectories(Folder);Base:=Folder+'\state';ForceDirectories(Base);SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(Base)));
  S:=TNativeShare.Create;
  try
    C.Root:=Folder;C.Address:='127.0.0.1';C.Port:=FreePort;C.Upload:=True;C.Enabled:=True;S.Start(C);WriteLn(S.URL);Flush(Output);
    repeat ReadLn(Line);
      if Line='upload-off'then begin S.SetUploadAllowed(False);C:=S.Config;WriteLn(S.URL);Flush(Output);end
      else if Line='upload-on'then begin S.SetUploadAllowed(True);C:=S.Config;WriteLn(S.URL);Flush(Output);end
      else if Line='configure-upload-off'then begin C:=S.Config;C.Upload:=False;S.Configure(C);WriteLn(S.URL);Flush(Output);end
      else if Line='fixed-on'then begin S.SetFixedAddress(True);C:=S.Config;WriteLn(S.URL);Flush(Output);end
      else if Line='fixed-off'then begin S.SetFixedAddress(False);C:=S.Config;WriteLn(S.URL);Flush(Output);end
      else if Line='chat-off'then begin S.SetChatEnabled(False);C:=S.Config;WriteLn(S.URL);Flush(Output);end
      else if Line='chat-on'then begin S.SetChatEnabled(True);C:=S.Config;WriteLn(S.URL);Flush(Output);end
      else if Copy(Line,1,11)='fixed-path='then begin
        try S.SetFixedPath(Copy(Line,12,MaxInt));C:=S.Config;WriteLn(S.URL);
        except on E:Exception do WriteLn('REJECTED ',StringReplace(StringReplace(E.Message,#13,' ',[rfReplaceAll]),#10,' ',[rfReplaceAll]));end;Flush(Output);
      end
      else if Line='state'then begin
        State:=TJSONObject.Create(['url',S.URL,'fixedURL',S.FixedURL,'fixedPath',S.FixedPath,'fixedAddress',S.FixedAddress,
          'running',S.Running,'upload',S.UploadAllowed,'chatEnabled',S.ChatEnabled,'address',S.Config.Address,'port',S.Config.Port]);
        try WriteLn(State.AsJSON);Flush(Output);finally State.Free;end;
      end
      else if Line='recreate'then begin FreeAndNil(S);S:=TNativeShare.Create;C:=S.Config;WriteLn(S.URL);Flush(Output);end
      else if Line='restart'then begin S.Stop;S.Start(C);WriteLn(S.URL);Flush(Output);end;
      if Line='root-link'then begin
        C:=S.Config;C.Root:=Folder+'\junction';
        try S.Start(C);WriteLn('UNEXPECTED root-link accepted');except on E:Exception do WriteLn('REJECTED ',E.Message);end;
        C:=S.Config;Flush(Output);
      end;
    until(Line='quit')or EOF(Input);
  finally S.Free;end;
end;
begin
  try
    SetMultiByteConversionCodePage(CP_UTF8);SetMultiByteRTLFileSystemCodePage(CP_UTF8);
    WSAStartup($202,W);
    try
      if ParamStr(1)='serve'then begin Serve;Halt(0);end;
      Base:=ExpandFileName('lib\tests\share-state-'+IntToStr(GetCurrentProcessId));ForceDirectories(Base);SetEnvironmentVariable('LOCALAPPDATA',PChar(Base));
      Folder:=Base+'\files';OtherFolder:=Base+'\other';ForceDirectories(Folder);ForceDirectories(OtherFolder);
      S:=TNativeShare.Create;
      try
        Check(S.Config.Address='0.0.0.0','fresh sharing configuration listens on all interfaces');
        Check(not S.FixedAddress,'a fresh service defaults to rotating addresses');
        Check(S.ChatEnabled,'legacy or fresh configurations default to enabled chat');
        Addresses:=TStringList.Create;
        try ShareAddresses(Addresses);Check((Addresses.Count>0)and(Addresses[0]='0.0.0.0'),'all interfaces is the first listening-address choice');finally Addresses.Free;end;
        S.SetFixedAddress(True);OriginalURL:=S.URL;
        O:=LoadState('share');try ExpectedShare:=O.Get('fixedToken','');Check(S.FixedAddress and not S.Running and(Length(ExpectedShare)=32),'fixed mode can be configured before listening');finally O.Free;end;
        C.Root:=Folder;C.Address:='127.0.0.1';C.Port:=FreePort;C.Upload:=True;C.Enabled:=True;S.Start(C);
        Check(Pos('/'+ExpectedShare+'/',S.URL)>0,'the first fixed-mode start uses its persisted access path');
        Check((S.FixedPath=ExpectedShare)and(S.FixedURL=S.URL),'legacy 32-hex paths remain valid fixed paths');
        OriginalURL:=S.URL;S.SetChatEnabled(False);OriginalDisk:=Disk;
        Check(not S.ChatEnabled and S.Running and S.UploadAllowed and(S.URL=OriginalURL),'disabling chat preserves the listener, URL and ordinary upload permission');
        S.SetChatEnabled(False);Check(Disk=OriginalDisk,'unchanged chat permission is an idempotent no-op');
        ForceDirectories(StatePath('share')+'.tmp');
        try
          N:=0;try S.SetChatEnabled(True);except on Exception do N:=1;end;
          Check((N=1)and not S.ChatEnabled and(S.URL=OriginalURL)and(Disk=OriginalDisk),'failed chat persistence leaves the active flag and exact JSON unchanged');
        finally RemoveDir(StatePath('share')+'.tmp');end;
        S.Save;S.SetUploadAllowed(False);S.SetUploadAllowed(True);
        O:=LoadState('share');try Check(not O.Get('chatEnabled',True),'ordinary save and upload toggles retain the independent disabled chat flag');finally O.Free;end;
        S.Free;S:=nil;S:=TNativeShare.Create;C:=S.Config;
        Check(S.Running and not S.ChatEnabled and(S.URL=OriginalURL),'chat permission restores from JSON without changing the fixed address');
        S.SetChatEnabled(True);Check(S.ChatEnabled and S.UploadAllowed and(S.URL=OriginalURL),'reenabling chat does not change ordinary file policy or access URL');
        S.Stop;S.SetFixedPath('/Team-Share_1/');
        Check(not S.Running and(S.FixedPath='Team-Share_1')and(Pos('/Team-Share_1/',S.FixedURL)>0),'a stopped service can preview its normalized editable fixed URL');
        S.Start(C);Check(S.URL=S.FixedURL,'the next start activates the preconfigured fixed path');
        S.SetFixedPath('A');Check(S.FixedPath='A','one-character fixed paths are accepted');
        S.SetFixedPath('/'+StringOfChar('Z',64)+'/');Check(Length(S.FixedPath)=64,'the 64-character fixed path boundary is accepted');
        S.SetFixedPath('/Team-Share_1/');OriginalURL:=S.URL;OriginalDisk:=Disk;
        S.SetFixedPath('Team-Share_1');Check((S.URL=OriginalURL)and(Disk=OriginalDisk),'applying an identical normalized fixed path performs no persistence');
        InvalidFixedPath('');InvalidFixedPath('/');InvalidFixedPath('//share');InvalidFixedPath('share//');InvalidFixedPath('..');InvalidFixedPath('../share');
        InvalidFixedPath('a/b');InvalidFixedPath('a\b');InvalidFixedPath('a?b');InvalidFixedPath('a#b');InvalidFixedPath('a%b');InvalidFixedPath('a.b');
        InvalidFixedPath('含中文');InvalidFixedPath(' leading');InvalidFixedPath('trailing ');InvalidFixedPath('x'+#0+'y');InvalidFixedPath(StringOfChar('a',65));
        ForceDirectories(StatePath('share')+'.tmp');
        try
          N:=0;try S.SetFixedPath('CannotCommit');except on Exception do N:=1;end;
          Check((N=1)and(S.URL=OriginalURL)and(S.FixedPath='Team-Share_1')and(Disk=OriginalDisk),'failed editable-path persistence leaves the active address and JSON intact');
        finally RemoveDir(StatePath('share')+'.tmp');end;
        S.SetFixedAddress(False);InvalidFixedPath('not-allowed-in-random-mode');S.Stop;S.Start(C);
        Check(S.URL<>OriginalURL,'random mode can use a new active path while retaining a configured fixed path');
        S.SetFixedAddress(True);Check((S.URL=OriginalURL)and(S.FixedPath='Team-Share_1'),'reenabling fixed mode restores the saved custom path instead of replacing it with a random one');
        S.Free;S:=nil;S:=TNativeShare.Create;C:=S.Config;
        Check(S.Running and(S.URL=OriginalURL)and(S.FixedPath='Team-Share_1'),'custom fixed paths survive service reconstruction and restart');
        OriginalURL:=S.URL;S.SetFixedAddress(False);Check(not S.FixedAddress and(S.URL=OriginalURL),'disabling fixed mode does not interrupt the current listener');
        S.Stop;S.Start(C);Check(S.URL<>OriginalURL,'a later random-mode start rotates the previously fixed access path');
        OriginalURL:=S.URL;OriginalDisk:=Disk;ForceDirectories(StatePath('share')+'.tmp');
        try
          N:=0;try S.SetFixedAddress(True);except on Exception do N:=1;end;
          Check((N=1)and not S.FixedAddress and S.Running and(S.URL=OriginalURL)and(Disk=OriginalDisk),'failed fixed-mode persistence preserves mode, running address and disk');
        finally RemoveDir(StatePath('share')+'.tmp');end;
        OriginalURL:=S.URL;S.SetUploadAllowed(False);
        Check(S.Running and not S.UploadAllowed and not S.Config.Upload and(S.URL=OriginalURL),'live permission revocation preserves listener and exact URL');
        O:=LoadState('share');try Check(not O.Get('upload',True)and O.Get('enabled',False),'live permission change persists without disabling the service');finally O.Free;end;
        S.SetUploadAllowed(True);Check(S.Running and S.UploadAllowed and(S.URL=OriginalURL),'live re-enable preserves the same viewing address');
        OriginalDisk:=Disk;S.SetUploadAllowed(True);Check(Disk=OriginalDisk,'unchanged live permission is an idempotent no-op');
        ForceDirectories(StatePath('share')+'.tmp');
        try
          N:=0;try S.SetUploadAllowed(False);except on Exception do N:=1;end;
          Check((N=1)and S.UploadAllowed and(S.URL=OriginalURL)and(Disk=OriginalDisk),'failed permission persistence leaves active policy and URL intact');
        finally RemoveDir(StatePath('share')+'.tmp');end;
        C:=S.Config;C.Upload:=False;S.Configure(C);Check(S.Running and not S.UploadAllowed and(S.URL=OriginalURL),'settings Configure changes only live permission at the same endpoint');
        C.Upload:=True;S.Configure(C);Check(S.UploadAllowed and(S.URL=OriginalURL),'saving unchanged endpoint never rotates its token');
        Before:=S.Config;OriginalURL:=S.URL;OriginalDisk:=Disk;
        Check(S.Running and S.Config.Enabled,'start commits running configuration');
        C:=Before;C.Port:=80;InvalidStart(C,'invalid port preserves active URL and disk');
        C:=Before;C.Root:='';InvalidStart(C,'empty folder never shares current directory');
        C:=Before;C.Root:=Base+'\missing';InvalidStart(C,'missing folder preserves active listener');
        C:=Before;C.Address:='not-an-ip';InvalidStart(C,'invalid IPv4 preserves active listener');
        Busy:=socket(AF_INET,SOCK_STREAM,IPPROTO_TCP);
        try
          FillChar(A,SizeOf(A),0);A.sin_family:=AF_INET;A.sin_addr.S_addr:=htonl(INADDR_LOOPBACK);Check(bind(Busy,A,SizeOf(A))=0,'prepare occupied port');listen(Busy,1);N:=SizeOf(A);getsockname(Busy,A,N);
          C:=Before;C.Port:=ntohs(A.sin_port);InvalidStart(C,'bind failure preserves old listener and disk');
        finally closesocket(Busy);end;
        ForceDirectories(StatePath('share')+'.tmp');
        try
          C:=Before;C.Root:=OtherFolder;InvalidStart(C,'save failure preserves same-endpoint listener');
          C.Port:=FreePort;InvalidStart(C,'save failure releases candidate port and preserves old listener');
          Busy:=socket(AF_INET,SOCK_STREAM,IPPROTO_TCP);
          try FillChar(A,SizeOf(A),0);A.sin_family:=AF_INET;A.sin_addr.S_addr:=htonl(INADDR_LOOPBACK);A.sin_port:=htons(C.Port);Check(bind(Busy,A,SizeOf(A))=0,'failed save leaves no candidate listener');finally closesocket(Busy);end;
        finally RemoveDir(StatePath('share')+'.tmp');end;
        C:=Before;C.Root:=OtherFolder;C.Upload:=False;S.Start(C);
        Check(S.Running and(S.Config.Root=OtherFolder)and not S.Config.Upload and(S.URL<>OriginalURL),'same-endpoint commit reuses socket and rotates token');
        O:=LoadState('share');try Check((ReadPortablePath(O.Get('root',''))=OtherFolder)and not O.Get('upload',True)and O.Get('enabled',False),'same-endpoint commit persists exact state');finally O.Free;end;
        Before:=S.Config;OriginalURL:=S.URL;OriginalDisk:=Disk;
        ForceDirectories(StatePath('share')+'.tmp');
        try C:=Before;C.Address:='0.0.0.0';InvalidStart(C,'overlapping interface save failure restores original listener and token');finally RemoveDir(StatePath('share')+'.tmp');end;
        C:=Before;C.Address:='0.0.0.0';S.Start(C);Check(S.Running and(S.Config.Address='0.0.0.0'),'same-port switch to wildcard succeeds');
        Check((Pos('http://0.0.0.0:',S.URL)=0)and(Pos('http://',S.URL)=1),'wildcard listener advertises a usable host address');
        C.Address:='127.0.0.1';S.Start(C);Check(S.Running and(S.Config.Address='127.0.0.1'),'same-port switch back to selected interface succeeds');
        S.Stop;Check(not S.Running,'stop terminates listener');
        C.Port:=FreePort;S.Start(C);Check(S.Running,'restart creates a fresh listener');
      finally S.Free;end;
      PrimaryPath:=StatePath('share');
      Check((StatePath('audit')=PrimaryPath)and(ExtractFileName(PrimaryPath)='config.json'),'all state sections use the single config.json file');
      O:=LoadState('share');try ExpectedShare:=O.AsJSON;finally O.Free;end;
      O:=TJSONObject.Create(['value',42]);try SaveState('guard',O);finally O.Free;end;
      O:=TJSONObject.Create(['version',1]);try SaveState('audit',O);O.Integers['version']:=2;SaveState('audit',O);finally O.Free;end;
      BackupDisk:=ReadText(PrimaryPath+'.bak');
      WriteText(PrimaryPath,'{');O:=LoadState('audit');try Check(O.Get('version',0)=1,'corrupt unified JSON recovers the audit section from its last valid backup');finally O.Free;end;
      O:=LoadState('share');try Check(O.AsJSON=ExpectedShare,'corrupt root recovery preserves the independent shared-folder configuration');finally O.Free;end;
      O:=LoadState('guard');try Check(O.Get('value',0)=42,'corrupt root recovery preserves unrelated configuration sections');finally O.Free;end;
      N:=FindFirst(PrimaryPath+'.corrupt-*',faAnyFile,Files);Check(N=0,'corrupt unified JSON evidence is preserved');if N=0 then SysUtils.FindClose(Files);
      O:=TJSONObject.Create(['version',3]);try SaveState('audit',O);finally O.Free;end;
      Check(ReadText(PrimaryPath+'.bak')=BackupDisk,'repair never replaces the last valid backup with the corrupt root');
      O:=LoadState('audit');try Check(O.Get('version',0)=3,'a repaired root accepts the updated audit section');finally O.Free;end;
      O:=LoadState('share');try Check(O.AsJSON=ExpectedShare,'repair updates one section without discarding the share configuration');finally O.Free;end;
      Check(not FileExists(ExtractFilePath(PrimaryPath)+'audit.json')and not FileExists(ExtractFilePath(PrimaryPath)+'guard.json'),'section saves do not create additional JSON configuration files');
      PrimaryDisk:=ReadText(PrimaryPath);
      SetEnvironmentVariable('LOCALAPPDATA',PChar(Base+'\no-backup'));
      Check(StatePath('new-bad')<>PrimaryPath,'missing-backup case uses an independent configuration root');
      ForceDirectories(ExtractFileDir(StatePath('new-bad')));WriteText(StatePath('new-bad'),'{');
      O:=LoadState('new-bad');try Check(O.Count=0,'corrupt JSON without backup returns safe defaults');finally O.Free;end;
      Check(ReadText(PrimaryPath)=PrimaryDisk,'missing-backup recovery does not overwrite another profile');
      WriteLn('PASS ',Count,' share state checks');
    finally WSACleanup;end;
  except on E:Exception do begin WriteLn(E.Message);Halt(1);end;end;
end.
