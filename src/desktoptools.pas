unit DesktopTools;
{$mode objfpc}{$H+}{$codepage utf8}
interface
uses Classes, SysUtils, Types, Windows, Forms, Controls, Graphics, StdCtrls,
  ExtCtrls, Dialogs, Process, Clipbrd, FPImage, IntfGraphics, FPWritePNG, FPReadPNG,
  fpjson, jsonparser, ToolsConfig, ScreenSelector, ScreenRecorder, LiveClient, RegionPicker, RecordingLibrary, SettingsDialog;
type
  TToolsNotice = procedure(const AText:string) of object;
  TDesktopTools = class
  private
    FOwner:TForm;
    FConfig:TDesktopToolsConfig;
    FRecorder:TScreenRecorder;
    FSelecting:Boolean;
    FHotkeyInputActive:Boolean;
    FRecordBar,FLiveBar,FOcrWindow:TForm;
    FRecordLabel,FLiveLabel:TLabel;
    FPause,FStop,FStopLive,FCopyURL:TButton;
    FURL:TComboBox;
    FOcrMemo:TMemo;
    FRecordFrame,FLiveFrame:TRegionFrame;
    FRecordPicker,FLivePicker:TRegionPicker;
    FWorkspace:TClockSettingsForm;
    FOnSettingsChanged,FOnAdjustPosition:TNotifyEvent;
    procedure EnsureWorkspace;
    procedure WorkspaceApplied(Sender:TObject);
    procedure WorkspaceCancelled(Sender:TObject);
    procedure WorkspaceClosed(Sender:TObject; var CloseAction:TCloseAction);
    procedure WorkspacePageChanged(Sender:TObject);
    procedure WorkspaceHotkeyEditingChanged(Sender:TObject);
    procedure WorkspaceAdjust(Sender:TObject);
    procedure ConfigureClock(Sender:TObject);
  private
    FRecordingBounds:TRect;
    FOcrProcess:TProcess;
    FLive:TLiveController;
    FOcrResult,FOcrLog:string;
    FOcrStarted:QWord;
    FLiveReady,FClosing:Boolean;
    FPreviousState:TRecordingState;
    FNotice:TToolsNotice;
    procedure ScreenshotCommand(Action:TCaptureAction; Image:TBitmap);
    procedure StartOCR(Image:TBitmap);
    procedure PauseClicked(Sender:TObject);
    procedure StopClicked(Sender:TObject);
    procedure StopLiveClicked(Sender:TObject);
    procedure CopyURL(Sender:TObject);
    procedure CopyText(Sender:TObject);
    procedure MoveBar(Sender:TObject; Button:TMouseButton; Shift:TShiftState; X,Y:Integer);
    procedure CloseBar(Sender:TObject; var Action:TCloseAction);
    procedure HideLive(Sender:TObject);
    procedure StartLive(const Bounds:TRect);
    procedure StartPickedRecord(Sender:TObject; const Bounds:TRect);
    procedure StartPickedLive(Sender:TObject; const Bounds:TRect);
    procedure CancelPicker(Sender:TObject);
    procedure RegionAction(Sender:TObject; Command:TRegionCommand);
    procedure ArchiveScreenshot(Image:TBitmap; const Path:string);
    procedure Notify(const S:string);
    procedure PollOCR;
    procedure PollLive;
    function MakeBar(const Title:string; Height:Integer):TForm;
  public
    constructor Create(Owner:TForm; Notice:TToolsNotice);
    destructor Destroy; override;
    function RegisterKeys:string;
    procedure UnregisterKeys;
    procedure SetHotkeyInputActive(Value:Boolean);
    procedure Reload;
    procedure Capture(Sender:TObject);
    procedure OpenScreenshot(Image:TBitmap);
    procedure RecordVideo(Sender:TObject);
    procedure LiveVideo(Sender:TObject);
    procedure ShowRecordings(Sender:TObject);
    procedure ShowLibrary(Sender:TObject);
    procedure ShowSettings(Sender:TObject);
    procedure ShowClocks(Sender:TObject);
    property OnSettingsChanged:TNotifyEvent read FOnSettingsChanged write FOnSettingsChanged;
    property OnAdjustPosition:TNotifyEvent read FOnAdjustPosition write FOnAdjustPosition;
    procedure Poll;
    procedure PrepareQuit;
    function BusySaving:Boolean;
    procedure HandleHotkey(ID:PtrInt);
  end;
const HK_CAPTURE=31001; HK_RECORD=31002; HK_LIVE=31003;
implementation
uses DesktopHost, AppConfig, ShellAPI, DesktopServices,WinMediaFoundation;
function NativeSetWindowDisplayAffinity(Wnd:HWND; Affinity:DWORD):BOOL;
  stdcall; external 'user32.dll' name 'SetWindowDisplayAffinity';
procedure SavePNG(Image:TBitmap; const Path:string);
var P:TPortableNetworkGraphic;
begin P:=TPortableNetworkGraphic.Create; try P.Assign(Image); P.SaveToFile(Path); finally P.Free; end; end;
procedure DrainProcess(P:TProcess; var Log:string);
var Buffer:array[0..4095]of Byte; N:Integer; S:RawByteString;
begin
  if not Assigned(P) then Exit;
  while P.Output.NumBytesAvailable>0 do
  begin
    N:=P.Output.Read(Buffer,SizeOf(Buffer)); if N<=0 then Break;
    SetString(S,PAnsiChar(@Buffer[0]),N); Log:=Log+string(S);
    if Length(Log)>6000 then Delete(Log,1,Length(Log)-6000);
  end;
end;
function ReadJSONFile(const Path:string):TJSONData;
var S:TStringList;
begin S:=TStringList.Create; try S.LoadFromFile(Path); Result:=GetJSON(S.Text); finally S.Free; end; end;
constructor TDesktopTools.Create(Owner:TForm; Notice:TToolsNotice);
var B:TButton; Panel:TPanel;
begin
  inherited Create; FOwner:=Owner; FNotice:=Notice; FConfig:=LoadToolsConfig;
  FRecorder:=TScreenRecorder.Create; FPreviousState:=rsIdle;
  FLive:=TLiveController.Create;
  FRecordBar:=MakeBar('录屏',84);
  FRecordLabel:=TLabel.Create(FRecordBar); FRecordLabel.Parent:=FRecordBar;
  FRecordLabel.SetBounds(12,10,350,22); FRecordLabel.OnMouseDown:=@MoveBar;
  FPause:=TButton.Create(FRecordBar); FPause.Parent:=FRecordBar; FPause.Caption:='暂停';
  FPause.SetBounds(12,42,84,30); FPause.OnClick:=@PauseClicked;
  FStop:=TButton.Create(FRecordBar); FStop.Parent:=FRecordBar; FStop.Caption:='停止并保存';
  FStop.SetBounds(106,42,118,30); FStop.OnClick:=@StopClicked;
  B:=TButton.Create(FRecordBar); B.Parent:=FRecordBar; B.Caption:='录像列表';
  B.SetBounds(236,42,130,30); B.OnClick:=@ShowRecordings;
  FLiveBar:=MakeBar('区域直播',144);
  FLiveLabel:=TLabel.Create(FLiveBar); FLiveLabel.Parent:=FLiveBar;
  FLiveLabel.SetBounds(12,10,350,22); FLiveLabel.Caption:='正在启动直播…';
  FLiveLabel.OnMouseDown:=@MoveBar;
  FURL:=TComboBox.Create(FLiveBar); FURL.Parent:=FLiveBar; FURL.Style:=csDropDownList;
  FURL.SetBounds(12,40,356,28);
  FCopyURL:=TButton.Create(FLiveBar); FCopyURL.Parent:=FLiveBar;
  FCopyURL.Caption:='复制观看地址'; FCopyURL.SetBounds(12,80,130,30); FCopyURL.OnClick:=@CopyURL;
  FStopLive:=TButton.Create(FLiveBar); FStopLive.Parent:=FLiveBar;
  FStopLive.Caption:='停止直播'; FStopLive.SetBounds(154,80,100,30); FStopLive.OnClick:=@StopLiveClicked;
  B:=TButton.Create(FLiveBar); B.Parent:=FLiveBar; B.Caption:='收起';
  B.SetBounds(268,80,100,30); B.OnClick:=@HideLive;
  FOcrWindow:=TForm.CreateNew(nil); FOcrWindow.Caption:='提取文本';
  FOcrWindow.Position:=poScreenCenter; FOcrWindow.SetBounds(0,0,600,440);
  FOcrWindow.Font.Name:='Microsoft YaHei UI'; FOcrWindow.OnClose:=@CloseBar;
  Panel:=TPanel.Create(FOcrWindow); Panel.Parent:=FOcrWindow; Panel.Align:=alBottom; Panel.Height:=46;
  B:=TButton.Create(FOcrWindow); B.Parent:=Panel; B.Caption:='复制全部文本'; B.SetBounds(12,8,140,30); B.OnClick:=@CopyText;
  FOcrMemo:=TMemo.Create(FOcrWindow); FOcrMemo.Parent:=FOcrWindow; FOcrMemo.Align:=alClient;
  FOcrMemo.ScrollBars:=ssAutoBoth; FOcrMemo.Font.Size:=11;
  if not FindCmdLineSwitch('preview')then Services.Clocks.OnConfigure:=@ConfigureClock;
end;
function TDesktopTools.MakeBar(const Title:string; Height:Integer):TForm;
begin
  Result:=TForm.CreateNew(nil); Result.Caption:=Title; Result.BorderStyle:=bsNone;
  Result.FormStyle:=fsStayOnTop; Result.ShowInTaskbar:=stNever; Result.Position:=poDesigned;
  Result.Font.Name:='Microsoft YaHei UI'; Result.Color:=$00F8F7F4;
  Result.SetBounds(Screen.WorkAreaRect.Left+30,Screen.WorkAreaRect.Top+30,380,Height);
  Result.OnMouseDown:=@MoveBar;
  NativeSetWindowDisplayAffinity(Result.Handle,$11);
end;
destructor TDesktopTools.Destroy;
begin
  FClosing:=True; UnregisterKeys;
  StopLiveClicked(nil);
  if Assigned(FOcrProcess) and FOcrProcess.Running then FOcrProcess.Terminate(1);
  FLive.Free; FOcrProcess.Free; FRecorder.Free;
  FRecordFrame.Free; FLiveFrame.Free; FRecordPicker.Free; FLivePicker.Free; FWorkspace.Free;
  FRecordBar.Free; FLiveBar.Free; FOcrWindow.Free; StopServices;
  inherited Destroy;
end;
procedure TDesktopTools.Notify(const S:string);
begin if not FClosing and Assigned(FNotice) then FNotice(S); end;
procedure TDesktopTools.UnregisterKeys;
var I:Integer;
begin for I:=HK_CAPTURE to HK_LIVE do Windows.UnregisterHotKey(FOwner.Handle,I); end;
function TDesktopTools.RegisterKeys:string;
var Keys:array[0..2]of string; I:Integer; M,K:UINT;
begin
  UnregisterKeys;Result:='';if FHotkeyInputActive then Exit;
  Keys[0]:=FConfig.ScreenshotKey; Keys[1]:=FConfig.RecordKey; Keys[2]:=FConfig.LiveKey;
  for I:=0 to 2 do
  begin
    if Trim(Keys[I])=''then Continue;
    if not ParseHotkey(Keys[I],M,K) or not Windows.RegisterHotKey(FOwner.Handle,HK_CAPTURE+I,M or $4000,K) then
      Result:=Result+Keys[I]+' 已被占用或无法注册；请在相应功能设置中更换。'+LineEnding;
  end;
end;
procedure TDesktopTools.SetHotkeyInputActive(Value:Boolean);
begin FHotkeyInputActive:=Value;if not FClosing then RegisterKeys;end;
procedure TDesktopTools.Reload;
var S:string;
begin FConfig:=LoadToolsConfig; S:=RegisterKeys; if S<>'' then Notify(S); end;
procedure TDesktopTools.HandleHotkey(ID:PtrInt);
begin
   if FSelecting or FClosing or FHotkeyInputActive then Exit;
  case ID of HK_CAPTURE:Capture(nil); HK_RECORD:RecordVideo(nil); HK_LIVE:LiveVideo(nil); end;
end;
procedure TDesktopTools.Capture(Sender:TObject);
var Selector:TScreenSelector; Image:TBitmap; R:TRect; Action:TCaptureAction;
begin
  if FSelecting or FClosing then Exit; FSelecting:=True;
  try
    Selector:=TScreenSelector.CreateSelector(smScreenshot);
    try
      Action:=Selector.Execute(R,Image);
      try
        if (Action<>caNone)and Assigned(Image)and FConfig.SaveScreenshotHistory then
          try ArchiveScreenshot(Image,''); except on E:Exception do Notify('截图已保留，但自动保存失败：'+E.Message); end;
        if Action=caEdit then EditScreenshotAt(Image,Types.Point(R.Left,R.Top),@ScreenshotCommand)
        else if Action=caPin then ShowScreenshotAt(Image,Types.Point(R.Left,R.Top),@ScreenshotCommand)
        else if Action<>caNone then ScreenshotCommand(Action,Image);
      finally Image.Free; end;
    finally Selector.Free; end;
  except on E:Exception do Notify('截屏失败：'+E.Message); end;
  FSelecting:=False;
end;
procedure TDesktopTools.OpenScreenshot(Image:TBitmap);
begin ShowScreenshot(Image,@ScreenshotCommand); end;
procedure TDesktopTools.ScreenshotCommand(Action:TCaptureAction; Image:TBitmap);
var D:TSaveDialog;
begin
  try
    case Action of
      caCopy:Clipboard.Assign(Image);
      caSave:begin
        ForceDirectories(FConfig.ScreenshotDir); D:=TSaveDialog.Create(nil);
        try
          D.Title:='保存截图'; D.InitialDir:=FConfig.ScreenshotDir;
          D.FileName:='截图-'+FormatDateTime('yyyymmdd-hhnnss',Now)+'.png';
          D.DefaultExt:='png'; D.Filter:='PNG 图片|*.png'; D.Options:=[ofOverwritePrompt,ofPathMustExist];
          if D.Execute then ArchiveScreenshot(Image,D.FileName);
        finally D.Free; end;
      end;
      caOcr:StartOCR(Image);
    end;
  except on E:Exception do Notify(E.Message); end;
end;
procedure TDesktopTools.ArchiveScreenshot(Image:TBitmap; const Path:string);
var Target:string; G:TGUID;
begin
  Target:=Path;
  if Target='' then
  begin
    ForceDirectories(FConfig.ScreenshotDir); CreateGUID(G);
    Target:=IncludeTrailingPathDelimiter(FConfig.ScreenshotDir)+'截图-'+FormatDateTime('yyyymmdd-hhnnss',Now)+'-'+Copy(GUIDToString(G),2,6)+'.png';
  end;
  SavePNG(Image,Target);
  EnsureWorkspace; FWorkspace.MediaList.AddCompleted(Target,0,Image.Width,Image.Height);
end;
procedure TDesktopTools.StartOCR(Image:TBitmap);
var Session,ImagePath:string;
begin
  if Assigned(FOcrProcess) and FOcrProcess.Running then begin FOcrWindow.Show; FOcrWindow.BringToFront; Exit; end;
  if not OcrComponentsReady then raise Exception.Create('请先到截屏设置点击“安装 / 修复组件”。');
  FreeAndNil(FOcrProcess); Session:=NewSessionDirectory('ocr');
  ImagePath:=Session+'\capture.png'; FOcrResult:=Session+'\result.json'; SavePNG(Image,ImagePath);
  FOcrLog:=''; FOcrProcess:=TProcess.Create(nil); FOcrProcess.Executable:=PythonPath;
  FOcrProcess.Options:=[poUsePipes,poStderrToOutPut,poNoConsole];
  FOcrProcess.Parameters.Add('-I'); FOcrProcess.Parameters.Add('-s'); FOcrProcess.Parameters.Add(HelperPath);
  FOcrProcess.Parameters.Add('ocr'); FOcrProcess.Parameters.Add('--image'); FOcrProcess.Parameters.Add(ImagePath);
  FOcrProcess.Parameters.Add('--result'); FOcrProcess.Parameters.Add(FOcrResult);
  FOcrProcess.Execute; FOcrStarted:=GetTickCount64;
  FOcrMemo.Text:='正在使用 PP-OCR 提取文本，请稍候…'; FOcrWindow.Show; FOcrWindow.BringToFront;
end;
procedure TDesktopTools.PollOCR;
var Data:TJSONData; O:TJSONObject;
begin
  if not Assigned(FOcrProcess) then Exit; DrainProcess(FOcrProcess,FOcrLog);
  if FOcrProcess.Running then
  begin
    if GetTickCount64-FOcrStarted>120000 then begin FOcrProcess.Terminate(1); FOcrMemo.Text:='识别超时，请重新尝试。'; end;
    Exit;
  end;
  try
    if FileExists(FOcrResult) then
    begin
      Data:=ReadJSONFile(FOcrResult);
      try
        O:=TJSONObject(Data);
        if O.Get('ok',False) then
        begin
          FOcrMemo.Text:=O.Get('text','');
          if FOcrMemo.Text='' then FOcrMemo.Text:='未识别到文本。可以重新截取更清晰的区域。';
        end
        else FOcrMemo.Text:='识别失败：'+O.Get('error','未知错误');
      finally Data.Free; end;
    end
    else FOcrMemo.Text:='识别组件未生成结果。'+LineEnding+FOcrLog;
  except on E:Exception do FOcrMemo.Text:='读取识别结果失败：'+E.Message; end;
  FreeAndNil(FOcrProcess);
  SysUtils.DeleteFile(ExtractFilePath(FOcrResult)+'capture.png'); SysUtils.DeleteFile(FOcrResult);
  RemoveDir(ExtractFileDir(FOcrResult));
end;
procedure TDesktopTools.RecordVideo(Sender:TObject);
var Selector:TScreenSelector; Image:TBitmap; R:TRect;
begin
  if FSelecting or FClosing then Exit;
  if FRecorder.Active then begin FRecorder.TogglePause; Exit; end;
  if Assigned(FRecordPicker) then
  begin if FRecordPicker.Visible then FRecordPicker.Start else FRecordPicker.ShowPicker; Exit; end;
  FSelecting:=True;
  try
    Selector:=TScreenSelector.CreateSelector(smRecording);
    try
      if Selector.Execute(R,Image)=caRegion then
      begin
        Image.Free; FRecordPicker:=TRegionPicker.CreatePicker(R,'开始录屏');
        FRecordPicker.OnStart:=@StartPickedRecord; FRecordPicker.OnCancel:=@CancelPicker; FRecordPicker.OnAction:=@RegionAction; FRecordPicker.ShowPicker;
      end;
    finally Selector.Free; end;
  except on E:Exception do Notify('录屏失败：'+E.Message); end;
  FSelecting:=False;
end;
procedure TDesktopTools.LiveVideo(Sender:TObject);
var Selector:TScreenSelector; Image:TBitmap; R:TRect;
begin
  if FSelecting or FClosing then Exit;
  if FLive.Active then begin FLiveBar.Show; FLiveBar.BringToFront; Exit; end;
  if Assigned(FLivePicker) then begin FLivePicker.ShowPicker; Exit; end;
  FSelecting:=True;
  try
    Selector:=TScreenSelector.CreateSelector(smLive);
    try
      if Selector.Execute(R,Image)=caRegion then
      begin
        Image.Free; FLivePicker:=TRegionPicker.CreatePicker(R,'开始推流');
        FLivePicker.OnStart:=@StartPickedLive; FLivePicker.OnCancel:=@CancelPicker; FLivePicker.OnAction:=@RegionAction; FLivePicker.ShowPicker;
      end;
    finally Selector.Free; end;
  except on E:Exception do Notify('直播失败：'+E.Message); end;
  FSelecting:=False;
end;
procedure TDesktopTools.StartPickedRecord(Sender:TObject; const Bounds:TRect);
begin
  if FRecorder.Active or FClosing then Exit;
  try
    if not MediaFoundationAvailable then raise Exception.Create('系统缺少 Media Foundation，请在 Windows 可选功能中安装媒体功能包。');
    FRecordPicker.HidePicker; FRecordingBounds:=Bounds; FRecorder.Start(Bounds,FConfig);
    FRecordPicker.UpdateSession('00:00','暂停',True,True);
  except on E:Exception do begin FRecordPicker.ShowPicker; Notify('录屏失败：'+E.Message); end; end;
end;
procedure TDesktopTools.StartPickedLive(Sender:TObject; const Bounds:TRect);
begin
  if FLive.Active or FClosing then Exit;
  try
    if not MediaFoundationAvailable then raise Exception.Create('系统缺少 Media Foundation，请在 Windows 可选功能中安装媒体功能包。');
    FLivePicker.HidePicker; StartLive(Bounds);
  except on E:Exception do begin FLivePicker.ShowPicker; Notify('直播失败：'+E.Message); end; end;
end;
procedure TDesktopTools.CancelPicker(Sender:TObject);
var Picker:TRegionPicker;
begin
  Picker:=TRegionPicker(Sender);
  if Picker=FRecordPicker then FRecordPicker:=nil;
  if Picker=FLivePicker then FLivePicker:=nil;
  Picker.HidePicker; Picker.Release;
end;
procedure TDesktopTools.RegionAction(Sender:TObject; Command:TRegionCommand);
var Picker:TRegionPicker; IsLive:Boolean; Image:TBitmap; R:TRect; Path:UnicodeString;
begin
  Picker:=TRegionPicker(Sender); IsLive:=Picker=FLivePicker;
  case Command of
    rcPause:FRecorder.TogglePause;
    rcStop:if IsLive then StopLiveClicked(nil) else FRecorder.Stop;
    rcReselect:begin
      Picker.HidePicker; if IsLive then FLivePicker:=nil else FRecordPicker:=nil;
      try if IsLive then LiveVideo(nil) else RecordVideo(nil); finally Picker.Release; end;
    end;
    rcSnapshot:begin
      R:=Picker.Region; Image:=CaptureRectangle(R);
      try
        if FConfig.SaveScreenshotHistory then ArchiveScreenshot(Image,'');
        EditScreenshotAt(Image,Types.Point(R.Left,R.Top),@ScreenshotCommand);
      finally Image.Free; end;
    end;
    rcCopyURL:CopyURL(nil);
    rcOutputFolder:begin
      ForceDirectories(FConfig.RecordDir); Path:=UTF8Decode(FConfig.RecordDir);
      ShellExecuteW(0,'open',PWideChar(Path),nil,nil,SW_SHOWNORMAL);
    end;
    rcFileList:ShowLibrary(nil);
    rcSettings:begin EnsureWorkspace;if IsLive then FWorkspace.SelectToolPage(4)else FWorkspace.SelectToolPage(3);FWorkspace.Show;FWorkspace.BringToFront;WorkspacePageChanged(nil);end;
    rcCopyRegion:begin Image:=CaptureRectangle(Picker.Region);try Clipboard.Assign(Image);finally Image.Free;end;end;
    rcHideWorkspace:begin if FWorkspace<>nil then FWorkspace.Hide;RegisterKeys;end;
  end;
end;
procedure TDesktopTools.ShowRecordings(Sender:TObject);
begin
  ShowLibrary(Sender);
end;
procedure TDesktopTools.ShowLibrary(Sender:TObject);
var Excluded:string;
begin
  EnsureWorkspace;
  Excluded:=''; if FRecorder.Active then Excluded:=FRecorder.OutputFile;
  FWorkspace.ShowFiles(mkRecording,FConfig.RecordDir,Excluded,''); FWorkspace.Show; FWorkspace.BringToFront;
  WorkspacePageChanged(nil);
end;
procedure TDesktopTools.ShowSettings(Sender:TObject);
begin EnsureWorkspace; FWorkspace.SelectSettings; FWorkspace.Show; FWorkspace.BringToFront; WorkspacePageChanged(nil); end;
procedure TDesktopTools.EnsureWorkspace;
begin
  if FWorkspace<>nil then Exit;
  FWorkspace:=TClockSettingsForm.CreateSettings(nil,LoadConfig);
  FWorkspace.OnApply:=@WorkspaceApplied; FWorkspace.OnCancel:=@WorkspaceCancelled;
  FWorkspace.OnAdjust:=@WorkspaceAdjust; FWorkspace.OnPageChanged:=@WorkspacePageChanged;
  FWorkspace.OnHotkeyEditingChanged:=@WorkspaceHotkeyEditingChanged;
  FWorkspace.OnClose:=@WorkspaceClosed;
  FWorkspace.OnHide:=@WorkspacePageChanged;
end;
procedure TDesktopTools.WorkspaceApplied(Sender:TObject);
begin
  SaveConfig(FWorkspace.Value); SaveToolsConfig(FWorkspace.ToolsValue); Reload;
  if Assigned(FOnSettingsChanged) then FOnSettingsChanged(Self);
  WorkspacePageChanged(nil);
end;
procedure TDesktopTools.WorkspaceCancelled(Sender:TObject);
begin FWorkspace.Close; end;
procedure TDesktopTools.WorkspaceClosed(Sender:TObject; var CloseAction:TCloseAction);
begin
  FWorkspace:=nil;FHotkeyInputActive:=False;CloseAction:=caFree;
  if not FClosing then RegisterKeys;
end;
procedure TDesktopTools.WorkspacePageChanged(Sender:TObject);
var Excluded:string;
begin
  if FClosing then Exit;
  if(FWorkspace=nil)or not FWorkspace.Visible then begin SetHotkeyInputActive(False);Exit;end;
  if FWorkspace.IsFileView then
  begin
    Excluded:=''; if FRecorder.Active then Excluded:=FRecorder.OutputFile;
    FWorkspace.MediaList.Reload(FConfig.RecordDir,Excluded,FWorkspace.MediaList.CurrentFile);
  end;
  SetHotkeyInputActive(FWorkspace.EditingHotkey);
end;
procedure TDesktopTools.WorkspaceHotkeyEditingChanged(Sender:TObject);
begin SetHotkeyInputActive((FWorkspace<>nil)and FWorkspace.EditingHotkey);end;
procedure TDesktopTools.WorkspaceAdjust(Sender:TObject);
begin
  ConfigureClock(nil);
end;
procedure TDesktopTools.ConfigureClock(Sender:TObject);
begin EnsureWorkspace; FWorkspace.SelectClock(Services.Clocks.Selected); FWorkspace.Show; FWorkspace.BringToFront; WorkspacePageChanged(nil); end;
procedure TDesktopTools.ShowClocks(Sender:TObject);
begin ConfigureClock(Sender); end;
procedure TDesktopTools.StartLive(const Bounds:TRect);
begin
  FLive.Start(Bounds,FConfig); FLiveReady:=False;
  FLiveLabel.Caption:='正在启动直播…'; FURL.Clear; FCopyURL.Enabled:=False;
  if Assigned(FLivePicker) then FLivePicker.UpdateSession('正在启动','复制地址',False,True);
  FLiveBar.Show; FLiveBar.BringToFront;
end;
procedure TDesktopTools.PollLive;
var State,I:Integer; O:TJSONObject; A:TJSONArray;
begin
  State:=FLive.Poll; if State=0 then Exit;
  O:=FLive.Info;
  try
    if State<0 then begin Notify('直播失败：'+O.Get('error','未知错误')); StopLiveClicked(nil); Exit; end;
    if State=2 then
    begin
      if not FLiveReady then
      begin
        A:=O.Arrays['urls']; FURL.Clear;
        for I:=0 to A.Count-1 do FURL.Items.Add(A.Strings[I]);
        if FURL.Items.Count>0 then FURL.ItemIndex:=0;
        FCopyURL.Enabled:=FURL.Items.Count>0; FLiveReady:=True;
      end;
      FLiveLabel.Caption:=Format('直播中 · %d / %d 人观看',[O.Get('viewers',0),O.Get('maxViewers',10)]);
      if Assigned(FLivePicker) then FLivePicker.UpdateSession(Format('%d 人观看',[O.Get('viewers',0)]),'复制地址',True,True);
    end;
  finally O.Free; end;
end;
procedure TDesktopTools.Poll;
var S:string; Seconds:QWord;
begin
  FRecorder.Poll; Seconds:=FRecorder.ElapsedMS div 1000;
  case FRecorder.State of
    rsRecording:S:='● 录制中'; rsPaused:S:='已暂停'; rsPausing:S:='正在暂停…';
    rsStopping,rsFinishing:S:='正在保存…'; else S:='录屏';
  end;
  FRecordLabel.Caption:=S+' · '+Format('%.2d:%.2d',[Seconds div 60,Seconds mod 60]);
  if FRecorder.State=rsPaused then FPause.Caption:='继续' else FPause.Caption:='暂停';
  FPause.Enabled:=FRecorder.State in [rsRecording,rsPaused];
  FStop.Enabled:=FRecorder.State in [rsRecording,rsPausing,rsPaused];
  if not FClosing and Assigned(FRecordPicker)and FRecorder.Active then
    FRecordPicker.UpdateSession(S+' '+Format('%.2d:%.2d',[Seconds div 60,Seconds mod 60]),FPause.Caption,FPause.Enabled,FStop.Enabled);
  if FRecorder.State<>FPreviousState then
  begin
    if FRecorder.State=rsIdle then
    begin
      FRecordBar.Hide; FreeAndNil(FRecordFrame); Notify('录屏已保存：'+FRecorder.OutputFile);
      if Assigned(FRecordPicker) then FRecordPicker.HidePicker;
      EnsureWorkspace;
      try
        FWorkspace.MediaList.AddCompleted(FRecorder.OutputFile,FRecorder.ElapsedMS,FRecordingBounds.Right-FRecordingBounds.Left,FRecordingBounds.Bottom-FRecordingBounds.Top);
        if not FClosing then
        begin
          FWorkspace.ShowFiles(mkRecording,FConfig.RecordDir,'',FRecorder.OutputFile); FWorkspace.Show; FWorkspace.BringToFront;
          WorkspacePageChanged(nil);
        end;
      except on E:Exception do Notify('录像已保存，但列表更新失败：'+E.Message); end;
    end;
    if FRecorder.State=rsError then
    begin FRecordBar.Hide; FreeAndNil(FRecordFrame); if Assigned(FRecordPicker) then FRecordPicker.ShowPicker; Notify(FRecorder.ErrorText); end;
    FPreviousState:=FRecorder.State;
  end;
  PollOCR; PollLive;
end;
procedure TDesktopTools.PauseClicked(Sender:TObject);
begin FRecorder.TogglePause; end;
procedure TDesktopTools.StopClicked(Sender:TObject);
begin FRecorder.Stop; end;
procedure TDesktopTools.StopLiveClicked(Sender:TObject);
begin
  FLive.Stop; FLiveReady:=False; FLiveBar.Hide; FreeAndNil(FLiveFrame);
  if Assigned(FLivePicker)and not FClosing then FLivePicker.ShowPicker;
end;
procedure TDesktopTools.CopyURL(Sender:TObject);
begin if FURL.Text<>'' then Clipboard.AsText:=FURL.Text; end;
procedure TDesktopTools.CopyText(Sender:TObject);
begin Clipboard.AsText:=FOcrMemo.Text; end;
procedure TDesktopTools.MoveBar(Sender:TObject; Button:TMouseButton; Shift:TShiftState; X,Y:Integer);
var Form:TCustomForm;
begin
  if Button<>mbLeft then Exit; Form:=GetParentForm(TControl(Sender));
  SetCaptureControl(nil); Windows.ReleaseCapture; SendMessage(Form.Handle,WM_NCLBUTTONDOWN,HTCAPTION,0);
end;
procedure TDesktopTools.CloseBar(Sender:TObject; var Action:TCloseAction);
begin Action:=caHide; end;
procedure TDesktopTools.HideLive(Sender:TObject);
begin FLiveBar.Hide; end;
procedure TDesktopTools.PrepareQuit;
begin
  FClosing:=True; if Assigned(FRecordPicker) then FRecordPicker.HidePicker;
  if Assigned(FLivePicker) then FLivePicker.HidePicker; FRecorder.Stop; StopLiveClicked(nil);
end;
function TDesktopTools.BusySaving:Boolean;
begin Result:=FRecorder.Active; end;
end.
