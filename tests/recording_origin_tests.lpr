program RecordingOriginTests;
{$mode objfpc}{$H+}{$codepage utf8}
{$ifndef OWC_SYNTHETIC_CAPTURE}{$fatal This test requires compile-time synthetic capture}{$endif}
uses Classes,SysUtils,Math,Types,Windows,fpjson,ScreenRecorder,ToolsConfig,WinMediaFoundation;
type
 TOriginFlipper=class(TThread)
 public Recorder:TScreenRecorder;
 protected procedure Execute;override;
 end;
var Recorder:TScreenRecorder;Config:TDesktopToolsConfig;Base,OutputPath:string;
 StartTick,BeforePause,BeforeMove,Duration:QWord;W,H,Count,Files:Integer;
 Flipper:TOriginFlipper;Search:TSearchRec;Bounds:TRect;Manifest:TJSONObject;Text:TStringList;
procedure Check(OK:Boolean;const S:string);
begin Inc(Count);if not OK then raise Exception.Create('FAIL '+S);WriteLn('PASS ',S);end;
procedure Pump(Milliseconds:Integer);
var At:QWord;
begin At:=GetTickCount64;repeat Recorder.Poll;if Recorder.State=rsError then raise Exception.Create(Recorder.ErrorText);Sleep(5);until GetTickCount64-At>=QWord(Milliseconds);end;
procedure TOriginFlipper.Execute;
begin
 while not Terminated do begin Recorder.UpdateOrigin(200,20);Sleep(1);Recorder.UpdateOrigin(20,200);Sleep(1);end;
end;
begin
 try
  Check(RecorderCaptureSource='synthetic','test binary excludes desktop capture before any recording starts');
  SetMultiByteConversionCodePage(CP_UTF8);SetMultiByteRTLFileSystemCodePage(CP_UTF8);DefaultSystemCodePage:=CP_UTF8;
  Base:=ExpandFileName('lib\recording-origin-fix\synthetic-'+IntToStr(GetCurrentProcessId)+'-'+IntToStr(GetTickCount64));ForceDirectories(Base);SetEnvironmentVariable('LOCALAPPDATA',PChar(Base));
  Config:=LoadToolsConfig;Config.RecordDir:=Base;Config.RecordFPS:=20;Config.RecordCursor:=False;
  Recorder:=TScreenRecorder.Create;
  try
   Check(not Recorder.UpdateOrigin(1,2),'idle origin update cannot start a session');
   Recorder.Start(Types.Rect(120,24,441,205),Config);OutputPath:=Recorder.OutputFile;Pump(650);BeforeMove:=Recorder.ElapsedMS;
   Check(Recorder.UpdateOrigin(-92,144),'recording accepts a signed origin update');Pump(650);
   Bounds:=Recorder.CaptureBounds;
   Check((Bounds.Left=-92)and(Bounds.Top=144)and(Bounds.Right-Bounds.Left=321)and(Bounds.Bottom-Bounds.Top=181),'moving changes origin and preserves the exact requested dimensions');
   Check((Recorder.OutputFile=OutputPath)and(Recorder.ElapsedMS>BeforeMove),'moving keeps one output path and the elapsed clock advancing');
   Recorder.TogglePause;Pump(150);Check(Recorder.State=rsPaused,'pause is acknowledged');BeforePause:=Recorder.ElapsedMS;
   Check(Recorder.UpdateOrigin(-176,88),'paused recording accepts a new origin');Pump(350);
   Check(Recorder.ElapsedMS=BeforePause,'moving during pause never adds paused time');
   Bounds:=Recorder.CaptureBounds;Check((Bounds.Left=-176)and(Bounds.Top=88),'paused origin is retained for the next captured frame');
   Recorder.TogglePause;Pump(650);Check((Recorder.State=rsRecording)and(Recorder.OutputFile=OutputPath),'resume uses the same writer and file');
   Flipper:=TOriginFlipper.Create(True);Flipper.Recorder:=Recorder;Flipper.Start;
   try Pump(1200);finally Flipper.Terminate;Flipper.WaitFor;Flipper.Free;end;
   Check(Recorder.State=rsRecording,'rapid coordinate updates do not restart or interrupt encoding');
   Recorder.Stop;StartTick:=GetTickCount64;
   while Recorder.Active and(GetTickCount64-StartTick<15000)do Pump(5);
   Check(Recorder.State=rsIdle,'stop finalizes the moved recording');
   MFThreadStartup;try Check(MFReadVideoMetadata(OutputPath,Duration,W,H),'Windows media reader opens the resulting MP4');finally MFThreadShutdown;end;
   Check((W=322)and(H=182),'encoder dimensions remain constant including odd-size padding');
   Check((Duration>=2700)and(Duration<=3900),'single video timeline excludes the paused interval');
   Files:=0;if FindFirst(Base+'\*.mp4',faAnyFile,Search)=0 then try repeat Inc(Files);until FindNext(Search)<>0;finally SysUtils.FindClose(Search);end;
   Check(Files=1,'origin changes never split the recording into multiple files');
   Manifest:=TJSONObject.Create;Text:=TStringList.Create;
   try Manifest.Add('file',OutputPath);Manifest.Add('width',W);Manifest.Add('height',H);Manifest.Add('duration',Int64(Duration));Manifest.Add('elapsed',Int64(Recorder.ElapsedMS));Text.Text:=Manifest.AsJSON;Text.SaveToFile(Base+'\manifest.json');finally Text.Free;Manifest.Free;end;
   WriteLn('MANIFEST ',Base+'\manifest.json');WriteLn('PASS ',Count,' synthetic recording origin checks');
  finally Recorder.Free;end;
 except on E:Exception do begin WriteLn(E.ClassName+': '+E.Message);Halt(1);end;end;
end.
