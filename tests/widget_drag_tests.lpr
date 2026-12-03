program WidgetDragTests;
{$mode objfpc}{$H+}{$codepage utf8}
{$R ../app.res}
uses Interfaces,Forms,SysUtils,Classes,Types,Windows,MultiMon,WidgetModel,WidgetManager,DesktopHost,AppConfig;
var Host,Icons,W:HWND;WC:TWNDCLASSW;ClassAtom:Windows.ATOM;M:TWidgetManager;C,D:TClockInstance;Disk:TClockCollection;
    Base,Previous:string;G:TGUID;R,HR:TRect;P:TPoint;Checks,I,BeforeX,BeforeY:Integer;Saved:TClockInstance;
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
begin
 Application.Initialize;M:=nil;Host:=0;Icons:=0;ClassAtom:=0;Disk:=nil;Previous:=SysUtils.GetEnvironmentVariable('LOCALAPPDATA');CreateGUID(G);Base:=ExpandFileName('lib\tests\widget-drag-'+GUIDToString(G));SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(Base)));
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
  C.X:=10100;C.Y:=10100;C.Locked:=True;C.ClickThrough:=True;M.Refresh;M.Adjust(C);Check(HitCenter=W,'explicit position adjustment temporarily restores interactive hit routing');DragTo(10175,10140);
  Check((C.X=10175)and(C.Y=10140)and C.Locked and C.ClickThrough,'explicit adjustment preserves independent lock and transparency preferences');Check(HitCenter=Icons,'finishing adjustment restores desktop click-through routing');
  GetWindowRect(Host,HR);Check((HR.Left=10000)and(HR.Top=10000),'all native message verification stays inside an offscreen test host');
  WriteLn('PASS ',Checks,' native desktop widget drag checks (',Screen.MonitorCount,' physical monitor(s))');
 finally
  Disk.Free;M.Free;if Icons<>0 then DestroyWindow(Icons);if Host<>0 then DestroyWindow(Host);if ClassAtom<>0 then UnregisterClassW(PWideChar(PtrUInt(ClassAtom)),HInstance);
  if Previous=''then SetEnvironmentVariableW('LOCALAPPDATA',nil)else SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(Previous)));
 end;
end.
