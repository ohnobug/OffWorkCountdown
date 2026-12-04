program ShareUploadUITests;
{$mode objfpc}{$H+}{$codepage utf8}
{$R ../app.res}
uses Interfaces,Forms,Classes,SysUtils,Windows,WinSock,Controls,StdCtrls,
 NativeShare,V16Pages,DesktopServices,V16Storage,fpjson,TestWindowIsolation;
var Base,Folder,OldProfile,OriginalURL:string;Owner:TForm;Page:TSharePage;
 Upload,FixedMode,Chat:TCheckBox;UploadLabel,ChatLabel:TLabel;URL:TEdit;StopButton,ApplyButton:TButton;AddressError:TLabel;EnterKey:Word;
 C:TShareConfig;W:TWSAData;K,Count,PPI:Integer;O:TJSONObject;Reloaded:TNativeShare;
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
   Upload:=TCheckBox(Page.FindComponent('ShareUploadAllowed'));FixedMode:=TCheckBox(Page.FindComponent('ShareFixedAddress'));UploadLabel:=TLabel(Page.FindComponent('ShareUploadLabel'));URL:=TEdit(Page.FindComponent('ShareAccessURL'));StopButton:=nil;
   Chat:=TCheckBox(Page.FindComponent('ShareChatEnabled'));ChatLabel:=TLabel(Page.FindComponent('ShareChatLabel'));
   for K:=0 to Page.ComponentCount-1 do begin
    if Page.Components[K]is TLabel then Check(TLabel(Page.Components[K]).Caption<>'访问权限','redundant permission row is absent');

    if(Page.Components[K]is TButton)and(TButton(Page.Components[K]).Caption='停止服务')then StopButton:=TButton(Page.Components[K]);
   end;
   ApplyButton:=TButton(Page.FindComponent('ShareApplyAddress'));AddressError:=TLabel(Page.FindComponent('ShareAddressError'));
   Check((ApplyButton<>nil)and(AddressError<>nil)and URL.ReadOnly,'rotating mode exposes an actual readonly address and no fake editor');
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
   Check((Chat<>nil)and(ChatLabel<>nil)and Chat.Enabled and Chat.Checked and Services.Share.ChatEnabled,'fresh sharing enables chat through a real native checkbox');
   Chat.Checked:=False;
   Check(Services.Share.Running and not Services.Share.ChatEnabled and not Services.Share.UploadAllowed,'chat can be disabled without stopping sharing or changing file upload permission');
   Check((Services.Share.URL=OriginalURL)and(URL.Text=OriginalURL),'disabling chat preserves the shared address');
   O:=LoadState('share');try Check(not O.Get('chatEnabled',True)and O.Get('enabled',False),'chat permission persists immediately while sharing remains enabled');finally O.Free;end;
   ChatLabel.OnClick(ChatLabel);
   Check(Chat.Checked and Services.Share.ChatEnabled and(Services.Share.URL=OriginalURL),'clicking the chat label re-enables chat without replacing the listener address');
   FixedMode.Checked:=True;
   Check(Services.Share.FixedAddress and(URL.Text=OriginalURL),'fixed address switch keeps the running URL and chat session');
   O:=LoadState('share');try Check(O.Get('fixedAddress',False),'fixed address mode persists immediately');finally O.Free;end;
   Check(not URL.ReadOnly and ApplyButton.Visible,'fixed mode allows native address editing with an Apply action');
   URL.Text:='/my-share_01/';ApplyButton.Click;
   Check(Services.Share.Running and(Services.Share.FixedPath='my-share_01')and(Pos('/my-share_01/',URL.Text)>0),'Apply changes the live fixed path and normalizes the complete address');
   Check(not AddressError.Visible,'a valid custom path has no error');
   O:=LoadState('share');try Check(O.Get('fixedToken','')='my-share_01','custom fixed path is written to the single JSON');finally O.Free;end;
   OriginalURL:=Services.Share.URL;
   URL.Text:='http://example.invalid:8080/not-this-host';ApplyButton.Click;
   Check(AddressError.Visible and(AddressError.Caption<>'')and(Services.Share.URL=OriginalURL),'editing another host is rejected inline without altering the listener');
   URL.Text:='/bad/../';ApplyButton.Click;
   Check(AddressError.Visible and(Services.Share.URL=OriginalURL),'unsafe paths are rejected without a modal or URL change');
   URL.Text:='/via-enter/';EnterKey:=VK_RETURN;URL.OnKeyDown(URL,EnterKey,[]);
   Check((EnterKey=0)and(Services.Share.FixedPath='via-enter')and not AddressError.Visible,'Enter applies the fixed path and consumes the default form key');
   OriginalURL:=Services.Share.URL;
   URL.Text:='/draft-survives/';Upload.Checked:=True;
   Check(URL.Text='/draft-survives/','changing upload permission does not discard an unfinished address edit');
   Chat.Checked:=False;
   Check((URL.Text='/draft-survives/')and Services.Share.UploadAllowed,'chat permission does not discard an address draft or revoke regular file uploads');
   Chat.Checked:=True;
   URL.Text:='/via-enter/';ApplyButton.Click;Upload.Checked:=False;
   for PPI in[96,144,192]do begin
    Owner.AutoAdjustLayout(lapAutoAdjustForDPI,Owner.PixelsPerInch,PPI,1,1);FixedMode.Checked:=False;FixedMode.Checked:=True;
    Check((URL.Parent.Left+URL.Parent.Width<ApplyButton.Left)and(ApplyButton.Left+ApplyButton.Width<ApplyButton.Parent.ClientWidth),'address editor and Apply remain separate at DPI '+IntToStr(PPI));
    Check(AddressError.Left+AddressError.Width<=AddressError.Parent.ClientWidth,'inline error stays inside its card at DPI '+IntToStr(PPI));
    Check((Upload.Left+Upload.Width<ChatLabel.Left)and(ChatLabel.Left+ChatLabel.Width<Chat.Left)and(Chat.Left+Chat.Width<=Chat.Parent.ClientWidth),'upload and chat controls remain separate at DPI '+IntToStr(PPI));
   end;

   StopButton.Click;StopButton.Click;
   Check(Services.Share.Running and(Services.Share.URL=OriginalURL),'fixed mode reuses its exact access path on restart');
   FixedMode.Checked:=False;Check(URL.ReadOnly and not ApplyButton.Visible,'rotating address returns to readonly mode');Check(not Services.Share.FixedAddress and(URL.Text=OriginalURL),'random mode switch retains active sessions');
   StopButton.Click;StopButton.Click;
   Check(Services.Share.Running and(Services.Share.URL<>OriginalURL),'next random start receives a new access path');
   StopButton.Click;
   Check(not Services.Share.Running and Upload.Enabled and(URL.Text=''),'stopping clears URL while permission control remains available');
   O:=LoadState('share');try Check(not O.Get('upload',True)and not O.Get('enabled',True),'explicit stop preserves the chosen upload permission');finally O.Free;end;
   FixedMode.Checked:=True;Check(not URL.ReadOnly and(URL.Text<>''),'idle fixed mode previews a real editable address');
   URL.Text:='before-start';ApplyButton.Click;Check(not Services.Share.Running and(Services.Share.FixedPath='before-start'),'idle path editing persists without opening a listener');
   StopButton.Click;Check(Services.Share.Running and(Pos('/before-start/',Services.Share.URL)>0),'starting uses the custom idle path');
   URL.Text:='/bad/../';StopButton.Click;
   Check(not Services.Share.Running and not Services.Share.Config.Enabled,'an invalid unfinished address cannot prevent stopping the service');
   O:=LoadState('share');try Check(not O.Get('enabled',True),'Stop still persists disabled service intent with an invalid draft');finally O.Free;end;
   Chat.Checked:=False;Check(not Services.Share.Running and not Services.Share.ChatEnabled,'chat can also be disabled while the service is stopped');
   Page.Free;Page:=nil;StopServices;
   Reloaded:=TNativeShare.Create;
   Check(Reloaded.FixedAddress and(Reloaded.FixedPath='before-start'),'custom path restores across service recreation');
   Check(not Reloaded.Running and not Reloaded.UploadAllowed,'recreated service restores disabled permission without an unintended listener');
   Check(not Reloaded.ChatEnabled,'recreated service restores the chosen disabled chat setting');
   Reloaded.SetUploadAllowed(True);Reloaded.Free;Reloaded:=TNativeShare.Create;
   Check(Reloaded.UploadAllowed and not Reloaded.Running,'idle permission changes also persist across recreation');
   Reloaded.SetChatEnabled(True);Reloaded.Free;Reloaded:=TNativeShare.Create;
   Check(Reloaded.ChatEnabled and Reloaded.UploadAllowed and not Reloaded.Running,'re-enabling chat persists independently of file upload and listener state');
   Check(not Owner.Visible,'UI fixture never displays a user-facing settings window');
   WriteLn('PASS ',Count,' live upload permission UI checks');
  finally Reloaded.Free;Page.Free;Owner.Free;StopServices;WSACleanup;SetEnvironmentVariable('LOCALAPPDATA',PChar(OldProfile));end;
 except on E:Exception do begin WriteLn(E.ClassName+': '+E.Message);Halt(1);end;end;
end.
