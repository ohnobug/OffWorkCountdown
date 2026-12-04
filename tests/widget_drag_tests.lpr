program WidgetDragTests;
{$mode objfpc}{$H+}{$codepage utf8}
{$R ../app.res}
uses Interfaces,Forms,Controls,StdCtrls,ExtCtrls,SysUtils,Classes,Types,Windows,MultiMon,WidgetModel,WidgetManager,DesktopHost,AppConfig,V16DesktopPreview,ClockLayoutSession,TestWindowIsolation;
type
 TStageDriver=class
 private
  FTimer:TTimer;FAction:Integer;FOriginalX,FOriginalY,FOriginalMonitor,FOriginalScale:Integer;
  FOriginalWidth,FOriginalHeight,FConfirmedScale,FConfirmedWidth,FConfirmedHeight:Integer;
  FError:string;FRan:Boolean;FLiveAccumulated,FLiveStarted:QWord;FLiveRunning:Boolean;
  procedure Tick(Sender:TObject);
 public
  constructor Create;destructor Destroy;override;
  procedure Run(Action:Integer);
 end;
var Host,Icons,W:HWND;WC:TWNDCLASSW;ClassAtom:Windows.ATOM;M:TWidgetManager;C,D:TClockInstance;Disk:TClockCollection;
    Base,Previous:string;G:TGUID;R,HR:TRect;Checks,BeforeX,BeforeY:Integer;Saved,TimerClock:TClockInstance;
    MessageHook,ActivationHook:HHOOK;StageDriver:TStageDriver;StageHooksSeen:Integer;
    StageWindow,RemovedWindow:HWND;StageOriginalProc:WNDPROC;RemovedID:string;E:TClockInstance;Layout:TClockLayoutSession;
procedure Check(OK:Boolean;const Name:string);begin Inc(Checks);if not OK then raise Exception.Create(Name);WriteLn('PASS ',Name);end;
function MousePoint(X,Y:Integer):LPARAM;
begin Result:=LPARAM(LongWord(X and $FFFF)or(LongWord(Y and $FFFF)shl 16));end;
function HitCenter:HWND;
var Q:TPoint;Bounds:TRect;
begin GetWindowRect(W,Bounds);Q:=Types.Point((Bounds.Left+Bounds.Right)div 2,(Bounds.Top+Bounds.Bottom)div 2);Windows.ScreenToClient(Host,Q);Result:=ChildWindowFromPointEx(Host,Q,CWP_SKIPINVISIBLE or CWP_SKIPDISABLED or CWP_SKIPTRANSPARENT);end;
procedure DragTo(X,Y:Integer);
var Bounds:TRect;
begin
 GetWindowRect(W,Bounds);SendMessageW(W,WM_LBUTTONDOWN,MK_LBUTTON,MousePoint(60,50));
 SendMessageW(W,WM_MOUSEMOVE,MK_LBUTTON,MousePoint(X-Bounds.Left+60,Y-Bounds.Top+50));
 SendMessageW(W,WM_LBUTTONUP,0,MousePoint(60,50));
end;
function FindSaved(const ID:string):TClockInstance;
var K:Integer;
begin Result:=nil;for K:=0 to Disk.Count-1 do if Disk.Item(K).ID=ID then Exit(Disk.Item(K));end;
procedure CheckSaved(X,Y:Integer;const Name:string);
begin Disk:=TClockCollection.Create;try Saved:=FindSaved(C.ID);Check((Saved<>nil)and(Saved.X=X)and(Saved.Y=Y),Name);finally FreeAndNil(Disk);end;end;
procedure CheckSavedScale(Scale:Integer;const Name:string);
begin Disk:=TClockCollection.Create;try Saved:=FindSaved(C.ID);Check((Saved<>nil)and(Saved.Scale=Scale),Name);finally FreeAndNil(Disk);end;end;
// These hooks affect only this test's UI thread. They relocate the actual modal
// before it is shown and reject its activation, leaving the user's windows,
// pointer and keyboard untouched. Production receives the normal fullscreen UI.
function OffscreenStageProc(Wnd:HWND;Msg:UINT;WP:WPARAM;LP:LPARAM):LRESULT;stdcall;
var Pos:PWindowPos;
begin
 Result:=CallWindowProcW(StageOriginalProc,Wnd,Msg,WP,LP);
 if Msg=WM_WINDOWPOSCHANGING then begin
  Pos:=PWindowPos(LP);Pos^.x:=10000;Pos^.y:=10000;Pos^.flags:=Pos^.flags and not SWP_NOMOVE;Inc(StageHooksSeen);
 end;
 if Msg=WM_NCDESTROY then begin StageWindow:=0;StageOriginalProc:=nil;end;
end;
function OffscreenStageMessages(Code:Integer;WP:WPARAM;LP:LPARAM):LRESULT;stdcall;
var Msg:PCWPSTRUCT;Win:TWinControl;
begin
 if Code>=0 then begin
  Msg:=PCWPSTRUCT(LP);Win:=FindControl(Msg^.hwnd);
  if(Win<>nil)and(Win.Name='ClockLayoutStage')and(StageWindow=0)then begin
   StageWindow:=Msg^.hwnd;StageOriginalProc:=WNDPROC(SetWindowLongPtrW(StageWindow,GWLP_WNDPROC,PtrInt(@OffscreenStageProc)));
   SetWindowLongPtrW(StageWindow,GWL_EXSTYLE,GetWindowLongPtrW(StageWindow,GWL_EXSTYLE)or WS_EX_NOACTIVATE);
  end;
 end;
 Result:=CallNextHookEx(MessageHook,Code,WP,LP);
end;
function NoStageActivation(Code:Integer;WP:WPARAM;LP:LPARAM):LRESULT;stdcall;
var Win:TWinControl;
begin
 if Code=HCBT_ACTIVATE then begin Win:=FindControl(HWND(WP));if(Win<>nil)and(Win.Name='ClockLayoutStage')then Exit(1);end;
 Result:=CallNextHookEx(ActivationHook,Code,WP,LP);
end;
constructor TStageDriver.Create;
begin inherited Create;FTimer:=TTimer.Create(nil);FTimer.Enabled:=False;FTimer.Interval:=20;FTimer.OnTimer:=@Tick;end;
destructor TStageDriver.Destroy;begin FTimer.Free;inherited;end;
procedure TStageDriver.Run(Action:Integer);
var Bounds:TRect;Window:HWND;
begin
 FAction:=Action;FError:='';FRan:=False;FOriginalX:=C.X;FOriginalY:=C.Y;FOriginalMonitor:=C.Monitor;FOriginalScale:=C.Scale;
 FOriginalWidth:=0;FOriginalHeight:=0;Window:=M.WindowFor(C);
 if Window<>0 then begin GetWindowRect(Window,Bounds);FOriginalWidth:=Bounds.Right-Bounds.Left;FOriginalHeight:=Bounds.Bottom-Bounds.Top;end;
 FTimer.Enabled:=True;try M.Adjust(C);finally FTimer.Enabled:=False;end;
 if FError<>''then raise Exception.Create(FError);Check(FRan,'Manager.Adjust opens the actual fullscreen layout stage');
 Check((TimerClock.AccumulatedMS=FLiveAccumulated)and(TimerClock.StartedAt=FLiveStarted)and(TimerClock.Running=FLiveRunning),'stage result preserves all timer runtime fields changed after its snapshot');
 if Action=1 then begin
  Check(C.Scale=FConfirmedScale,'Save commits the scale produced by the actual stage corner drag');
  CheckSavedScale(FConfirmedScale,'Save persists the resized scale in config.json');
  Window:=M.WindowFor(C);Check(Window<>0,'saved resized clock has an actual desktop HWND');GetWindowRect(Window,Bounds);
  Check(((Bounds.Right-Bounds.Left)=FConfirmedWidth)and((Bounds.Bottom-Bounds.Top)=FConfirmedHeight),'saved desktop HWND width and height match the resized fullscreen preview');
 end else begin
  Check(C.Scale=FOriginalScale,'Cancel or close discards the staged scale change');
  CheckSavedScale(FOriginalScale,'Cancel or close preserves the persisted scale');
  if FOriginalWidth>0 then begin
   GetWindowRect(M.WindowFor(C),Bounds);
   Check(((Bounds.Right-Bounds.Left)=FOriginalWidth)and((Bounds.Bottom-Bounds.Top)=FOriginalHeight),'Cancel or close leaves the existing desktop HWND dimensions unchanged');
  end;
 end;
end;
procedure TStageDriver.Tick(Sender:TObject);
var I,X,Y:Integer;F:TClockLayoutStage;Draft:TClockInstance;Bounds,LiveBounds:TRect;Button:TButton;Canvas:TPaintBox;
begin
 F:=nil;for I:=0 to Screen.FormCount-1 do if(Screen.Forms[I].Name='ClockLayoutStage')and Screen.Forms[I].Visible then F:=TClockLayoutStage(Screen.Forms[I]);
 if F=nil then Exit;FTimer.Enabled:=False;
 try
  GetWindowRect(F.Handle,Bounds);Check((Bounds.Left>=9000)and(Bounds.Top>=9000),'actual fullscreen stage remains offscreen during automated tests ('+IntToStr(Bounds.Left)+','+IntToStr(Bounds.Top)+', hooks '+IntToStr(StageHooksSeen)+')');
  Check(TestApplicationWindowIsolated,'application proxy remains taskbar-isolated while the actual stage modal is shown');
  Check((C.X=FOriginalX)and(C.Y=FOriginalY)and(C.Monitor=FOriginalMonitor),'opening stage leaves the live embedded model unchanged');
  Check(C.Locked and C.ClickThrough,'stage never temporarily changes saved lock or click-through preferences');
  Draft:=F.Session.Find(C.ID);Check((Draft<>nil)and(Draft<>C),'fullscreen editing uses a separate instance draft');
  if FAction=1 then begin
   if Screen.MonitorCount>1 then F.SelectMonitor(1);
  end;
  Canvas:=TPaintBox(F.FindComponent('ClockLayoutCanvas'));Check(Canvas<>nil,'fullscreen stage exposes the real native drawing surface');
  Bounds:=F.WidgetRect(Draft);X:=Bounds.Left+20;Y:=Bounds.Top+20;
  // Send native mouse messages through the real form / graphic-control router.
  SendMessageW(F.Handle,WM_LBUTTONDOWN,MK_LBUTTON,MousePoint(Canvas.Left+X,Canvas.Top+Y));
  SendMessageW(F.Handle,WM_MOUSEMOVE,MK_LBUTTON,MousePoint(Canvas.Left+X+73,Canvas.Top+Y+49));
  SendMessageW(F.Handle,WM_LBUTTONUP,0,MousePoint(Canvas.Left+X+73,Canvas.Top+Y+49));
  Check((Draft.X<>FOriginalX)or(Draft.Y<>FOriginalY),'native stage drag updates draft coordinates');
  Check((C.X=FOriginalX)and(C.Y=FOriginalY)and(C.Monitor=FOriginalMonitor),'stage mouse release does not move the live desktop widget');
  // Resize through the real southeast corner handle, then leave the edit
  // pending until the same actual Save / Cancel / close path used below.
  Bounds:=F.WidgetRect(Draft);X:=Bounds.Right;Y:=Bounds.Bottom;
  SendMessageW(F.Handle,WM_LBUTTONDOWN,MK_LBUTTON,MousePoint(Canvas.Left+X,Canvas.Top+Y));
  SendMessageW(F.Handle,WM_MOUSEMOVE,MK_LBUTTON,MousePoint(Canvas.Left+X+(Bounds.Right-Bounds.Left)div 4,Canvas.Top+Y+(Bounds.Bottom-Bounds.Top)div 4));
  SendMessageW(F.Handle,WM_LBUTTONUP,0,MousePoint(Canvas.Left+X+(Bounds.Right-Bounds.Left)div 4,Canvas.Top+Y+(Bounds.Bottom-Bounds.Top)div 4));
  Check(Draft.Scale>FOriginalScale,'native southeast-corner drag enlarges only the draft scale');
  Check(C.Scale=FOriginalScale,'releasing the resize handle leaves the live scale unchanged before Save');
  Bounds:=F.WidgetRect(Draft);FConfirmedScale:=Draft.Scale;FConfirmedWidth:=Bounds.Right-Bounds.Left;FConfirmedHeight:=Bounds.Bottom-Bounds.Top;
  if C.Enabled then begin GetWindowRect(M.WindowFor(C),LiveBounds);Check((LiveBounds.Left=FOriginalX)and(LiveBounds.Top=FOriginalY),'native desktop child stays at its saved position while editing');end
  else Check(M.WindowFor(C)=0,'disabled instance remains absent from the desktop while editing');
  if C.Enabled then Check(((LiveBounds.Right-LiveBounds.Left)=FOriginalWidth)and((LiveBounds.Bottom-LiveBounds.Top)=FOriginalHeight),'pending resize leaves the actual embedded HWND width and height untouched');
  FLiveAccumulated:=TimerClock.AccumulatedMS+111;FLiveStarted:=GetTickCount64;FLiveRunning:=not TimerClock.Running;
  TimerClock.AccumulatedMS:=FLiveAccumulated;TimerClock.StartedAt:=FLiveStarted;TimerClock.Running:=FLiveRunning;M.Save;
  CheckSaved(FOriginalX,FOriginalY,'independent runtime save during editing cannot persist draft coordinates');
  CheckSavedScale(FOriginalScale,'independent runtime save cannot persist an unconfirmed resized scale');
  if FAction=2 then SendMessageW(F.Handle,WM_CLOSE,0,0)
  else begin
   if FAction=1 then Button:=TButton(F.FindComponent('ClockLayoutSave'))else Button:=TButton(F.FindComponent('ClockLayoutCancel'));
   Check(Button<>nil,'fullscreen stage has an actual save or cancel button');SendMessageW(Button.Handle,BM_CLICK,0,0);
  end;
  FRan:=True;
 except on E:Exception do begin FError:=E.Message;F.ModalResult:=mrCancel;end;end;
end;
begin
 Application.Initialize;HideTestApplicationWindow;M:=nil;Host:=0;Icons:=0;ClassAtom:=0;Disk:=nil;StageDriver:=nil;MessageHook:=0;ActivationHook:=0;Previous:=SysUtils.GetEnvironmentVariable('LOCALAPPDATA');CreateGUID(G);Base:=ExpandFileName('lib\tests\widget-drag-'+GUIDToString(G));SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(Base)));
 try
 try
  FillChar(WC,SizeOf(WC),0);WC.hInstance:=HInstance;WC.lpfnWndProc:=@DefWindowProcW;WC.lpszClassName:='SHELLDLL_DefView';ClassAtom:=RegisterClassW(WC);Check(ClassAtom<>0,'isolated icon-view class is registered in the test process');
  Host:=CreateWindowExW(WS_EX_TOOLWINDOW or WS_EX_NOACTIVATE,'STATIC','Offscreen desktop input fixture',WS_POPUP,10000,10000,1000,700,0,0,HInstance,nil);Check(Host<>0,'screen-off desktop container is created');ShowWindow(Host,SW_SHOWNOACTIVATE);
  Icons:=CreateWindowExW(0,PWideChar(PtrUInt(ClassAtom)),'Covering icon view',WS_CHILD or WS_VISIBLE,0,0,1000,700,Host,0,HInstance,nil);Check(Icons<>0,'full-client icon view covers the synthetic desktop');
  M:=TWidgetManager.Create(Host);C:=M.Collection.Add(24);C.Enabled:=True;C.X:=10100;C.Y:=10100;C.Locked:=False;C.ClickThrough:=False;M.Refresh;W:=M.WindowFor(C);
  Check((W<>0)and(M.ErrorText=''),'real DirectComposition widget initializes on the offscreen host');
  Check(GetParent(W)=Host,'widget stays embedded as a native child of its desktop container');
  Check((GetWindowLongPtrW(W,GWL_STYLE)and WS_CHILD)<>0,'free-drag widget remains a child window');
  Check((GetWindowLongPtrW(W,GWL_EXSTYLE)and(WS_EX_APPWINDOW or WS_EX_TOPMOST))=0,'free-drag widget has no taskbar entry and is not topmost');
  Check((GetWindowLongPtrW(W,GWL_EXSTYLE)and WS_EX_NOACTIVATE)<>0,'free-drag widget cannot activate above applications');
  Check(SendMessageW(W,WM_MOUSEACTIVATE,0,0)=MA_NOACTIVATE,'native mouse activation returns MA_NOACTIVATE');
  Check(HitCenter=W,'OS child hit testing reaches the interactive widget above the covering icon view');
  Check(SendMessageW(W,WM_NCHITTEST,0,MousePoint(10160,10150))=HTCLIENT,'native hit test accepts ordinary direct dragging');
  D:=M.Collection.Add(24);D.X:=10500;D.Y:=10100;D.Enabled:=True;D.Locked:=True;M.Refresh;
  DragTo(10205,10145);Check((C.X=10205)and(C.Y=10145),'native window messages move an unlocked widget without adjustment mode');GetWindowRect(W,R);Check((R.Left=C.X)and(R.Top=C.Y),'native child position matches screen coordinates after dragging');
  CheckSaved(10205,10145,'mouse release persists the dragged instance coordinates in config.json');
  Check((D.X=10500)and(D.Y=10100),'dragging one same-style instance leaves the other instance in place');
  Check(GetCapture<>W,'mouse release clears native capture');
  C.Locked:=True;M.Refresh;BeforeX:=C.X;BeforeY:=C.Y;DragTo(BeforeX+90,BeforeY+60);Check((C.X=BeforeX)and(C.Y=BeforeY),'position lock rejects native drag messages');Check(GetCapture<>W,'locked instance does not retain mouse capture');
  C.Locked:=False;C.ClickThrough:=True;M.Refresh;Check((GetWindowLongPtrW(W,GWL_EXSTYLE)and WS_EX_TRANSPARENT)<>0,'click-through enables the actual transparent window style');
  Check(HitCenter=Icons,'click-through sends OS child hit testing back to desktop selection');Check(SendMessageW(W,WM_NCHITTEST,0,MousePoint(C.X+60,C.Y+50))=HTTRANSPARENT,'click-through native hit test is transparent');
  BeforeX:=C.X;BeforeY:=C.Y;DragTo(BeforeX+70,BeforeY+40);Check((C.X=BeforeX)and(C.Y=BeforeY),'click-through rejects even directly delivered drag messages');
  C.ClickThrough:=False;M.Refresh;Check(HitCenter=W,'turning off click-through restores actual widget hit routing');
  DragTo(-760,-140);Check((C.X=-760)and(C.Y=-140),'signed mouse coordinates preserve negative virtual-screen positions');CheckSaved(-760,-140,'negative coordinates persist without unsigned wrapping');
  if Screen.MonitorCount>1 then begin R:=Screen.Monitors[1].WorkareaRect;DragTo(R.Left+30,R.Top+30);Check(C.Monitor=1,'dragging to another physical monitor updates the saved monitor index');CheckSaved(C.X,C.Y,'cross-monitor destination is persisted');end;
  C.X:=10100;C.Y:=10100;M.Refresh;SendMessageW(W,WM_LBUTTONDOWN,MK_LBUTTON,MousePoint(60,50));SendMessageW(W,WM_MOUSEMOVE,MK_LBUTTON,MousePoint(-190,80));BeforeX:=C.X;BeforeY:=C.Y;SendMessageW(W,$02E0,MousePoint(144,144),0);Check((C.X=BeforeX)and(C.Y=BeforeY),'DPI change during capture cannot snap the widget back to the old monitor');SendMessageW(W,WM_LBUTTONUP,0,MousePoint(60,50));CheckSaved(BeforeX,BeforeY,'drag interrupted by a DPI notification still persists its final position');
  // Fullscreen position editing is transactional and is separate from free dragging.
  TimerClock:=M.Collection.Add(14);TimerClock.Enabled:=False;TimerClock.AccumulatedMS:=12345;TimerClock.Running:=False;
  R:=Screen.Monitors[0].WorkareaRect;C.X:=R.Left+210;C.Y:=R.Top+190;C.Monitor:=0;C.Locked:=True;C.ClickThrough:=True;D.Enabled:=False;M.Refresh;M.Save;
  MessageHook:=SetWindowsHookExW(WH_CALLWNDPROC,@OffscreenStageMessages,0,GetCurrentThreadID);ActivationHook:=SetWindowsHookExW(WH_CBT,@NoStageActivation,0,GetCurrentThreadID);
  Check((MessageHook<>0)and(ActivationHook<>0),'thread-local fixture hooks isolate the fullscreen modal from the user desktop');StageDriver:=TStageDriver.Create;
  BeforeX:=C.X;BeforeY:=C.Y;StageDriver.Run(0);Check((C.X=BeforeX)and(C.Y=BeforeY),'Cancel discards the staged drag');CheckSaved(BeforeX,BeforeY,'Cancel leaves the persisted desktop layout unchanged');
  Check(TimerClock.Running and(TimerClock.AccumulatedMS=12456),'Cancel preserves timer runtime changed while the stage was open');
  StageDriver.Run(1);W:=M.WindowFor(C);Check((C.X<>BeforeX)or(C.Y<>BeforeY),'Save commits staged position changes into the live collection');CheckSaved(C.X,C.Y,'Save persists the confirmed position in config.json');
  GetWindowRect(W,R);Check((R.Left=C.X)and(R.Top=C.Y),'Save refreshes the actual embedded child to its confirmed coordinates');
  Check((GetParent(W)=Host)and((GetWindowLongPtrW(W,GWL_STYLE)and WS_CHILD)<>0),'confirmed clock remains embedded instead of a top-level overlay');
  Check(C.Locked and C.ClickThrough and not TimerClock.Running and(TimerClock.AccumulatedMS=12567),'Save preserves independent lock, click-through and live timer runtime');
  if Screen.MonitorCount>1 then Check(C.Monitor=1,'selected target monitor is committed only after Save');
  BeforeX:=C.X;BeforeY:=C.Y;StageDriver.Run(2);Check((C.X=BeforeX)and(C.Y=BeforeY),'closing the fullscreen editor discards its draft');CheckSaved(BeforeX,BeforeY,'closing the fullscreen editor leaves disk unchanged');
  C.Enabled:=False;M.Refresh;M.Save;BeforeX:=StageHooksSeen;M.Adjust(C);Check(not C.Enabled and(M.WindowFor(C)=0)and(StageHooksSeen=BeforeX),'no-enabled layout adjustment cannot display or enable disabled clocks');
  C.Enabled:=True;M.Refresh;M.Save;Check(M.WindowFor(C)<>0,'explicitly enabling outside adjustment restores the desktop instance');
  Check(StageHooksSeen>0,'offscreen isolation intercepts actual native positioning messages');
  C.X:=10100;C.Y:=10100;C.Locked:=False;C.ClickThrough:=False;M.Refresh;W:=M.WindowFor(C);DragTo(10210,10170);CheckSaved(10210,10170,'ordinary free drag still saves on mouse release after stage sessions');
  D.Enabled:=True;M.Refresh;RemovedID:=D.ID;RemovedWindow:=M.WindowFor(D);M.Configure(D);M.DeleteInstance(D);
  Check((M.Selected=nil)and not IsWindow(RemovedWindow),'direct desktop deletion clears selection and destroys the actual native window');
  Disk:=TClockCollection.Create;try Check(FindSaved(RemovedID)=nil,'direct desktop deletion removes the saved instance instead of hiding it');finally FreeAndNil(Disk);end;
  Check(IsWindow(M.WindowFor(C)),'deleting one instance preserves the other actual widget window');
  E:=M.Collection.Add(0);E.Enabled:=True;E.X:=10400;E.Y:=10100;M.Refresh;RemovedID:=E.ID;RemovedWindow:=M.WindowFor(E);M.Configure(E);
  Layout:=TClockLayoutSession.Create(M.Collection);try Layout.Remove(Layout.Find(RemovedID));Layout.Commit;finally Layout.Free;end;
  Check(IsWindow(RemovedWindow),'stage commit exercises the real deferred native-window cleanup path');
  SendMessageW(RemovedWindow,WM_NCHITTEST,0,0);M.Save;M.Refresh;
  Check((M.Selected=nil)and not IsWindow(RemovedWindow),'stage deletion safely clears stale selected-model and native-window references');
  Disk:=TClockCollection.Create;try Check(FindSaved(RemovedID)=nil,'stage deletion remains absent after persisted reload');finally FreeAndNil(Disk);end;
  GetWindowRect(Host,HR);Check((HR.Left=10000)and(HR.Top=10000),'all native message verification stays inside an offscreen test host');
  WriteLn('PASS ',Checks,' native desktop widget drag checks (',Screen.MonitorCount,' physical monitor(s))');
 finally
  StageDriver.Free;if ActivationHook<>0 then UnhookWindowsHookEx(ActivationHook);if MessageHook<>0 then UnhookWindowsHookEx(MessageHook);
  Disk.Free;M.Free;if Icons<>0 then DestroyWindow(Icons);if Host<>0 then DestroyWindow(Host);if ClassAtom<>0 then UnregisterClassW(PWideChar(PtrUInt(ClassAtom)),HInstance);
  if Previous=''then SetEnvironmentVariableW('LOCALAPPDATA',nil)else SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(Previous)));
 end;
 except on E:Exception do begin WriteLn(StdErr,'FAIL ',E.ClassName,': ',E.Message);DumpExceptionBackTrace(StdErr);Halt(1);end;end;
end.
