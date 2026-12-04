program PagePrewarmTests;
{$mode objfpc}{$H+}{$codepage utf8}
{$R ../app.res}
uses Interfaces,Forms,Classes,SysUtils,Windows,Types,Controls,Graphics,StdCtrls,ExtCtrls,ComCtrls,
 SettingsDialog,V16Pages,DesktopServices,WidgetModel,AppConfig,ToolsConfig,TestWindowIsolation,WorkspaceWindowIsolation;
type
 TSettingsAccess=class(TClockSettingsForm)public procedure Prime;end;
 TGraphicAccess=class(TGraphicControl)public procedure Render(DC:HDC);end;
 TDriver=class
  Pages,Editing,Queued:Integer;
  procedure Page(Sender:TObject);procedure Edit(Sender:TObject);procedure Wake(Data:PtrInt);
  procedure FailPaint(Sender:TObject);
 end;
var F:TSettingsAccess;Driver:TDriver;Config:TDesktopToolsConfig;C:TClockInstance;Clock:TClockPage;Cursor:TCursorPage;
 Nav:TListBox;NameEdit,KeyEdit:TEdit;ClockPreview,CursorPreview:TPaintBox;Timer:TTimer;
 Base,Previous,BeforeHandles,DiskBefore:string;I,J,PPI,Checks,BeforePages,BeforeEdit,BeforeWarm,BeforeImages:Integer;
 BeforeCursor,HotX,HotY,AfterX,AfterY,BeforeEnabled:Integer;ModelJSON:string;H1,H2:QWord;NativeCreations:Integer;CBTHook:HHOOK;
 Role:TComboBox;RoleImage:TImage;LiveURL:TEdit;SavedPaint:TNotifyEvent;Failed:Boolean;
procedure Check(OK:Boolean;const Msg:string);
begin Inc(Checks);if not OK then raise Exception.Create(Msg);WriteLn('PASS ',Msg);end;
procedure TSettingsAccess.Prime;begin PreparePages;end;
procedure TGraphicAccess.Render(DC:HDC);begin Canvas.Handle:=DC;try Canvas.Font.Assign(Font);Paint;finally Canvas.Handle:=0;end;end;
procedure TDriver.Page(Sender:TObject);begin Inc(Pages);end;
procedure TDriver.Edit(Sender:TObject);begin Inc(Editing);end;
procedure TDriver.Wake(Data:PtrInt);begin Inc(Queued);end;
procedure TDriver.FailPaint(Sender:TObject);begin raise Exception.Create('expected warm paint failure');end;
function NativeCreate(Code:Integer;WP:WPARAM;LP:LPARAM):LRESULT;stdcall;
begin if Code=HCBT_CREATEWND then Inc(NativeCreations);Result:=CallNextHookEx(CBTHook,Code,WP,LP);end;
function Handles:TStringList;
var S:TStringList;
 procedure Walk(P:TWinControl);
 var K:Integer;
 begin Check(P.HandleAllocated,'prewarmed native control retains its HWND '+P.ClassName);S.Add(IntToHex(P.Handle,16));for K:=0 to P.ControlCount-1 do if P.Controls[K]is TWinControl then Walk(TWinControl(P.Controls[K]));end;
begin S:=TStringList.Create;Walk(F);S.Sort;Result:=S;end;
function HandleText:string;
var S:TStringList;
begin S:=Handles;try Result:=S.Text;finally S.Free;end;end;
function ConfigText:string;
var S:TStringList;
begin S:=TStringList.Create;try S.LoadFromFile(ConfigFileName);Result:=S.Text;finally S.Free;end;end;
function ImageHash(P:TPaintBox):QWord;
var B:Graphics.TBitmap;X,Y:Integer;
begin
 B:=Graphics.TBitmap.Create;try B.SetSize(P.Width,P.Height);B.Canvas.Brush.Color:=clWhite;B.Canvas.FillRect(0,0,B.Width,B.Height);TGraphicAccess(P).Render(B.Canvas.Handle);
 Result:=0;for Y:=0 to B.Height-1 do for X:=0 to B.Width-1 do Result:=Result*QWord(1099511628211)xor QWord(ColorToRGB(B.Canvas.Pixels[X,Y]));
 finally B.Free;end;
end;
function EnabledClocks:Integer;
var K:Integer;
begin Result:=0;for K:=0 to Services.Clocks.Collection.Count-1 do if Services.Clocks.Collection.Item(K).Enabled then Inc(Result);end;
begin
 Application.Initialize;HideTestApplicationWindow;Previous:=SysUtils.GetEnvironmentVariable('LOCALAPPDATA');Base:=ExpandFileName('lib\tests\page-prewarm-'+IntToStr(GetCurrentProcessId)+'-'+IntToStr(GetTickCount64));ForceDirectories(Base);SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(Base)));
 InitializeTestDesktopServices;InstallWorkspaceWindowIsolation;Driver:=TDriver.Create;F:=nil;CBTHook:=SetWindowsHookExW(WH_CBT,@NativeCreate,0,GetCurrentThreadID);
 try
  try
   Config:=LoadToolsConfig;Config.ScreenshotDir:=Base+'\shots';Config.RecordDir:=Base+'\movies';Config.ScreenshotKey:='';Config.RecordKey:='';Config.RecordStopKey:='';Config.RecordPauseKey:='';Config.LiveKey:='';Config.LiveStopKey:='';SaveToolsConfig(Config);
   C:=Services.Clocks.Collection.Add(14);C.Name:='prewarm-clock';C.Enabled:=False;C.Running:=False;C.AccumulatedMS:=1000;
   F:=TSettingsAccess.CreateSettings(nil,LoadConfig);F.Scaled:=False;F.ShowInTaskbar:=stNever;F.OnPageChanged:=@Driver.Page;F.OnHotkeyEditingChanged:=@Driver.Edit;F.SelectClock(C);
   Clock:=nil;Cursor:=nil;Nav:=nil;KeyEdit:=nil;
   for I:=0 to F.ComponentCount-1 do begin
    if F.Components[I]is TClockPage then Clock:=TClockPage(F.Components[I]);if F.Components[I]is TCursorPage then Cursor:=TCursorPage(F.Components[I]);if F.Components[I]is TListBox then Nav:=TListBox(F.Components[I]);
    if(KeyEdit=nil)and(F.Components[I]is TEdit)and(TEdit(F.Components[I]).Text='')and Assigned(TEdit(F.Components[I]).OnEnter)then KeyEdit:=TEdit(F.Components[I]);
   end;
   Check((Clock<>nil)and(Cursor<>nil)and(Nav<>nil)and(KeyEdit<>nil),'prewarm fixture uses real settings pages and hotkey input');
   NameEdit:=nil;ClockPreview:=nil;CursorPreview:=nil;Timer:=nil;
   for I:=0 to Clock.ComponentCount-1 do begin if(Clock.Components[I]is TEdit)and(TEdit(Clock.Components[I]).Text=C.Name)then NameEdit:=TEdit(Clock.Components[I]);if(ClockPreview=nil)and(Clock.Components[I]is TPaintBox)then ClockPreview:=TPaintBox(Clock.Components[I]);if Clock.Components[I]is TTimer then Timer:=TTimer(Clock.Components[I]);end;
   for I:=0 to Cursor.ComponentCount-1 do if Cursor.Components[I]is TPaintBox then CursorPreview:=TPaintBox(Cursor.Components[I]);
   Check((NameEdit<>nil)and(ClockPreview<>nil)and(CursorPreview<>nil)and(Timer<>nil),'clock draft and both live previews exist');NameEdit.Text:='keep unsaved name';F.SelectToolPage(6);KeyEdit.OnEnter(KeyEdit);Check(F.EditingHotkey,'fixture holds a real hotkey-editing draft');
   BeforePages:=Driver.Pages;BeforeEdit:=Driver.Editing;BeforeCursor:=Services.Cursors.Selected;Services.Cursors.GetHotspot(0,HotX,HotY);BeforeEnabled:=EnabledClocks;ModelJSON:=C.JSON.AsJSON;DiskBefore:=ConfigText;
   Application.QueueAsyncCall(@Driver.Wake,0);F.Prime;
   Check((F.PrepareCount=1)and(F.PreparedPPI=F.PixelsPerInch)and(F.PreparedControls>100),'first preparation creates and primes actual native controls once');
   Check(not F.Visible and not IsWindowVisible(F.Handle),'preparing all pages cannot display the hidden workspace');
   Check((Nav.ItemIndex=6)and(Driver.Pages=BeforePages),'prewarm does not navigate or emit page-change events');
   Check(F.EditingHotkey and(Driver.Editing=BeforeEdit),'prewarm preserves active hotkey edit state and callbacks');
   Check(NameEdit.Text='keep unsaved name','prewarm preserves an unsaved clock field');Services.Cursors.GetHotspot(0,AfterX,AfterY);
   Check((Services.Cursors.Selected=BeforeCursor)and(HotX=AfterX)and(HotY=AfterY),'prewarm preserves selected cursor and hotspot drafts');
   Check((EnabledClocks=BeforeEnabled)and(C.JSON.AsJSON=ModelJSON),'prewarm neither enables clocks nor mutates formal clock configuration');
   Check(not Services.Share.Running and not Services.Cursors.Enabled,'prewarm starts neither file sharing nor a system cursor scheme');
   Check((F.MediaList.ReloadCount=0)and(F.MediaList.ScanCount=0)and not DirectoryExists(Config.RecordDir)and not DirectoryExists(Config.ScreenshotDir),'empty file page UI is prepared without scanning or creating media directories');
   Check(ConfigText=DiskBefore,'prewarm writes no configuration or media index');Check(Driver.Queued=0,'prewarm never pumps unrelated queued application work');
   BeforeImages:=Cursor.PreviewImageLoads;Check(BeforeImages=1,'cursor preview PNG is decoded into its owned cache');F.Prime;ImageHash(CursorPreview);ImageHash(CursorPreview);
   Check((F.PrepareCount=1)and(Cursor.PreviewImageLoads=BeforeImages),'repeated preparation and paints reuse the same cursor PNG');
   KeyEdit.OnExit(KeyEdit);F.Visible:=True;Application.ProcessMessages;HideTestApplicationWindow;Check(Driver.Queued=1,'unrelated queued work remains intact for the normal message loop');
   BeforeHandles:=HandleText;BeforeWarm:=F.PrepareCount;NativeCreations:=0;
   for I:=0 to 9 do F.SelectToolPage(I);
   Check(NativeCreations=0,'switching every page after preparation creates no additional native HWND');
   Check(HandleText=BeforeHandles,'all settings controls reuse exactly the prepared HWNDs');Check(F.PrepareCount=BeforeWarm,'menu switching never reprimes every page');
   Check(F.MediaList.ReloadCount=2,'only the two explicit file-page visits refresh the media library');
   F.Hide;F.Visible:=True;F.SelectToolPage(2);F.AutoAdjustLayout(lapAutoAdjustForDPI,F.PixelsPerInch,F.PixelsPerInch,1,1);F.Prime;
   Check(F.PrepareCount=BeforeWarm,'same-DPI layout and repeated Show reuse prior preparation');
   for J:=1 to 2 do begin PPI:=96+J*48;BeforeWarm:=F.PrepareCount;F.AutoAdjustLayout(lapAutoAdjustForDPI,F.PixelsPerInch,PPI,1,1);F.Prime;Check((F.PreparedPPI=PPI)and(F.PrepareCount=BeforeWarm+1),'actual DPI change reprimes exactly once at '+IntToStr(PPI));BeforeWarm:=F.PrepareCount;F.Prime;F.SelectToolPage(6);F.SelectToolPage(7);Check(F.PrepareCount=BeforeWarm,'DPI '+IntToStr(PPI)+' menu reuse stays warm');Check(Abs(F.ClientWidth-MulDiv(720,PPI,96))<=1,'native page preparation preserves compact window proportions at '+IntToStr(PPI));end;
   F.SelectClock(C);H1:=ImageHash(ClockPreview);C.AccumulatedMS:=121000;Timer.OnTimer(Timer);H2:=ImageHash(ClockPreview);Check(H1<>H2,'clock preview still renders current timer state instead of a cached page bitmap');
   Role:=nil;for I:=0 to Cursor.ComponentCount-1 do if(Cursor.Components[I]is TComboBox)and(TComboBox(Cursor.Components[I]).Items.Count=17)then Role:=TComboBox(Cursor.Components[I]);
   RoleImage:=nil;for I:=0 to Cursor.ComponentCount-1 do if(Cursor.Components[I]is TImage)and(TImage(Cursor.Components[I]).Tag=1)and(TImage(Cursor.Components[I]).Parent.Parent is TPanel)then RoleImage:=TImage(Cursor.Components[I]);
   Check((Role<>nil)and(RoleImage<>nil)and Assigned(RoleImage.OnClick),'cursor role card is a real reusable control');BeforeImages:=Cursor.PreviewImageLoads;RoleImage.OnClick(RoleImage);ImageHash(CursorPreview);
   Check(Cursor.PreviewImageLoads=BeforeImages+1,'changing cursor PNG path refreshes its cached image exactly once');ImageHash(CursorPreview);Check(Cursor.PreviewImageLoads=BeforeImages+1,'subsequent paints reuse the newly selected cursor image');
   BeforeWarm:=F.PrepareCount;F.UpdateLiveState(lpsRunning,'http://127.0.0.1/test-view','test running');LiveURL:=nil;
   for I:=0 to F.ComponentCount-1 do if(F.Components[I]is TEdit)and(TEdit(F.Components[I]).Text='http://127.0.0.1/test-view')then LiveURL:=TEdit(F.Components[I]);
   Check((LiveURL<>nil)and LiveURL.ReadOnly,'prewarmed live page still accepts current viewing addresses');F.UpdateLiveState(lpsIdle,'','test idle');Check(LiveURL.Text='','returning to idle clears the real live address control');Check(F.PrepareCount=BeforeWarm,'live state changes never reprepare all pages');
   SavedPaint:=ClockPreview.OnPaint;ClockPreview.OnPaint:=@Driver.FailPaint;BeforeWarm:=F.PrepareCount;Failed:=False;
   try try F.AutoAdjustLayout(lapAutoAdjustForDPI,F.PixelsPerInch,144,1,1);except on E:Exception do Failed:=E.Message='expected warm paint failure';end;finally ClockPreview.OnPaint:=SavedPaint;end;
   Check(Failed and IsWindowVisible(F.Handle),'failed first painting restores native redraw and leaves the visible workspace usable');F.Prime;Check(F.PrepareCount=BeforeWarm+1,'failed preparation clears its busy guard and can be retried');
   Check(TestApplicationWindowIsolated and TestDesktopWidgetsMatch,'proxy and clock host remain isolated during all preparation and native paints');
   WriteLn('PASS ',Checks,' native page preparation, handle reuse, cache and draft checks');
  except on E:Exception do begin WriteLn('FAIL ',E.ClassName,': ',E.Message);DumpExceptionBackTrace(Output);ExitCode:=1;end;end;
 finally F.Free;Driver.Free;if CBTHook<>0 then UnhookWindowsHookEx(CBTHook);UninstallWorkspaceWindowIsolation;SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(Previous)));end;
end.
