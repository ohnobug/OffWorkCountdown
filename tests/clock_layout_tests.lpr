program ClockLayoutTests;
{$mode objfpc}{$H+}{$codepage utf8}
{$R ../app.res}
uses Interfaces,Forms,Classes,SysUtils,Types,Windows,Graphics,Controls,StdCtrls,ExtCtrls,
  WidgetModel,ClockLayoutSession,V16DesktopPreview,DesktopWallpaperImage,ActionShortcuts,ConfigStore,V16Style;
type
  TStageAccess=class(TClockLayoutStage)
    procedure SendKey(var K:Word;S:TShiftState);
  end;
var C:TClockCollection;A,B:TClockInstance;S:TClockLayoutSession;Stage:TStageAccess;
  M0,M1:TClockLayoutMonitor;R,Q:TRect;P:TPoint;I,Checks,DX,DY,OldScale:Integer;Key:Word;Draft:TClockInstance;
  Path,Previous,Before:string;Wall:TPaintBox;Combo:TComboBox;Enable:TCheckBox;Save,Cancel:TButton;
  Keys:TActionShortcuts;Pic:TDesktopWallpaperImage;Bitmap:TBitmap;PNG:TPortableNetworkGraphic;
procedure Check(OK:Boolean;const Msg:string);
begin Inc(Checks);if not OK then raise Exception.Create(Msg);WriteLn('PASS ',Msg);end;
procedure TStageAccess.SendKey(var K:Word;S:TShiftState);begin KeyDown(K,S);end;
function LayoutString(M:TClockInstance):string;
begin Result:=IntToStr(M.X)+','+IntToStr(M.Y)+','+IntToStr(M.Monitor)+','+BoolToStr(M.Enabled);end;
begin
  Application.Initialize;Previous:=SysUtils.GetEnvironmentVariable('LOCALAPPDATA');Path:=ExpandFileName('lib\clock-layout-stage\profile-'+IntToStr(GetCurrentProcessId));ForceDirectories(Path);
  SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(Path)));C:=nil;S:=nil;Stage:=nil;Pic:=nil;Bitmap:=nil;
  try
    try
      C:=TClockCollection.Create;while C.Count>0 do C.Remove(C.Item(0));A:=C.Add(33);B:=C.Add(14);
      A.X:=90;A.Y:=180;A.Monitor:=0;A.Locked:=True;A.ClickThrough:=True;A.Enabled:=False;
      B.X:=260;B.Y:=180;B.Enabled:=True;B.AccumulatedMS:=93000;B.Running:=False;
      Before:=LayoutString(A);S:=TClockLayoutSession.Create(C);
      Check((S.Count=2)and(S.Item(0)<>A)and(S.Item(0).ID=A.ID),'layout session deep clones instances');
      S.Item(0).X:=222;S.Item(0).Y:=333;S.Item(0).Enabled:=True;
      Check(LayoutString(A)=Before,'drag and enable are draft-only');S.Free;S:=nil;
      Check(LayoutString(A)=Before,'discarding layout leaves original unchanged');
      S:=TClockLayoutSession.Create(C);S.Item(0).X:=-900;S.Item(0).Y:=450;S.Item(0).Monitor:=1;S.Item(0).Enabled:=True;
      // Simulate formal model changes while the modal editor is open.
      B.X:=777;B.Y:=888;B.Name:='运行中新名称';B.ToggleTimer;A.Locked:=True;A.ClickThrough:=True;A.Scale:=180;
      S.Commit;
      Check((A.X=-900)and(A.Y=450)and(A.Monitor=1)and A.Enabled,'Save merges moved layout and explicit enabling');
      Check(A.Locked and A.ClickThrough and(A.Scale=180),'Save preserves locking, click-through and independent appearance');
      Check((B.X=777)and(B.Y=888)and(B.Name='运行中新名称'),'untouched instance retains concurrent changes');
      Check(B.Running and(B.Elapsed>=93000),'Save preserves current formal timer runtime');B.ToggleTimer;
      S.Free;S:=nil;
      S:=TClockLayoutSession.Create(C);S.Item(1).X:=1234;C.Remove(B);S.Commit;
      Check(C.Count=1,'layout commit never recreates an externally removed instance');S.Free;S:=nil;
      M0.Bounds:=Types.Rect(-1920,0,0,1080);M0.WorkArea:=Types.Rect(-1920,0,0,1040);M0.DPI:=96;
      M1.Bounds:=Types.Rect(0,-300,2560,1140);M1.WorkArea:=Types.Rect(0,-300,2560,1100);M1.DPI:=144;
      A.X:=-1800;A.Y:=100;A.Monitor:=0;A.Scale:=100;
      R:=ClockLayoutBounds(A,M0);Check((R.Left=120)and(R.Top=100)and(R.Right-R.Left=125)and(R.Bottom-R.Top=112),'negative-coordinate monitor uses true physical widget bounds');
      R:=ClockLayoutBounds(A,M1);Check((R.Right-R.Left=188)and(R.Bottom-R.Top=168),'150 percent monitor matches desktop renderer dimensions');
      M1.DPI:=192;R:=ClockLayoutBounds(A,M1);Check((R.Right-R.Left=250)and(R.Bottom-R.Top=224),'200 percent monitor matches desktop renderer dimensions');M1.DPI:=144;
      MoveClockToLayoutMonitor(A,M0,M1,1);R:=ClockLayoutBounds(A,M1);
      Check((A.Monitor=1)and(A.X>=0)and(A.Y>=-300)and(A.X+(R.Right-R.Left)<=2560)and(A.Y+(R.Bottom-R.Top)<=1100),'switching target screen clamps correctly for negative origins and mixed DPI');
      Check(A.Locked and A.ClickThrough,'moving between displays never changes desktop interaction preferences');
      P:=ClockLayoutClamp(Types.Point(-9999,9999),125,112,M0.WorkArea);Check((P.X=-1920)and(P.Y=928),'drag clamps all work-area edges');
      P:=ClockLayoutClamp(Types.Point(200,300),3000,3000,M0.WorkArea);Check((P.X=-1920)and(P.Y=0),'oversized widgets clamp without invalid-range exceptions');
      R:=WallpaperImageRect(400,200,Types.Rect(0,0,800,600),0);Check(EqualRect(R,Types.Rect(200,200,600,400)),'wallpaper center retains source pixels');
      R:=WallpaperImageRect(400,200,Types.Rect(0,0,800,600),2);Check(EqualRect(R,Types.Rect(0,0,800,600)),'wallpaper stretch fills exact monitor');
      R:=WallpaperImageRect(400,200,Types.Rect(0,0,800,600),3);Check(EqualRect(R,Types.Rect(0,100,800,500)),'wallpaper fit preserves aspect and letterbox');
      R:=WallpaperImageRect(400,200,Types.Rect(0,0,800,600),4);Check(EqualRect(R,Types.Rect(-200,0,1000,600)),'wallpaper fill preserves aspect and crops');
      R:=WallpaperImageRect(400,200,Types.Rect(-1920,-300,2560,1440),5);Check((R.Left=-1920)and(R.Right=2560)and(R.Bottom-R.Top=2240),'span computes one image across the virtual desktop');
      Pic:=TDesktopWallpaperImage.Create;Pic.Load(Screen.PrimaryMonitor.BoundsRect);Bitmap:=TBitmap.Create;Bitmap.SetSize(320,200);Pic.Paint(Bitmap.Canvas,Types.Rect(0,0,320,200),Types.Rect(0,0,320,200));
      Check((Pic.Position>=0)and(Pic.Position<=5),'system wallpaper API loads actual fit mode without screen capture');
      WriteLn('INFO source wallpaper ',Pic.Picture.Width,'x',Pic.Picture.Height,' mode=',Pic.Position);
      Check((Pic.Picture.Graphic=nil)or(not Pic.Picture.Graphic.Empty),'wallpaper file decoder or solid background is usable');
      Pic.Free;Pic:=nil;Bitmap.Free;Bitmap:=nil;
      A.X:=Screen.Monitors[0].WorkareaRect.Left+90;A.Y:=Screen.Monitors[0].WorkareaRect.Top+180;A.Monitor:=0;A.Enabled:=False;Before:=LayoutString(A);
      Stage:=TStageAccess.CreateEditor(nil,C,A.ID);
      Check((Stage.SelectedClock=nil)and not Stage.Session.Find(A.ID).Enabled,'disabled selection is never made visible or enabled by layout editor');
      Check(Stage.FindComponent('ClockLayoutEnable')=nil,'layout editor cannot enable an unchecked instance');
      Stage.Session.Commit;Check(not A.Enabled and(C.Count=1),'saving empty adjustment preserves disabled instances');Stage.Free;Stage:=nil;
      A.Enabled:=True;Before:=LayoutString(A);
      B:=C.Add(0);B.Enabled:=False;B.Monitor:=0;B.X:=A.X+500;B.Y:=A.Y;
      Stage:=TStageAccess.CreateEditor(nil,C,B.ID);Stage.SetBounds(20000,20000,Stage.Width,Stage.Height);
      Check((Stage.SelectedClock<>nil)and(Stage.SelectedClock.ID=A.ID),'unchecked sidebar selection falls back to an already-enabled clock');
      R:=Stage.WidgetRect(Stage.Session.Find(B.ID));Check(Stage.ContextMenuAt(R.Left+20,R.Top+20)=nil,'disabled clock has no visible or interactive adjustment target');
      Stage.Session.Commit;Check((C.Count=2)and not B.Enabled,'saving visible clocks retains the disabled configuration');
      Stage.Free;Stage:=nil;C.Remove(B);Before:=LayoutString(A);
      Stage:=TStageAccess.CreateEditor(nil,C,A.ID);
      Wall:=TPaintBox(Stage.FindComponent('ClockLayoutCanvas'));Combo:=TComboBox(Stage.FindComponent('ClockLayoutMonitor'));
      Save:=TButton(Stage.FindComponent('ClockLayoutSave'));Cancel:=TButton(Stage.FindComponent('ClockLayoutCancel'));Enable:=TCheckBox(Stage.FindComponent('ClockLayoutEnable'));
      Check((Stage.Name='ClockLayoutStage')and(Wall<>nil)and(Combo<>nil)and(Save<>nil)and(Cancel<>nil),'native fullscreen editor exposes real controls');
      R:=Screen.Monitors[0].BoundsRect;Check(EqualRect(Stage.BoundsRect,R),'editor covers selected physical monitor bounds exactly');
      Check((Combo.Items.Count=Screen.MonitorCount)and(Pos('×',Combo.Items[0])>0),'monitor selector lists every real display with resolution');
      Check(not Save.Default and not Cancel.Cancel,'buttons do not bypass configured confirm/cancel keys');
      Check(Enable=nil,'adjustment toolbar contains only display, scale, save and cancel');
      Check(LayoutString(A)=Before,'opening fullscreen editor has no formal-model side effects');
      Stage.SetBounds(20000,20000,Stage.Width,Stage.Height); // never show over the user desktop
      Bitmap:=TBitmap.Create;try Bitmap.SetSize(Stage.Width,Stage.Height);Stage.RenderScene(Bitmap.Canvas);
        R:=Stage.WidgetRect(Stage.Session.Find(A.ID));
        Check(ColorToRGB(Bitmap.Canvas.Pixels[R.Left+12,R.Top])=ColorToRGB(V16Blue),'selected component has an actual visible resize outline in the rendered scene');
        PNG:=TPortableNetworkGraphic.Create;try PNG.Assign(Bitmap);PNG.SaveToFile('lib\clock-layout-stage\stage-preview.png');finally PNG.Free;end;
      finally FreeAndNil(Bitmap);end;
      R:=Stage.WidgetRect(Stage.Session.Find(A.ID));Wall.OnMouseDown(Wall,mbLeft,[],R.Left+10,R.Top+10);Wall.OnMouseMove(Wall,[ssLeft],R.Left+80,R.Top+60);Wall.OnMouseUp(Wall,mbLeft,[],R.Left+80,R.Top+60);
      Check((Stage.Session.Find(A.ID).X=A.X+70)and(Stage.Session.Find(A.ID).Y=A.Y+50),'actual canvas drag ignores saved Locked and ClickThrough preferences');
      Check(LayoutString(A)=Before,'actual native drag remains isolated until Save');
      for I:=0 to 7 do begin
        Draft:=Stage.Session.Find(A.ID);Draft.X:=A.X;Draft.Y:=A.Y;Draft.Scale:=A.Scale;R:=Stage.WidgetRect(Draft);
        case I of
          0:begin P:=Types.Point(R.Left,R.Top);DX:=-30;DY:=-20;end;
          1:begin P:=Types.Point(R.Right,R.Top);DX:=30;DY:=-20;end;
          2:begin P:=Types.Point(R.Right,R.Bottom);DX:=30;DY:=20;end;
          3:begin P:=Types.Point(R.Left,R.Bottom);DX:=-30;DY:=20;end;
          4:begin P:=Types.Point((R.Left+R.Right)div 2,R.Top);DX:=0;DY:=-20;end;
          5:begin P:=Types.Point(R.Right,(R.Top+R.Bottom)div 2);DX:=30;DY:=0;end;
          6:begin P:=Types.Point((R.Left+R.Right)div 2,R.Bottom);DX:=0;DY:=20;end;
          else begin P:=Types.Point(R.Left,(R.Top+R.Bottom)div 2);DX:=-30;DY:=0;end;
        end;
        Wall.OnMouseMove(Wall,[],P.X,P.Y);
        if I in[0,2]then Check(Wall.Cursor=crSizeNWSE,'corner '+IntToStr(I)+' shows diagonal resize cursor')
        else if I in[1,3]then Check(Wall.Cursor=crSizeNESW,'corner '+IntToStr(I)+' shows diagonal resize cursor')
        else if I in[4,6]then Check(Wall.Cursor=crSizeNS,'edge '+IntToStr(I)+' shows vertical resize cursor')
        else Check(Wall.Cursor=crSizeWE,'edge '+IntToStr(I)+' shows horizontal resize cursor');
        Wall.OnMouseDown(Wall,mbLeft,[],P.X,P.Y);Wall.OnMouseMove(Wall,[ssLeft],P.X+DX,P.Y+DY);Wall.OnMouseUp(Wall,mbLeft,[],P.X+DX,P.Y+DY);
        Q:=Stage.WidgetRect(Draft);
        Check((Draft.Scale>A.Scale)and(Draft.Scale<=200),'corner '+IntToStr(I)+' resizes the selected draft instead of moving it');
        case I of
          0:Check((Abs(Q.Right-R.Right)<=1)and(Abs(Q.Bottom-R.Bottom)<=1),'NW resize keeps opposite corner anchored');
          1:Check((Abs(Q.Left-R.Left)<=1)and(Abs(Q.Bottom-R.Bottom)<=1),'NE resize keeps opposite corner anchored');
          2:Check((Abs(Q.Left-R.Left)<=1)and(Abs(Q.Top-R.Top)<=1),'SE resize keeps opposite corner anchored');
          3:Check((Abs(Q.Right-R.Right)<=1)and(Abs(Q.Top-R.Top)<=1),'SW resize keeps opposite corner anchored');
          4:Check((Abs(Q.Bottom-R.Bottom)<=1)and(Abs((Q.Left+Q.Right)-(R.Left+R.Right))<=1),'N resize fixes bottom and horizontal center');
          5:Check((Abs(Q.Left-R.Left)<=1)and(Abs((Q.Top+Q.Bottom)-(R.Top+R.Bottom))<=1),'E resize fixes left and vertical center');
          6:Check((Abs(Q.Top-R.Top)<=1)and(Abs((Q.Left+Q.Right)-(R.Left+R.Right))<=1),'S resize fixes top and horizontal center');
          7:Check((Abs(Q.Right-R.Right)<=1)and(Abs((Q.Top+Q.Bottom)-(R.Top+R.Bottom))<=1),'W resize fixes right and vertical center');
        end;
        Check((LayoutString(A)=Before)and(A.Scale=100)and A.Locked and A.ClickThrough,'corner '+IntToStr(I)+' does not apply scale, placement or interaction settings early');
      end;
      OldScale:=Draft.Scale;SendMessageW(Stage.Handle,WM_MOUSEWHEEL,WPARAM(120 shl 16),0);
      Check(Draft.Scale=OldScale,'mouse wheel cannot accidentally change the selected clock scale');
      Key:=VK_ESCAPE;Stage.SendKey(Key,[]);Check((Key=0)and(Stage.ModalResult=mrCancel),'configured default cancellation is consumed locally');
      Stage.Free;Stage:=nil;Check(LayoutString(A)=Before,'closing cancelled stage leaves all original layout fields intact');
      Keys:=TActionShortcuts.Create;try Keys.SetBinding(eaConfirm,'Ctrl+Enter');Keys.SetBinding(eaCancel,'Ctrl+Q');Keys.Save;finally Keys.Free;end;
      Stage:=TStageAccess.CreateEditor(nil,C,A.ID);Stage.SetBounds(20000,20000,Stage.Width,Stage.Height);
      Key:=VK_RETURN;Stage.SendKey(Key,[]);Check((Key=0)and(Stage.ModalResult=mrNone),'remapped confirm consumes old Enter without saving');
      Key:=VK_RETURN;Stage.SendKey(Key,[ssCtrl]);Check((Key=0)and(Stage.ModalResult=mrOK),'chosen confirm binding controls stage Save');
      Stage.ModalResult:=mrNone;Key:=VK_ESCAPE;Stage.SendKey(Key,[]);Check((Key=0)and(Stage.ModalResult=mrNone),'remapped cancellation consumes old Escape without closing');
      Key:=Ord('Q');Stage.SendKey(Key,[ssCtrl]);Check((Key=0)and(Stage.ModalResult=mrCancel),'chosen cancellation binding controls stage Cancel');
      Check(LayoutString(A)=Before,'keyboard modal results cannot mutate original before transaction Commit');
      Stage.ModalResult:=mrNone;Key:=VK_DELETE;Stage.SendKey(Key,[]);
      Check((Key=0)and(Stage.SelectedClock=nil)and(Stage.Session.Count=0),'Delete key removes the selected stage draft and its resize frame');
      Check((C.Count=1)and(LayoutString(A)=Before),'Delete key does not remove the source before Save');
      Stage.Free;Stage:=nil;
      Check((C.Count=1)and(LayoutString(A)=Before),'cancelling a keyboard deletion preserves the source instance');
      Check(not FileExists(ChangeFileExt(UnifiedConfigFileName,'.ini')),'layout editor creates no parallel INI configuration');
      WriteLn('PASS ',Checks,' fullscreen clock layout geometry, transaction and native UI checks');
    except on E:Exception do begin WriteLn('FAIL ',E.ClassName,': ',E.Message);DumpExceptionBackTrace(Output);ExitCode:=1;end;end;
  finally Stage.Free;S.Free;C.Free;Pic.Free;Bitmap.Free;SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(Previous)));ReloadEditorShortcuts;end;
end.
