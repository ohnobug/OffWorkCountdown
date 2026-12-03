program NativeRecorderTests;
{$mode objfpc}{$H+}{$codepage utf8}
uses Classes,SysUtils,Math,Windows,Types,ScreenRecorder,ToolsConfig,WinMediaFoundation,MediaMetadata,FPImage,FPWritePNG;
var Writer:TMFVideoWriter;Data:array[0..320*240-1]of DWORD;I,J,W,H:Integer;Duration:QWord;
    Recorder:TScreenRecorder;Config:TDesktopToolsConfig;StartTick,BeforePause:QWord;Base,OutputPath:string;
    Metadata:TMetadataThread;Image:TFPMemoryImage;PNG:TFPWriterPNG;Fixture:HWND;WC:TWNDCLASSW;
function FixtureProc(W:HWND;Msg:UINT;WP:WPARAM;LP:LPARAM):LRESULT;stdcall;
var PS:TPaintStruct;DC:HDC;R:TRect;B:HBRUSH;
begin
  if Msg=WM_PAINT then begin DC:=BeginPaint(W,PS);GetClientRect(W,R);B:=CreateSolidBrush($0000FF);R.Bottom:=120;FillRect(DC,R,B);DeleteObject(B);GetClientRect(W,R);R.Top:=120;B:=CreateSolidBrush($00FF00);FillRect(DC,R,B);DeleteObject(B);EndPaint(W,PS);Exit(0);end;
  Result:=DefWindowProcW(W,Msg,WP,LP);
end;
procedure Check(OK:Boolean;const S:string);
begin if not OK then raise Exception.Create(S);WriteLn('PASS ',S);end;
procedure Pump(Milliseconds:Integer);
var At:QWord;
begin At:=GetTickCount64;repeat Recorder.Poll;if Recorder.State=rsError then raise Exception.Create(Recorder.ErrorText);Sleep(5);until GetTickCount64-At>=QWord(Milliseconds);end;
begin
  Base:=ExpandFileName('lib\tests\native-recorder');ForceDirectories(Base);SetEnvironmentVariable('LOCALAPPDATA',PChar(Base));
  try
    Check(MediaFoundationAvailable,'system Media Foundation available without external encoder');
    MFThreadStartup;
    try
      OutputPath:=Base+'\native-colors.mp4';SysUtils.DeleteFile(OutputPath);Writer:=TMFVideoWriter.Create(OutputPath,320,240,15,1000000);
      try
        for I:=0 to 29 do begin for J:=0 to High(Data)do if J<320*120 then Data[J]:=$00FF0000 else Data[J]:=$0000FF00;Writer.WriteRGB32(@Data[0],SizeOf(Data),Int64(I)*10000000 div 15,10000000 div 15);end;
        Writer.Finish;
      finally Writer.Free;end;
      Check(MFReadVideoMetadata(OutputPath,Duration,W,H),'native reader accepts recorded H264 MP4');
      Check((W=320)and(H=240)and(Duration>=1990)and(Duration<=2010),'native MP4 metadata 320x240 and 2 seconds');
    finally MFThreadShutdown;end;
    FillChar(WC,SizeOf(WC),0);WC.lpfnWndProc:=@FixtureProc;WC.hInstance:=HInstance;WC.lpszClassName:='NativeRecorderTestFixture';RegisterClassW(WC);
    Fixture:=CreateWindowExW(WS_EX_NOACTIVATE or WS_EX_TOOLWINDOW,WC.lpszClassName,'录屏色块测试',WS_POPUP,100,100,321,241,0,0,HInstance,nil);
    SetWindowPos(Fixture,HWND_TOPMOST,100,100,321,241,SWP_NOACTIVATE or SWP_SHOWWINDOW);UpdateWindow(Fixture);
    Config:=LoadToolsConfig;Config.RecordDir:=Base;Config.RecordFPS:=15;Config.RecordCursor:=True;Recorder:=TScreenRecorder.Create;
    try
      Recorder.Start(Types.Rect(100,100,421,341),Config);Pump(1100);BeforePause:=Recorder.ElapsedMS;
      Recorder.TogglePause;Pump(300);Check(Recorder.State=rsPaused,'pause acknowledged without closing the file');BeforePause:=Recorder.ElapsedMS;Pump(500);Check(Recorder.ElapsedMS=BeforePause,'pause does not accumulate paid recording time');
      Recorder.TogglePause;Pump(1000);Check(Recorder.State=rsRecording,'resume records into same MP4');Recorder.Stop;StartTick:=GetTickCount64;
      while Recorder.Active and(GetTickCount64-StartTick<15000)do Pump(5);
      Check(Recorder.State=rsIdle,'stop finalizes MP4 asynchronously');OutputPath:=Recorder.OutputFile;
      MFThreadStartup;try Check(MFReadVideoMetadata(OutputPath,Duration,W,H),'native reader opens desktop recording');finally MFThreadShutdown;end;
      Check((W=322)and(H=242),'odd capture dimensions padded to valid H264 dimensions');
      Check((Duration>=1500)and(Duration<=2800),'output excludes paused interval');WriteLn('FILE ',OutputPath);WriteLn('DURATION ',Duration);
      Recorder.Start(Types.Rect(0,0,320,240),Config);Recorder.Stop;StartTick:=GetTickCount64;
      while Recorder.Active and(GetTickCount64-StartTick<15000)do Pump(5);
      Check(Recorder.State=rsIdle,'immediate stop still finalizes at least one frame');
      MFThreadStartup;try Check(MFReadVideoMetadata(Recorder.OutputFile,Duration,W,H)and(Duration>0),'immediate stop file remains playable');finally MFThreadShutdown;end;
      Recorder.Start(Types.Rect(0,0,320,240),Config);Recorder.TogglePause;Recorder.Stop;StartTick:=GetTickCount64;
      while Recorder.Active and(GetTickCount64-StartTick<15000)do Pump(5);
      Check(Recorder.State=rsIdle,'pause then stop during encoder initialization cannot stall');
      Image:=TFPMemoryImage.Create(21,17);PNG:=TFPWriterPNG.Create;
      try Image.SaveToFile(Base+'\sample.png',PNG);finally Image.Free;PNG.Free;end;
      Metadata:=TMetadataThread.Create;
      try
        SetLength(Metadata.Items,2);Metadata.Items[0].Path:=OutputPath;Metadata.Items[1].Path:=Base+'\sample.png';Metadata.Start;Metadata.WaitFor;
        Check((Metadata.Items[0].Width=322)and(Metadata.Items[0].Duration>=1500),'background video metadata uses the native media reader');
        Check((Metadata.Items[1].Width=21)and(Metadata.Items[1].Height=17),'background image metadata does not require FFprobe');
      finally Metadata.Free;end;
    finally Recorder.Free;DestroyWindow(Fixture);end;
  except on E:Exception do begin WriteLn('FAIL ',E.Message);Halt(1);end;end;
end.
