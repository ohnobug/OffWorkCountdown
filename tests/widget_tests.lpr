
Program WidgetTests;
{$mode objfpc}{$H+}{$codepage utf8}
{$R ../app.res}

Uses Interfaces,Forms,SysUtils,Classes,DateUtils,Windows,Types,fpjson,WidgetModel,WidgetManager,V16Storage,
AppConfig;

Var Col,Reloaded: TClockCollection;
  C,D: TClockInstance;
  M: TWidgetManager;
  O: TJSONObject;
  Base,Err: string;
  I,Checks: Integer;
  W,H: HWND;
  R: TRect;
  Before: QWord;
  UTC: TDateTime;
Procedure Check(OK:Boolean;Const S:String);
Begin
  Inc(Checks);
  If Not OK Then raise Exception.Create(S);
  WriteLn('PASS ',S);
End;
Begin
  Application.Initialize;
  Base := ExpandFileName('lib\tests\widgets-'+RandomSecret);
  ForceDirectories(Base);
  SetEnvironmentVariable('LOCALAPPDATA',PChar(Base));
  Try
    UTC := EncodeDateTime(2026,7,1,12,0,0,0);
    Check(HourOf(ZoneTime('Eastern Standard Time',UTC)) = 8,'New York daylight saving');
    UTC := EncodeDateTime(2026,1,1,12,0,0,0);
    Check(HourOf(ZoneTime('Eastern Standard Time',UTC)) = 7,'New York standard time');
    Check(HourOf(ZoneTime('China Standard Time',UTC)) = 20,'Shanghai conversion');
    Col := TClockCollection.Create;
    Try
      Check(Col.Template(35).Kind = 'face_geo','all 36 templates loaded');
      C := Col.Add(16);
      D := Col.Add(16);
      Check(C.ID<>D.ID,'same-template instances have unique identifiers');
      C.X := -700;
      C.Y := 155;
      C.Zone := 'Tokyo Standard Time';
      C.ClickThrough := True;
      C.Locked := True;
      C.Opacity := 35;
      C.Scale := 125;
      C.Name := '独立实例';
      C.ToggleTimer;
      Sleep(45);
      Check(C.Elapsed>=30,'stopwatch uses monotonic elapsed time');
      C.ToggleTimer;
      Before := C.Elapsed;
      Sleep(30);
      Check(C.Elapsed=Before,'pause freezes elapsed time');
      Col.Save;
      Reloaded := TClockCollection.Create;
      Try
        Check((Reloaded.Count=2)and(Reloaded.Item(0).ID = C.ID),'collection restores multiple instances');
        Check((Reloaded.Item(0).X = -700)and Reloaded.Item(0).ClickThrough and Reloaded.Item(0).Locked and(
                                                                                                      Reloaded
                                                                                                           .
                                                                                                          Item
                                                                                                           (0)
                                    .Name = '独立实例'),'independent placement and appearance restore');
        Check(Not Reloaded.Item(0).Running and(Reloaded.Item(0).Elapsed = Before),
                                                                       'restart restores paused elapsed state'
                                                                          );
      Finally
        Reloaded.Free;
End;
Finally
  Col.Free;
End;
M := TWidgetManager.Create;
Try
  C := M.Collection.Item(0);
  D := M.Collection.Item(1);
  C.Enabled := True;
  C.Monitor := 0;
  C.X := 80;
  C.Y := 120;
  D.Enabled := True;
  D.X := 420;
  D.Y := 120;
  D.ClickThrough := False;
  D.Locked := False;
  M.Refresh;
  Check(M.ErrorText='','desktop renderers attach successfully');
  W := M.WindowFor(C);
  H := M.WindowFor(D);
  Check((W<>0)and(H<>0)and(W<>H),'two independent native widget windows');
  Check((GetParent(W)<>0)and(GetParent(H) = GetParent(W)),'both widgets attach to desktop layer');
  Check((GetWindowLongPtr(W,GWL_EXSTYLE)and WS_EX_TRANSPARENT)<>0,
  'click-through instance has native transparent style');
  Check((GetWindowLongPtr(H,GWL_EXSTYLE)and WS_EX_TRANSPARENT) = 0,
                                                           'interactive instance independently receives input'
                                                                 );
  For I:=1 To 4 Do
    Begin
      Application.ProcessMessages;
      Sleep(35);
    End;
  Check(GetProp(W,'OffWorkCountdown.CommittedFrames')>1,'shared timer presents changing frames');
  Windows.SetParent(H,0);
  M.Refresh;
  Check(GetParent(H) = GetParent(W),'detached widget reattaches without restarting Explorer');
  M.MoveToMonitor(D,0,3);
  M.Refresh;
  GetWindowRect(H,R);
  Check((R.Left=D.X)and(R.Top=D.Y),'monitor placement matches actual screen coordinates');
  C.Enabled := False;
  M.Refresh;
  Check(M.WindowFor(C) = 0,'disabling one instance preserves other widget');
  Check(IsWindow(H),'other instance remains alive');
  D.Enabled := False;
  M.Refresh;
  M.Save;
Finally
  M.Free;
End;
WriteLn('PASS ',Checks,' widget checks');
Except
  on E: Exception Do
        Begin
          WriteLn(E.ClassName,': ',E.Message);
          Halt(1);
        End;
End;
End.
