program CaptureSmoke;
{$mode objfpc}{$H+}{$codepage utf8}
uses Interfaces, Forms, Graphics, Windows, Types, SysUtils, ToolsConfig, ScreenSelector, ScreenRecorder;
var C:TDesktopToolsConfig; Recorder:TScreenRecorder; R:TRect; B:Graphics.TBitmap; Frame:TRegionFrame;
    Region:HRGN; Started,PausedMS:QWord; OutputDir,DurationText:string;
procedure Check(Value:Boolean; const Name:string);
begin if not Value then raise Exception.Create('FAIL: '+Name); WriteLn('PASS: '+Name); end;
procedure Pump(Milliseconds:Integer);
var Started:QWord;
begin Started:=GetTickCount64; while GetTickCount64-Started<QWord(Milliseconds) do
  begin Recorder.Poll; Application.ProcessMessages; Sleep(20); end;
end;
begin
  Application.Initialize; R:=DesktopBounds;
  R:=Types.Rect(R.Left+20,R.Top+20,R.Left+341,R.Top+201);
  B:=CaptureRectangle(R);
  try Check((B.Width=321)and(B.Height=181),'desktop rectangle captured at requested coordinates'); finally B.Free; end;
  Frame:=TRegionFrame.CreateFrame(R,clRed);
  try
    Region:=CreateRectRgn(0,0,0,0);
    try
      GetWindowRgn(Frame.Handle,Region);
      Check(not PtInRegion(Region,30,30) and PtInRegion(Region,1,1),'persistent frame is hollow');
      Check(IsWindowVisible(Frame.Handle),'recording frame is visible');
      Check((GetWindowLongPtr(Frame.Handle,GWL_EXSTYLE)and WS_EX_TRANSPARENT)<>0,'frame does not intercept mouse');
    finally DeleteObject(Region); end;
  finally Frame.Free; end;
  Recorder:=TScreenRecorder.Create;
  try
    C:=LoadToolsConfig; C.RecordFPS:=10;
    OutputDir:=ExpandFileName('lib\tests\recording 中文 folder'); C.RecordDir:=OutputDir;
    Recorder.Start(R,C); Pump(1800); Check(Recorder.State=rsRecording,'native gdigrab recording started');
    Recorder.TogglePause; Started:=GetTickCount64;
    while (Recorder.State=rsPausing) and (GetTickCount64-Started<15000) do Pump(30);
    Check(Recorder.State=rsPaused,'segment finalized on pause: '+Recorder.ErrorText);
    PausedMS:=Recorder.ElapsedMS; Pump(1100);
    Check(Recorder.ElapsedMS=PausedMS,'paused time excluded from elapsed timer');
    Recorder.TogglePause; Pump(1500); Check(Recorder.State=rsRecording,'recording resumed');
    Recorder.Stop; Started:=GetTickCount64;
    while Recorder.Active and (GetTickCount64-Started<30000) do Pump(30);
    Check(Recorder.State=rsIdle,'recording finalized: '+Recorder.ErrorText);
    Check(FileExists(Recorder.OutputFile),'MP4 saved to Unicode path');
    WriteLn('OUTPUT=',Recorder.OutputFile);
  finally Recorder.Free; end;
end.
