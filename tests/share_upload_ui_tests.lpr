program ShareUploadUITests;
{$mode objfpc}{$H+}{$codepage utf8}
{$R ../app.res}
uses Interfaces,Forms,Classes,SysUtils,Windows,WinSock,Controls,StdCtrls,
 NativeShare,V16Pages,DesktopServices,V16Storage,fpjson,TestWindowIsolation;
var Base,Folder,OldProfile,OriginalURL:string;Owner:TForm;Page:TSharePage;
 Upload,FixedMode:TCheckBox;UploadLabel:TLabel;URL:TEdit;StopButton:TButton;
 C:TShareConfig;W:TWSAData;K,Count:Integer;O:TJSONObject;Reloaded:TNativeShare;
procedure Check(OK:Boolean;const Text:string);
begin Inc(Count);if not OK then raise Exception.Create('FAIL '+Text);WriteLn('PASS ',Text);end;
function FreePort:Integer;
var S:TSocket;A:TSockAddrIn;N:Integer;
begin
 S:=socket(AF_INET,SOCK_STREAM,IPPROTO_TCP);
 try FillChar(A,SizeOf(A),0);A.sin_family:=AF_INET;A.sin_addr.S_addr:=htonl(INADDR_LOOPBACK);
  if bind(S,A,SizeOf(A))<>0 then raise Exception.Create('bind');N:=SizeOf(A);getsockname(S,A,N);Result:=ntohs(A.sin_port);
 finally closesocket(S);end;
end;
begin
 try
  Application.Initialize;OldProfile:=SysUtils.GetEnvironmentVariable('LOCALAPPDATA');
  Base:=ExpandFileName('lib\share-live-permission\ui-'+IntToStr(GetCurrentProcessId)+'-'+IntToStr(GetTickCount64));
  Folder:=Base+'\synthetic-files';ForceDirectories(Folder);SetEnvironmentVariable('LOCALAPPDATA',PChar(Base));
  InitializeTestDesktopServices;HideTestApplicationWindow;
  WSAStartup($202,W);Owner:=nil;Page:=nil;Reloaded:=nil;
  try
   C.Root:=Folder;C.Address:='127.0.0.1';C.Port:=FreePort;C.Upload:=True;C.Enabled:=True;
   Services.Share.Start(C);OriginalURL:=Services.Share.URL;
   Owner:=TForm.CreateNew(nil);Owner.ShowInTaskbar:=stNever;
   Page:=TSharePage.Create(Owner);Page.Parent:=Owner;
   HideTestApplicationWindow;
   Upload:=TCheckBox(Page.FindComponent('ShareUploadAllowed'));FixedMode:=TCheckBox(Page.FindComponent('ShareFixedAddress'));UploadLabel:=TLabel(Page.FindComponent('ShareUploadLabel'));URL:=nil;StopButton:=nil;
   for K:=0 to Page.ComponentCount-1 do begin
    if Page.Components[K]is TLabel then Check(TLabel(Page.Components[K]).Caption<>'访问权限','redundant permission row is absent');
    if(Page.Components[K]is TEdit)and TEdit(Page.Components[K]).ReadOnly then URL:=TEdit(Page.Components[K]);
    if(Page.Components[K]is TButton)and(TButton(Page.Components[K]).Caption='停止服务')then StopButton:=TButton(Page.Components[K]);
   end;
   Check((Upload<>nil)and(FixedMode<>nil)and(UploadLabel<>nil)and(URL<>nil)and(StopButton<>nil),'shared permission UI has real native controls');
   Check(Services.Share.Running and Upload.Enabled and Upload.Checked,'running service keeps receive-files checkbox enabled');
   Check(URL.Text=OriginalURL,'running UI exposes the current service URL');
   Upload.Checked:=False;
   Check(Services.Share.Running and not Services.Share.UploadAllowed and not Services.Share.Config.Upload,'native checkbox immediately revokes running upload permission');
   Check(URL.Text=OriginalURL,'permission changes do not replace the URL');
   O:=LoadState('share');try Check(not O.Get('upload',True)and O.Get('enabled',False),'checkbox persists the disabled permission while sharing stays enabled');finally O.Free;end;
   Page.Save;Check(Services.Share.Running and(Services.Share.URL=OriginalURL),'subsequent Save does not restart service or rotate its token');
   Upload.Checked:=True;
   Check(Services.Share.UploadAllowed and Upload.Enabled,'checkbox immediately restores upload permission');
   O:=LoadState('share');try Check(O.Get('upload',False)and O.Get('enabled',False),'re-enabled permission persists without changing service intent');finally O.Free;end;
   Check((Services.Share.URL=OriginalURL)and(URL.Text=OriginalURL),'both directions preserve the original shared address');
   UploadLabel.OnClick(UploadLabel);Check(not Upload.Checked and not Services.Share.UploadAllowed,'upload label toggles the real permission');
   FixedMode.Checked:=True;
   Check(Services.Share.FixedAddress and(URL.Text=OriginalURL),'fixed address switch keeps the running URL and chat session');
   O:=LoadState('share');try Check(O.Get('fixedAddress',False),'fixed address mode persists immediately');finally O.Free;end;
   StopButton.Click;StopButton.Click;
   Check(Services.Share.Running and(Services.Share.URL=OriginalURL),'fixed mode reuses its exact access path on restart');
   FixedMode.Checked:=False;Check(not Services.Share.FixedAddress and(URL.Text=OriginalURL),'random mode switch retains active sessions');
   StopButton.Click;StopButton.Click;
   Check(Services.Share.Running and(Services.Share.URL<>OriginalURL),'next random start receives a new access path');
   StopButton.Click;
   Check(not Services.Share.Running and Upload.Enabled and(URL.Text=''),'stopping clears URL while permission control remains available');
   O:=LoadState('share');try Check(not O.Get('upload',True)and not O.Get('enabled',True),'explicit stop preserves the chosen upload permission');finally O.Free;end;
   Page.Free;Page:=nil;StopServices;
   Reloaded:=TNativeShare.Create;
   Check(not Reloaded.Running and not Reloaded.UploadAllowed,'recreated service restores disabled permission without an unintended listener');
   Reloaded.SetUploadAllowed(True);Reloaded.Free;Reloaded:=TNativeShare.Create;
   Check(Reloaded.UploadAllowed and not Reloaded.Running,'idle permission changes also persist across recreation');
   Check(not Owner.Visible,'UI fixture never displays a user-facing settings window');
   WriteLn('PASS ',Count,' live upload permission UI checks');
  finally Reloaded.Free;Page.Free;Owner.Free;StopServices;WSACleanup;SetEnvironmentVariable('LOCALAPPDATA',PChar(OldProfile));end;
 except on E:Exception do begin WriteLn(E.ClassName+': '+E.Message);Halt(1);end;end;
end.
