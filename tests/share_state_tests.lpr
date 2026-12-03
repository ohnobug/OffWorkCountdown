program ShareStateTests;
{$mode objfpc}{$H+}{$codepage utf8}
uses Classes,SysUtils,Windows,WinSock,fpjson,NativeShare,V16Storage,AppConfig;
var Base,Folder,OtherFolder,OriginalURL,OriginalDisk:string;S:TNativeShare;C,Before:TShareConfig;
  W:TWSAData;Busy:TSocket;A:TSockAddrIn;N,Count:Integer;O:TJSONObject;Files:TSearchRec;
procedure Check(OK:Boolean;const Name:string);
begin Inc(Count);if not OK then raise Exception.Create('FAIL '+Name);WriteLn('PASS ',Name);end;
function Disk:string;
var L:TStringList;
begin L:=TStringList.Create;try L.LoadFromFile(StatePath('share'));Result:=L.Text;finally L.Free;end;end;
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
procedure Serve;
var Line:string;
begin
  Folder:=ExpandFileName(ParamStr(2));ForceDirectories(Folder);Base:=Folder+'\state';ForceDirectories(Base);SetEnvironmentVariable('LOCALAPPDATA',PChar(Base));
  S:=TNativeShare.Create;
  try
    C.Root:=Folder;C.Address:='127.0.0.1';C.Port:=FreePort;C.Upload:=True;C.Enabled:=True;S.Start(C);WriteLn(S.URL);Flush(Output);
    repeat ReadLn(Line);
      if Line='upload-off'then begin C.Upload:=False;S.Start(C);WriteLn(S.URL);Flush(Output);end
      else if Line='upload-on'then begin C.Upload:=True;S.Start(C);WriteLn(S.URL);Flush(Output);end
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
        C.Root:=Folder;C.Address:='127.0.0.1';C.Port:=FreePort;C.Upload:=True;C.Enabled:=True;S.Start(C);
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
        C.Address:='127.0.0.1';S.Start(C);Check(S.Running and(S.Config.Address='127.0.0.1'),'same-port switch back to selected interface succeeds');
        S.Stop;Check(not S.Running,'stop terminates listener');
        C.Port:=FreePort;S.Start(C);Check(S.Running,'restart creates a fresh listener');
      finally S.Free;end;
      O:=TJSONObject.Create(['version',1]);try SaveState('audit',O);O.Integers['version']:=2;SaveState('audit',O);finally O.Free;end;
      WriteText(StatePath('audit'),'{');O:=LoadState('audit');try Check(O.Get('version',0)=1,'corrupt JSON falls back to last valid backup');finally O.Free;end;
      Check(FindFirst(StatePath('audit')+'.corrupt-*',faAnyFile,Files)=0,'corrupt JSON evidence is preserved');SysUtils.FindClose(Files);
      WriteText(StatePath('new-bad'),'{');O:=LoadState('new-bad');try Check(O.Count=0,'corrupt JSON without backup returns safe defaults');finally O.Free;end;
      WriteLn('PASS ',Count,' share state checks');
    finally WSACleanup;end;
  except on E:Exception do begin WriteLn(E.Message);Halt(1);end;end;
end.
