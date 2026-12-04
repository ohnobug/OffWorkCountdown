program RecordingFrameMoveTests;
{$mode objfpc}{$H+}{$codepage utf8}
{$R ../app.res}
uses Interfaces,Forms,Classes,SysUtils,Types,Windows,Controls,Menus,fpjson,
 RegionPicker,RecordOverlay,V16Storage,TestWindowIsolation,DesktopServices;
type
 TFrame=class(TRegionPicker)
 public PointerAt:TPoint;Area:TRect;Captured:Boolean;
 protected function PointerPosition:TPoint;override;function DesktopArea:TRect;override;
  procedure CapturePointer(Value:Boolean);override;
 end;
 TOverlay=class(TRecordOverlay)
 protected procedure CapturePointer(Value:Boolean);override;
 end;
 TDriver=class
 public Starts,Moves,Stops:Integer;Last:TRect;
  procedure Started(Sender:TObject;const Bounds:TRect);procedure Moved(Sender:TObject;const Bounds:TRect);
  procedure Action(Sender:TObject;Command:TRegionCommand);
 end;
var Frame,Live:TFrame;Overlay:TOverlay;Driver:TDriver;Count:Integer;O:TJSONObject;
 Base,OldProfile:string;Before,Native:TRect;Key:Word;Pixel:DWORD;
function TFrame.PointerPosition:TPoint;begin Result:=PointerAt;end;
function TFrame.DesktopArea:TRect;begin if Area.Right>Area.Left then Result:=Area else Result:=inherited DesktopArea;end;
procedure TFrame.CapturePointer(Value:Boolean);begin Captured:=Value;end;
procedure TOverlay.CapturePointer(Value:Boolean);begin end;
procedure TDriver.Started(Sender:TObject;const Bounds:TRect);begin Inc(Starts);Last:=Bounds;end;
procedure TDriver.Moved(Sender:TObject;const Bounds:TRect);begin Inc(Moves);Last:=Bounds;end;
procedure TDriver.Action(Sender:TObject;Command:TRegionCommand);begin if Command=rcStop then Inc(Stops);end;
procedure Check(OK:Boolean;const S:string);begin Inc(Count);if not OK then raise Exception.Create('FAIL '+S);WriteLn('PASS ',S);end;
procedure Drag(P:TFrame;const Delta:TPoint);
begin
 P.PointerAt:=Types.Point(0,0);P.Toolbar.OnMouseDown(P.Toolbar,mbLeft,[],10,10);
 P.PointerAt:=Delta;P.OnMouseMove(P,[ssLeft],0,0);P.OnMouseUp(P,mbLeft,[],0,0);
end;
function FindItem(Root:TMenuItem;Tag:Integer):TMenuItem;
var I:Integer;
begin Result:=nil;for I:=0 to Root.Count-1 do begin if Root[I].Tag=Tag then Exit(Root[I]);Result:=FindItem(Root[I],Tag);if Result<>nil then Exit;end;end;
begin
 try
  Application.Initialize;OldProfile:=SysUtils.GetEnvironmentVariable('LOCALAPPDATA');
  Base:=ExpandFileName('lib\recording-origin-fix\frame-'+IntToStr(GetCurrentProcessId));ForceDirectories(Base);SetEnvironmentVariable('LOCALAPPDATA',PChar(Base));
  InitializeTestDesktopServices;HideTestApplicationWindow;Driver:=TDriver.Create;Frame:=nil;Live:=nil;Overlay:=nil;
  try
   Frame:=TFrame.CreatePicker(Types.Rect(100,100,420,280),'开始录屏',True);Frame.Area:=Types.Rect(-1920,-1080,1920,1080);
   Frame.OnStart:=@Driver.Started;Frame.OnRegionMoved:=@Driver.Moved;Frame.OnAction:=@Driver.Action;Frame.Start;Frame.UpdateSession('录制中','暂停',True,True);
   HideTestApplicationWindow;Check(Frame.Active and(Driver.Starts=1),'fixture starts one recording session without showing a window');
   Drag(Frame,Types.Point(-500,50));Check((Frame.Region.Left=-400)and(Frame.Region.Top=150),'active toolbar drag uses signed screen coordinates across primary origin');
   Check((Frame.Region.Right-Frame.Region.Left=320)and(Frame.Region.Bottom-Frame.Region.Top=180),'active drag preserves capture dimensions');
   Check((Driver.Moves=1)and EqualRect(Driver.Last,Frame.Region),'drag dispatches the updated region once without restarting');
   Check(not Frame.Captured,'mouse-up releases only the fixture pointer capture');Before:=Frame.Region;
   Frame.OnMouseDown(Frame,mbLeft,[],0,0);Frame.PointerAt:=Types.Point(500,500);Frame.OnMouseMove(Frame,[ssLeft],0,0);Frame.OnMouseUp(Frame,mbLeft,[],0,0);
   Check(EqualRect(Frame.Region,Before),'active outline edges cannot resize or move capture');
   Frame.SetRegion(Types.Rect(-300,100,500,600));Check(EqualRect(Frame.Region,Before),'active programmatic resizing is rejected');
   Frame.PopupMenu.OnPopup(Frame.PopupMenu);Check(not FindItem(Frame.PopupMenu.Items,110).Enabled and not FindItem(Frame.PopupMenu.Items,404).Enabled,'active presets and resize commands stay disabled');
   Frame.UpdateSession('已暂停','继续',True,True);Drag(Frame,Types.Point(80,-50));
   Check((Frame.Region.Left=-320)and(Frame.Region.Top=100)and(Frame.Region.Right-Frame.Region.Left=320),'paused recording can move with fixed dimensions');
   Check((Driver.Starts=1)and(Driver.Stops=0),'active and paused movement never invokes start or stop');
   Frame.PointerAt:=Types.Point(0,0);Frame.Toolbar.OnMouseDown(Frame.Toolbar,mbLeft,[],10,10);Frame.PointerAt:=Types.Point(10,10);Frame.OnMouseMove(Frame,[ssLeft],0,0);
   Before:=Frame.Region;Frame.InputSuspended:=True;Check(not Frame.Captured,'F1 capture suspension cancels an in-progress frame drag');
   Frame.PointerAt:=Types.Point(800,800);Frame.OnMouseMove(Frame,[ssLeft],0,0);Key:=VK_ESCAPE;Frame.OnKeyDown(Frame,Key,[]);
   Check(EqualRect(Frame.Region,Before)and Frame.Active and(Key=0)and(Driver.Stops=0),'screenshot input and Escape do not steal origin or stop recording');
   Frame.InputSuspended:=False;Check(Frame.Active,'resuming frame input retains the recording state');
   O:=LoadState('recording-frame');try Check((O.Get('left',0)=Before.Left)and(O.Get('top',0)=Before.Top)and(O.Get('width',0)=320)and(O.Get('height',0)=180),'last recorded ROI is saved at discrete drag completion/suspension');finally O.Free;end;
   Frame.Perform($02E0,192 or(192 shl 16),0);GetWindowRect(Frame.Toolbar.Handle,Native);
   Check(EqualRect(Native,Frame.Toolbar.BoundsRect)and EqualRect(Frame.Region,Before),'DPI changes synchronize native toolbar without changing capture geometry');
   Live:=TFrame.CreatePicker(Types.Rect(100,100,420,280),'开始推流',True);Live.UpdateSession('直播中','',True,True);Before:=Live.Region;Drag(Live,Types.Point(40,40));
   Check(EqualRect(Live.Region,Before),'recording-only movement does not silently change a live publisher region');
   Overlay:=TOverlay.CreateOverlay;Overlay.Place(Frame.Region,Frame.Toolbar.Top);Overlay.OnMouseDown(Overlay,mbLeft,[],20,20);Overlay.OnMouseMove(Overlay,[ssLeft],80,20);Overlay.OnMouseUp(Overlay,mbLeft,[],80,20);Pixel:=Overlay.PixelAt(40,20);
   Check((Pixel shr 24)>0,'hidden annotation fixture creates actual alpha pixels');Before:=Frame.Region;Types.OffsetRect(Before,50,60);Overlay.Place(Before,Frame.Toolbar.Top);
   Check((Overlay.Left=Before.Left)and(Overlay.Top=Before.Top)and(Overlay.PixelAt(40,20)=Pixel),'same-size overlay movement keeps annotations relative to the capture region');
   HideTestApplicationWindow;
   Check(not Frame.Visible and not IsWindowVisible(Frame.Handle)and not IsWindowVisible(Frame.Toolbar.Handle)and not IsWindowVisible(Frame.ResizeGrip.Handle),'frame fixture never displays a desktop window');
   Check(not Overlay.Visible and not Overlay.Tools.Visible and not IsWindowVisible(Application.Handle),'overlay and application proxy stay hidden');
   WriteLn('PASS ',Count,' hidden recording-frame movement checks');
  finally Overlay.Free;Live.Free;Frame.Free;Driver.Free;StopServices;SetEnvironmentVariable('LOCALAPPDATA',PChar(OldProfile));end;
 except on E:Exception do begin WriteLn(E.ClassName+': '+E.Message);Halt(1);end;end;
end.
