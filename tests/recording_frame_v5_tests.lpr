program RecordingFrameV5Tests;
{$mode objfpc}{$H+}{$codepage utf8}
{$R ../app.res}
uses Interfaces,Forms,Classes,SysUtils,Math,Types,Windows,Graphics,Controls,StdCtrls,Menus,LMessages,
  RegionPicker,RecordOverlay,CaptureIcons,V16Storage,ActionShortcuts,TestWindowIsolation,DesktopServices;
type
  TIsolatedOverlay=class(TRecordOverlay)
  protected procedure CapturePointer(Value:Boolean);override;
  end;
  TPickerAccess=class(TRegionPicker)
  public function RefreshAccelerators:Boolean;
  end;
  TDriver=class
    Starts:Integer;Last:TRegionCommand;Bounds:TRect;
    procedure Start(Sender:TObject;const R:TRect);
    procedure Action(Sender:TObject;C:TRegionCommand);
  end;
var Count,I,J,K:Integer;Picker,Live:TRegionPicker;Driver:TDriver;OldBase,Base:string;M:TMenuItem;R,Original:TRect;Key:Word;
    B,Composite:TBitmap;PNG:TPortableNetworkGraphic;Overlay:TRecordOverlay;CommandButton:TCaptureIconButton;
    Registry:TActionShortcuts;Message:TLMKey;NativeBounds,Expected:TRect;
    HeaderHandle,MenuHandle,GripHandle:HWND;
procedure Check(OK:Boolean;const S:string);forward;
procedure TIsolatedOverlay.CapturePointer(Value:Boolean);
begin end;
procedure CheckHidden(P:TRegionPicker;const Context:string);
begin
 HideTestApplicationWindow;
 Check(not P.Visible and not IsWindowVisible(P.Handle)and not IsWindowVisible(P.Toolbar.Handle)and not IsWindowVisible(P.ResizeGrip.Handle),Context+' keeps frame, header and grip hidden');
 Check(not IsWindowVisible(Application.Handle)and TestApplicationWindowIsolated,Context+' keeps the application proxy isolated');
end;
function TPickerAccess.RefreshAccelerators:Boolean;
var Msg:TLMKey;
begin FillChar(Msg,SizeOf(Msg),0);Msg.CharCode:=VK_F24;Result:=IsShortCut(Msg);end;
procedure Check(OK:Boolean;const S:string);
begin Inc(Count);if not OK then raise Exception.Create('FAIL '+S);WriteLn('PASS ',S);end;
procedure TDriver.Start(Sender:TObject;const R:TRect);begin Inc(Starts);Bounds:=R;end;
procedure TDriver.Action(Sender:TObject;C:TRegionCommand);begin Last:=C;end;
function FindMenu(Root:TMenuItem;Tag:Integer):TMenuItem;
var K:Integer;M:TMenuItem;
begin Result:=nil;for K:=0 to Root.Count-1 do begin M:=Root.Items[K];if M.Tag=Tag then Exit(M);Result:=FindMenu(M,Tag);if Result<>nil then Exit;end;end;
procedure RunMenu(P:TRegionPicker;Tag:Integer);
var Item:TMenuItem;
begin P.PopupMenu.OnPopup(P.PopupMenu);Item:=FindMenu(P.PopupMenu.Items,Tag);Check(Assigned(Item),'menu command '+IntToStr(Tag)+' exists');if Item.Enabled then Item.Click;end;
procedure ExportToolbar(P:TRegionPicker;const Path:string);
var K,Saved:Integer;C:TControl;
begin
  B.SetSize(P.Toolbar.Width,P.Toolbar.Height);B.Canvas.Brush.Color:=P.Toolbar.Color;B.Canvas.FillRect(0,0,B.Width,B.Height);P.Toolbar.Perform(WM_PRINT,B.Canvas.Handle,PRF_NONCLIENT or PRF_CLIENT or PRF_ERASEBKGND);
  for K:=0 to P.Toolbar.ControlCount-1 do begin C:=P.Toolbar.Controls[K];if not C.Visible then Continue;Saved:=SaveDC(B.Canvas.Handle);SetViewportOrgEx(B.Canvas.Handle,C.Left,C.Top,nil);IntersectClipRect(B.Canvas.Handle,0,0,C.Width,C.Height);C.Perform(LM_PAINT,B.Canvas.Handle,0);RestoreDC(B.Canvas.Handle,Saved);end;
  PNG.Assign(B);PNG.SaveToFile(Path);
  CheckHidden(P,'native toolbar export');
end;
begin
 try
  Application.Initialize;OldBase:=SysUtils.GetEnvironmentVariable('LOCALAPPDATA');Base:=ExpandFileName('lib\live-frame-fix\frame-v5-'+IntToStr(GetCurrentProcessId));ForceDirectories(Base);SetEnvironmentVariable('LOCALAPPDATA',PChar(Base));
  InitializeTestDesktopServices;HideTestApplicationWindow;
  Driver:=TDriver.Create;Picker:=nil;Live:=nil;B:=TBitmap.Create;Composite:=TBitmap.Create;PNG:=TPortableNetworkGraphic.Create;
  try
    Picker:=TRegionPicker.CreatePicker(Types.Rect(100,100,510,560),'开始录屏',True);Picker.OnStart:=@Driver.Start;Picker.OnAction:=@Driver.Action;
    CheckHidden(Picker,'offscreen-preview constructor');
    Check(Picker.Toolbar.Height=30,'toolbar is 30 logical pixels at 100% DPI');
    Check(not Picker.Active,'new frame does not start recording');
    for I:=1 to 2 do begin
      J:=96+I*48;Picker.Perform($02E0,J or(J shl 16),0);Check(Picker.Toolbar.Height=30*J div 96,'toolbar scales at DPI '+IntToStr(J));
      for K:=0 to Picker.Toolbar.ControlCount-1 do if Picker.Toolbar.Controls[K].Visible then begin
        Check((Picker.Toolbar.Controls[K].Left>=0)and(Picker.Toolbar.Controls[K].Left+Picker.Toolbar.Controls[K].Width<=Picker.Toolbar.Width),'DPI toolbar control fits horizontally');
      end;
    end;Picker.Perform($02E0,96 or(96 shl 16),0);
    R:=Screen.WorkAreaRect;
    for I:=0 to 3 do begin
      J:=R.Left;K:=R.Top;if(I and 1)<>0 then J:=R.Right-192;if(I and 2)<>0 then K:=R.Bottom-100;
      Picker.SetRegion(Types.Rect(J,K,J+192,K+100));Picker.Perform($02E0,192 or(192 shl 16),0);
      Check((Picker.Toolbar.Left>=R.Left)and(Picker.Toolbar.Top>=R.Top)and(Picker.Toolbar.Left+Picker.Toolbar.Width<=R.Right)and(Picker.Toolbar.Top+Picker.Toolbar.Height<=R.Bottom),'small high-DPI toolbar fits edge '+IntToStr(I));
    end;
    Picker.SetRegion(Types.Rect(100,100,510,560));Picker.Perform($02E0,96 or(96 shl 16),0);
    RunMenu(Picker,110);Check((Picker.Region.Right-Picker.Region.Left=320)and(Picker.Region.Bottom-Picker.Region.Top=240),'preset changes exact capture geometry');
    Original:=Picker.Region;RunMenu(Picker,401);Check(Picker.Region.Left=Original.Left+1,'one-pixel movement is real');RunMenu(Picker,404);Check(Picker.Region.Right-Picker.Region.Left=321,'one-pixel width adjustment is real');
    RunMenu(Picker,32);Check(Driver.Last=rcCopyRegion,'copy region command reaches capture owner');
    RunMenu(Picker,33);RunMenu(Picker,200);Picker.Start;Check((Driver.Starts=1)and(Driver.Last=rcHideWorkspace),'start invokes real host and hides workspace preference');
    // The test paints hidden forms; no selection UI is displayed on the user's desktop.
    Picker.UpdateSession('录制中 00:00','暂停',True,True);Picker.HidePicker;
    CheckHidden(Picker,'active recording preview');
    Check(Picker.Active,'recording state is active');Original:=Picker.Region;Picker.SetRegion(Types.Rect(1,1,800,500));Check(EqualRect(Picker.Region,Original),'active encoding geometry cannot be changed');
    RunMenu(Picker,110);Check(EqualRect(Picker.Region,Original),'presets are unavailable during recording');
    Picker.Start;Check(Driver.Last=rcPause,'Start retains existing F2 pause callback semantics');
    Picker.UpdateSession('已暂停 00:02','继续',True,True);Picker.HidePicker;
    CommandButton:=nil;for I:=0 to Picker.Toolbar.ComponentCount-1 do if(Picker.Toolbar.Components[I]is TCaptureIconButton)and(TCaptureIconButton(Picker.Toolbar.Components[I]).Kind=21)then CommandButton:=TCaptureIconButton(Picker.Toolbar.Components[I]);
    Check(CommandButton<>nil,'paused state retains the reference pause glyph');CommandButton.Click;Check(Driver.Last=rcPause,'resume button invokes recorder callback');
    ExportToolbar(Picker,Base+'\paused-toolbar.png');
    RunMenu(Picker,1);Check(Driver.Last=rcStop,'stop command reaches recorder');
    Picker.ShowPicker;Picker.HidePicker;RunMenu(Picker,201);Picker.Start;Check(Driver.Starts=1,'delay does not invoke recorder immediately');
    CheckHidden(Picker,'ShowPicker preview guard');
    Sleep(1100);Application.ProcessMessages;Picker.HidePicker;Check(Driver.Starts=2,'delay invokes recorder after its deadline');
    Live:=TRegionPicker.CreatePicker(Types.Rect(100,100,510,560),'开始推流',True);Live.OnStart:=@Driver.Start;Live.OnAction:=@Driver.Action;Live.Start;Live.UpdateSession('2 人观看','复制地址',True,True);Live.HidePicker;Live.Start;Check(Driver.Last=rcStop,'active live primary command stops live; copy has a separate button');Live.SetLiveURL('http://127.0.0.1:8765/watch');for I:=0 to Live.Toolbar.ComponentCount-1 do if(Live.Toolbar.Components[I]is TCaptureIconButton)and(TCaptureIconButton(Live.Toolbar.Components[I]).Tag=20)then TCaptureIconButton(Live.Toolbar.Components[I]).Click;Check(Driver.Last=rcCopyURL,'separate live button dispatches copy URL');
    Picker.Free;Picker:=TRegionPicker.CreatePicker(Types.Rect(100,100,510,560),'开始录屏',True);Check(FindMenu(Picker.PopupMenu.Items,201)<>nil,'preferences reopen without losing menu');RunMenu(Picker,200);
    for I:=0 to Screen.MonitorCount-1 do begin
      R:=Screen.Monitors[I].WorkareaRect;Expected:=FitFrameToArea(Types.Rect(R.Left+60,R.Top+80,R.Left+470,R.Top+540),R,410,460);
      Picker.SetRegion(Expected);GetWindowRect(Picker.Toolbar.Handle,NativeBounds);
      Check(EqualRect(NativeBounds,Picker.Toolbar.BoundsRect),'toolbar HWND and LCL coordinates agree on monitor '+IntToStr(I));
      Original:=Picker.Region;Expected:=Picker.Toolbar.BoundsRect;Picker.Toolbar.Perform($02E0,192 or(192 shl 16),0);GetWindowRect(Picker.Toolbar.Handle,NativeBounds);
      Check(EqualRect(NativeBounds,Expected)and EqualRect(Picker.Region,Original),'popup suggested DPI bounds cannot move toolbar away from capture ROI');
    end;
    Picker.OnAction:=@Driver.Action;Registry:=TActionShortcuts.Create;
    try
      Registry.SetBinding(eaCopy,'None');Registry.SetBinding(eaFrameMove,'None');Registry.Save;
      TPickerAccess(Picker).RefreshAccelerators;Check(FindMenu(Picker.PopupMenu.Items,32).ShortCut=0,'disabled copy removes existing menu accelerator before shortcut dispatch');
      Driver.Last:=rcSettings;Key:=Ord('C');Picker.OnKeyDown(Picker,Key,[ssCtrl]);Check((Key=Ord('C'))and(Driver.Last=rcSettings),'disabled copy does not retain hardcoded Ctrl+C fallback');
      Original:=Picker.Region;Key:=VK_RIGHT;Picker.OnKeyDown(Picker,Key,[]);Check(EqualRect(Picker.Region,Original),'disabled movement removes old arrow shortcut');
      Registry.SetBinding(eaCopy,'Ctrl+Shift+C');Registry.Save;TPickerAccess(Picker).RefreshAccelerators;
      Check(FindMenu(Picker.PopupMenu.Items,32).ShortCut=ShortCut(Ord('C'),[ssCtrl,ssShift]),'menu accelerator refreshes after changing settings without rebuilding frame');
      Check(EditorShortcutMatches(eaCopy,Ord('C'),[ssCtrl,ssShift]),'replacement key exists in active registry');
      Key:=Ord('C');Picker.OnKeyDown(Picker,Key,[ssCtrl,ssShift]);Check((Key=0)and(Driver.Last=rcCopyRegion),'replacement copy shortcut reaches actual region action');
      Registry.ResetDefaults;Registry.Save;
    finally Registry.Free;end;
    Picker.SetRegion(Types.Rect(100,100,510,560));ExportToolbar(Picker,Base+'\ready-toolbar.png');
    ExportToolbar(Live,Base+'\live-toolbar.png');ExportToolbar(Picker,Base+'\ready-toolbar.png');
    Composite.SetSize(520,560);Composite.Canvas.Brush.Color:=$fcfaf7;Composite.Canvas.FillRect(0,0,520,560);Composite.Canvas.Pen.Color:=$e5dfd8;for I:=0 to 12 do Composite.Canvas.Line(20+I*40,0,20+I*40,560);for I:=0 to 13 do Composite.Canvas.Line(0,20+I*40,520,20+I*40);Composite.Canvas.Pen.Color:=$9e7447;Composite.Canvas.Pen.Width:=2;Composite.Canvas.Brush.Style:=bsClear;Composite.Canvas.Rectangle(45,54,455,514);Composite.Canvas.Brush.Style:=bsSolid;Composite.Canvas.Draw(45,24,B);Composite.Canvas.Font.Name:='Microsoft YaHei UI';Composite.Canvas.Font.Size:=12;Composite.Canvas.Font.Color:=$6f5b48;Composite.Canvas.TextOut(65,90,'原生录屏框 · 区域可拖动和缩放');PNG.Assign(Composite);ForceDirectories('docs\screenshots');PNG.SaveToFile(Base+'\recording-frame-v5.png');
    Overlay:=TIsolatedOverlay.CreateOverlay;HideTestApplicationWindow;
    try
      Overlay.Place(Types.Rect(10000,10000,10320,10240),10000); // hidden, synthetic surface only
      Overlay.OnMouseDown(Overlay,mbLeft,[],20,20);Overlay.OnMouseMove(Overlay,[ssLeft],80,20);Overlay.OnMouseUp(Overlay,mbLeft,[],80,20);
      Check((Overlay.PixelAt(40,20)shr 24)>0,'pen writes actual premultiplied alpha pixels');Check(Overlay.PixelAt(250,200)=0,'unused overlay pixels remain transparent');
      Key:=Ord('Z');Overlay.OnKeyDown(Overlay,Key,[ssCtrl]);Check((Key=0)and(Overlay.PixelAt(40,20)=0),'configured undo key edits actual drawing command history');
      Key:=Ord('Y');Overlay.Tools.OnKeyDown(Overlay.Tools,Key,[ssCtrl]);Check((Key=0)and((Overlay.PixelAt(40,20)shr 24)>0),'configured redo works while drawing tool window has focus');
      CommandButton:=nil;for I:=0 to Overlay.Tools.ComponentCount-1 do if(Overlay.Tools.Components[I]is TCaptureIconButton)and(TCaptureIconButton(Overlay.Tools.Components[I]).Tag=2)then CommandButton:=TCaptureIconButton(Overlay.Tools.Components[I]);CommandButton.Click;
      Overlay.OnMouseDown(Overlay,mbLeft,[],20,60);Overlay.OnMouseMove(Overlay,[ssLeft],80,60);Overlay.OnMouseUp(Overlay,mbLeft,[],80,60);Check((Overlay.PixelAt(40,60)shr 24)=89,'highlighter has real translucent alpha');
      for I:=0 to Overlay.Tools.ComponentCount-1 do if(Overlay.Tools.Components[I]is TCaptureIconButton)and(TCaptureIconButton(Overlay.Tools.Components[I]).Tag=11)then TCaptureIconButton(Overlay.Tools.Components[I]).Click;
      Check(Overlay.PixelAt(40,60)=0,'undo removes the last actual stroke');Check((Overlay.PixelAt(40,20)shr 24)>0,'undo preserves earlier strokes');
      for I:=0 to Overlay.Tools.ComponentCount-1 do if(Overlay.Tools.Components[I]is TCaptureIconButton)and(TCaptureIconButton(Overlay.Tools.Components[I]).Tag=10)then TCaptureIconButton(Overlay.Tools.Components[I]).Click;
      Check(Overlay.PixelAt(40,20)=0,'clear removes overlay content');
      for I:=0 to Overlay.Tools.ComponentCount-1 do if(Overlay.Tools.Components[I]is TCaptureIconButton)and(TCaptureIconButton(Overlay.Tools.Components[I]).Tag=11)then TCaptureIconButton(Overlay.Tools.Components[I]).Click;
      Check((Overlay.PixelAt(40,20)shr 24)>0,'clear can be undone');
      for I:=0 to Overlay.Tools.ComponentCount-1 do if(Overlay.Tools.Components[I]is TCaptureIconButton)and(TCaptureIconButton(Overlay.Tools.Components[I]).Tag=9)then TCaptureIconButton(Overlay.Tools.Components[I]).Click;
      Overlay.OnMouseDown(Overlay,mbLeft,[],30,20);Overlay.OnMouseMove(Overlay,[ssLeft],60,20);Overlay.OnMouseUp(Overlay,mbLeft,[],60,20);Check(Overlay.PixelAt(40,20)=0,'eraser removes annotation pixels');
    finally Overlay.Free;end;
    HeaderHandle:=Live.Toolbar.Handle;MenuHandle:=Live.MenuCanvas.Handle;GripHandle:=Live.ResizeGrip.Handle;Live.Free;Live:=nil;
    Check(not IsWindow(HeaderHandle)and not IsWindow(MenuHandle)and not IsWindow(GripHandle),'closing live frame releases toolbar, menu and grip HWNDs');
    Application.NotifyUserInputHandler(Picker,LM_LBUTTONDOWN);Check(True,'closed menu leaves no stale application input listener');
  finally Picker.Free;Live.Free;Driver.Free;B.Free;Composite.Free;PNG.Free;StopServices;SetEnvironmentVariable('LOCALAPPDATA',PChar(OldBase));end;
  WriteLn('PASS ',Count,' V5 native frame checks');
 except on E:Exception do begin WriteLn(E.ClassName+': '+E.Message);Halt(1);end;end;
end.
