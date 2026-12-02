unit ScreenRecorder;
{$mode objfpc}{$H+}{$codepage utf8}
interface
uses Classes, SysUtils, Types, Process, ToolsConfig;
type
  TRecordingState = (rsIdle, rsRecording, rsPausing, rsPaused, rsStopping, rsFinishing, rsError);
  TScreenRecorder = class
  private
    FProcess:TProcess;
    FConfig:TDesktopToolsConfig;
    FBounds:TRect;
    FState:TRecordingState;
    FSession, FOutput, FError, FLog:string;
    FParts:TStringList;
    FSegmentStart,FAccumulated,FRequestAt:QWord;
    procedure Drain;
    procedure SendQuit;
    procedure StartSegment;
    procedure Finish;
    procedure Fail(const AText:string);
  public
    constructor Create;
    destructor Destroy; override;
    procedure Start(const Bounds:TRect; const Config:TDesktopToolsConfig);
    procedure TogglePause;
    procedure Stop;
    procedure Poll;
    function ElapsedMS:QWord;
    function Active:Boolean;
    property State:TRecordingState read FState;
    property OutputFile:string read FOutput;
    property ErrorText:string read FError;
  end;
function NewSessionDirectory(const Prefix:string):string;
implementation
uses AppConfig;
function NewSessionDirectory(const Prefix:string):string;
var G:TGUID;
begin
  CreateGUID(G);
  Result:=ExtractFilePath(ConfigFileName)+'Sessions\'+Prefix+'-'+GUIDToString(G);
  if not ForceDirectories(Result) then raise Exception.Create('无法创建临时工作目录。');
end;
constructor TScreenRecorder.Create;
begin inherited Create; FParts:=TStringList.Create; FState:=rsIdle; end;
destructor TScreenRecorder.Destroy;
var Started:QWord;
begin
  if Assigned(FProcess) and FProcess.Running then
  begin
    if FState<>rsFinishing then SendQuit;
    Started:=GetTickCount64;
    while FProcess.Running and (GetTickCount64-Started<5000) do begin Drain; Sleep(20); end;
    if FProcess.Running then FProcess.Terminate(1);
  end;
  FProcess.Free; FParts.Free; inherited Destroy;
end;
procedure TScreenRecorder.SendQuit;
var Q:Byte;
begin Q:=Ord('q'); FProcess.Input.WriteBuffer(Q,1); end;
procedure TScreenRecorder.Drain;
var Buffer:array[0..4095] of Byte; N:LongInt; S:RawByteString;
begin
  if not Assigned(FProcess) then Exit;
  while FProcess.Output.NumBytesAvailable>0 do
  begin
    N:=FProcess.Output.Read(Buffer,SizeOf(Buffer));
    if N<=0 then Break;
    SetString(S,PAnsiChar(@Buffer[0]),N); FLog:=FLog+string(S);
    if Length(FLog)>12000 then Delete(FLog,1,Length(FLog)-12000);
  end;
end;
procedure TScreenRecorder.Fail(const AText:string);
begin FError:=AText; if FLog<>'' then FError:=FError+LineEnding+FLog; FState:=rsError; end;
procedure TScreenRecorder.StartSegment;
var Part:string;
  procedure Arg(const S:string); begin FProcess.Parameters.Add(S); end;
begin
  FreeAndNil(FProcess); FLog:='';
  FProcess:=TProcess.Create(nil); FProcess.Executable:=FFmpegPath;
  FProcess.Options:=[poUsePipes,poStderrToOutPut,poNoConsole];
  Part:=FSession+'\part-'+Format('%.4d',[FParts.Count])+'.mp4';
  Arg('-hide_banner'); Arg('-loglevel'); Arg('warning'); Arg('-y');
  Arg('-f'); Arg('gdigrab'); Arg('-framerate'); Arg(IntToStr(FConfig.RecordFPS));
  Arg('-draw_mouse'); if FConfig.RecordCursor then Arg('1') else Arg('0');
  Arg('-offset_x'); Arg(IntToStr(FBounds.Left)); Arg('-offset_y'); Arg(IntToStr(FBounds.Top));
  Arg('-video_size'); Arg(Format('%dx%d',[FBounds.Right-FBounds.Left,FBounds.Bottom-FBounds.Top]));
  Arg('-i'); Arg('desktop'); Arg('-an'); Arg('-vf'); Arg('pad=ceil(iw/2)*2:ceil(ih/2)*2');
  Arg('-c:v'); Arg('libx264'); Arg('-preset'); Arg('ultrafast'); Arg('-crf'); Arg('23');
  Arg('-pix_fmt'); Arg('yuv420p'); Arg(Part);
  FProcess.Execute; FParts.Add(Part); FSegmentStart:=GetTickCount64; FState:=rsRecording;
end;
procedure TScreenRecorder.Start(const Bounds:TRect; const Config:TDesktopToolsConfig);
var G:TGUID;
begin
  if Active then raise Exception.Create('已有录屏正在进行。');
  if not FileExists(FFmpegPath) then raise Exception.Create('录屏组件未安装。请运行 tools\setup-runtime.ps1。');
  if (Bounds.Right-Bounds.Left<2) or (Bounds.Bottom-Bounds.Top<2) then raise Exception.Create('录屏区域太小。');
  if not ForceDirectories(Config.RecordDir) then raise Exception.Create('无法创建录屏保存目录。');
  FConfig:=Config; FBounds:=Bounds; FParts.Clear; FError:=''; FAccumulated:=0;
  FSession:=NewSessionDirectory('record'); CreateGUID(G);
  FOutput:=IncludeTrailingPathDelimiter(Config.RecordDir)+'录屏-'+FormatDateTime('yyyymmdd-hhnnss',Now)+'-'+Copy(GUIDToString(G),2,6)+'.mp4';
  StartSegment;
end;
procedure TScreenRecorder.TogglePause;
begin
  if FState=rsRecording then
  begin
    Inc(FAccumulated,GetTickCount64-FSegmentStart); FState:=rsPausing;
    FRequestAt:=GetTickCount64; SendQuit;
  end
  else if FState=rsPaused then StartSegment;
end;
procedure TScreenRecorder.Stop;
begin
  case FState of
    rsRecording:begin
      Inc(FAccumulated,GetTickCount64-FSegmentStart); FState:=rsStopping;
      FRequestAt:=GetTickCount64; SendQuit;
    end;
    rsPausing:FState:=rsStopping;
    rsPaused:Finish;
  end;
end;
procedure TScreenRecorder.Finish;
var Lines:TStringList; I:Integer;
begin
  FreeAndNil(FProcess); Lines:=TStringList.Create;
  try
    for I:=0 to FParts.Count-1 do Lines.Add('file ''part-'+Format('%.4d',[I])+'.mp4''');
    Lines.SaveToFile(FSession+'\segments.txt');
  finally Lines.Free; end;
  FLog:=''; FProcess:=TProcess.Create(nil); FProcess.Executable:=FFmpegPath;
  FProcess.Options:=[poUsePipes,poStderrToOutPut,poNoConsole];
  FProcess.Parameters.Add('-hide_banner'); FProcess.Parameters.Add('-loglevel'); FProcess.Parameters.Add('warning');
  FProcess.Parameters.Add('-n'); FProcess.Parameters.Add('-f'); FProcess.Parameters.Add('concat');
  FProcess.Parameters.Add('-safe'); FProcess.Parameters.Add('0'); FProcess.Parameters.Add('-i');
  FProcess.Parameters.Add(FSession+'\segments.txt'); FProcess.Parameters.Add('-c'); FProcess.Parameters.Add('copy');
  FProcess.Parameters.Add('-movflags'); FProcess.Parameters.Add('+faststart'); FProcess.Parameters.Add(FOutput);
  FProcess.Execute; FState:=rsFinishing; FRequestAt:=GetTickCount64;
end;
procedure TScreenRecorder.Poll;
var I:Integer;
begin
  if not Assigned(FProcess) then Exit;
  Drain;
  if FProcess.Running then
  begin
    if (FState in [rsPausing,rsStopping,rsFinishing]) and (GetTickCount64-FRequestAt>30000) then
    begin FProcess.Terminate(1); Fail('录屏保存超时；临时分段保留在 '+FSession); end;
    Exit;
  end;
  Drain;
  if FState in [rsIdle,rsError,rsPaused] then Exit;
  if FProcess.ExitStatus<>0 then begin Fail('录屏组件返回错误。临时文件：'+FSession); Exit; end;
  case FState of
    rsRecording:Fail('录屏意外结束，临时文件保留在 '+FSession);
    rsPausing:FState:=rsPaused;
    rsStopping:Finish;
    rsFinishing:begin
      if not FileExists(FOutput) then Fail('未生成录屏文件。')
      else
      begin
        FState:=rsIdle;
        for I:=0 to FParts.Count-1 do DeleteFile(FParts[I]);
        DeleteFile(FSession+'\segments.txt'); RemoveDir(FSession);
      end;
    end;
  end;
end;
function TScreenRecorder.ElapsedMS:QWord;
begin Result:=FAccumulated; if FState=rsRecording then Inc(Result,GetTickCount64-FSegmentStart); end;
function TScreenRecorder.Active:Boolean;
begin Result:=FState in [rsRecording,rsPausing,rsPaused,rsStopping,rsFinishing]; end;
end.
