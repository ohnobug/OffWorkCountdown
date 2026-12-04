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
 StartTick,BeforePause,BeforeMove,Duration,ReadyTick,ReadyElapsed,StartupMS,
 PauseRequestTick,PausedWallMS,ActiveWallMS,FinalElapsed,FrameMS:QWord;
 ExpectedElapsed,TimelineDelta,ClockDelta:Int64;W,H,Count,Files:Integer;MetadataOK:Boolean;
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
   Recorder.Start(Types.Rect(120,24,441,205),Config);OutputPath:=Recorder.OutputFile;
   // Start is asynchronous: cold MF/SinkWriter initialization is not video time.
   StartTick:=GetTickCount64;
   while(Recorder.ElapsedMS=0)and(GetTickCount64-StartTick<15000)do Pump(5);
   StartupMS:=GetTickCount64-StartTick;
   Check((Recorder.State=rsRecording)and(Recorder.ElapsedMS>0),'synthetic writer clock starts within the bounded startup wait');
   ReadyTick:=GetTickCount64;ReadyElapsed:=Recorder.ElapsedMS;
   FrameMS:=(1000+Config.RecordFPS-1)div Config.RecordFPS;
   Pump(650);BeforeMove:=Recorder.ElapsedMS;
   Check(Recorder.UpdateOrigin(-92,144),'recording accepts a signed origin update');Pump(650);
   Bounds:=Recorder.CaptureBounds;
   Check((Bounds.Left=-92)and(Bounds.Top=144)and(Bounds.Right-Bounds.Left=321)and(Bounds.Bottom-Bounds.Top=181),'moving changes origin and preserves the exact requested dimensions');
   Check((Recorder.OutputFile=OutputPath)and(Recorder.ElapsedMS>BeforeMove),'moving keeps one output path and the elapsed clock advancing');
   PauseRequestTick:=GetTickCount64;
   Recorder.TogglePause;Pump(150);Check(Recorder.State=rsPaused,'pause is acknowledged');BeforePause:=Recorder.ElapsedMS;
   Check(Recorder.UpdateOrigin(-176,88),'paused recording accepts a new origin');Pump(350);
   Check(Recorder.ElapsedMS=BeforePause,'moving during pause never adds paused time');
   Bounds:=Recorder.CaptureBounds;Check((Bounds.Left=-176)and(Bounds.Top=88),'paused origin is retained for the next captured frame');
   PausedWallMS:=GetTickCount64-PauseRequestTick;
   Recorder.TogglePause;Pump(650);Check((Recorder.State=rsRecording)and(Recorder.OutputFile=OutputPath),'resume uses the same writer and file');
   Flipper:=TOriginFlipper.Create(True);Flipper.Recorder:=Recorder;Flipper.Start;
   try Pump(1200);finally Flipper.Terminate;Flipper.WaitFor;Flipper.Free;end;
   Check(Recorder.State=rsRecording,'rapid coordinate updates do not restart or interrupt encoding');
   ActiveWallMS:=GetTickCount64-ReadyTick-PausedWallMS;
   Recorder.Stop;StartTick:=GetTickCount64;
   while Recorder.Active and(GetTickCount64-StartTick<15000)do Pump(5);
   Check(Recorder.State=rsIdle,'stop finalizes the moved recording');
   FinalElapsed:=Recorder.ElapsedMS;
   ExpectedElapsed:=Int64(ReadyElapsed)+Int64(ActiveWallMS);
   ClockDelta:=Int64(FinalElapsed)-ExpectedElapsed;
   MFThreadStartup;try MetadataOK:=MFReadVideoMetadata(OutputPath,Duration,W,H);finally MFThreadShutdown;end;
   TimelineDelta:=Int64(Duration)-Int64(FinalElapsed);
   Files:=0;if FindFirst(Base+'\*.mp4',faAnyFile,Search)=0 then try repeat Inc(Files);until FindNext(Search)<>0;finally SysUtils.FindClose(Search);end;
   // Preserve diagnostics even if a final timing/metadata assertion fails.
   Manifest:=TJSONObject.Create;Text:=TStringList.Create;
   try
    Manifest.Add('file',OutputPath);Manifest.Add('width',W);Manifest.Add('height',H);
    Manifest.Add('duration',Int64(Duration));Manifest.Add('elapsed',Int64(FinalElapsed));
    Manifest.Add('startupMS',Int64(StartupMS));Manifest.Add('readyElapsed',Int64(ReadyElapsed));
    Manifest.Add('activeWallMS',Int64(ActiveWallMS));Manifest.Add('pausedWallMS',Int64(PausedWallMS));
    Manifest.Add('expectedElapsed',ExpectedElapsed);Manifest.Add('frameMS',Int64(FrameMS));
    Manifest.Add('timelineDelta',TimelineDelta);Manifest.Add('clockDelta',ClockDelta);
    Text.Text:=Manifest.AsJSON;Text.SaveToFile(Base+'\manifest.json');
   finally Text.Free;Manifest.Free;end;
   WriteLn('MANIFEST ',Base+'\manifest.json');
   WriteLn('TIMING duration=',Duration,' elapsed=',FinalElapsed,' delta=',TimelineDelta,
    'ms frame=',FrameMS,'ms activeWall=',ActiveWallMS,'ms pausedWall=',PausedWallMS,'ms clockDelta=',ClockDelta,'ms');
   Check(MetadataOK,'Windows media reader opens the resulting MP4');
   Check((W=322)and(H=182),'encoder dimensions remain constant including odd-size padding');
   // Both bounds matter: zero frames/a frozen clock or included pause time fail.
   Check((ActiveWallMS>=3150)and(FinalElapsed>ReadyElapsed)and
    (Abs(ClockDelta)<=Int64(FrameMS*2+10)),'recorder clock follows measured active wall time with pause excluded');
   Check((Duration>0)and(Abs(TimelineDelta)<=Int64(FrameMS+1)),
    'single video timeline matches measured recorder elapsed within one frame');
   Check(Files=1,'origin changes never split the recording into multiple files');
   WriteLn('PASS ',Count,' synthetic recording origin checks');
  finally Recorder.Free;end;
 except on E:Exception do begin WriteLn(E.ClassName+': '+E.Message);Halt(1);end;end;
end.
