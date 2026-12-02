unit MainForm;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses
  Classes, SysUtils, Math, DateUtils, Windows, Types, Forms, Controls,
  Graphics, ExtCtrls, StdCtrls, Spin, Menus, Dialogs, ComCtrls, LCLType, LCLIntf, LMessages,
  WorkClock, AppConfig, DesktopHost, CompositionRenderer;

type
  TCountdownForm = class(TForm)
  private
    FConfig: TClockConfig;
    FTimer: TTimer;
    FTray: TTrayIcon;
    FMenu: TPopupMenu;
    FSave, FSettings, FCancel: TButton;
    FHost: HWND;
    FRequestEvent: THandle;
    FEditing, FDragging, FBoot, FQuitting, FSettingsOpen: Boolean;
    FDragPoint, FDragOrigin: TPoint;
    FNextHealthCheck, FNextTrayUpdate: QWord;
    FEditOpacity: Integer;
    FOpacitySlider: TTrackBar;
    FOpacityLabel: TLabel;
    FInfo: TShiftInfo;
    FComposition: TCompositionRenderer;
    FFrame: TBitmap;
    FRenderError: string;
    procedure Tick(Sender: TObject);
    procedure PaintCard(Sender: TObject);
    procedure DrawCard(DrawCanvas: TCanvas);
    procedure PresentDesktop;
    procedure OpacityChanged(Sender: TObject);
    function ContentHeight: Integer;
    function CardHeight: Integer;
    procedure MouseDownCard(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure MouseMoveCard(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure MouseUpCard(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure KeyDownCard(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure BeginEdit(Sender: TObject);
    procedure SavePosition(Sender: TObject);
    procedure CancelEdit(Sender: TObject);
    procedure OpenSettings(Sender: TObject);
    procedure QuitApp(Sender: TObject);
    procedure CloseCard(Sender: TObject; var CloseAction: TCloseAction);
    procedure ApplyRegion;
    procedure RefreshClock;
    procedure UpdateButtons;
    function AttachToDesktop: Boolean;
    procedure TrayMessage(const AText: string);
    procedure AddMenu(const AText: string; Handler: TNotifyEvent);
  protected
    procedure WndProc(var Message: TLMessage); override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure ExportPreview(const Path: string);
  end;

var CountdownForm: TCountdownForm;

implementation

const
  CardWidth = 360;
  CBackground = $00251B11;
  CBorder = $0050402D;
  CText = $00FFFAF5;
  CMuted = $00C4B5A3;
  CAccent = $00C4E89C;

type
  TScheduleDialog = class(TForm)
  private
    FStartHour, FStartMin, FEndHour, FEndMin: TSpinEdit;
    FShowTitle, FShowProgress: TCheckBox;
    FError: TLabel;
    procedure Accept(Sender: TObject);
    procedure LabelAt(const S: string; X, Y, Size: Integer; Bold: Boolean = False);
    function TimeSpin(X, Y, MaxVal, Value: Integer): TSpinEdit;
  public
    constructor CreateSchedule(AOwner: TComponent; const Config: TClockConfig);
    function StartMinute: Integer;
    function EndMinute: Integer;
    function TitleVisible: Boolean;
    function ProgressVisible: Boolean;
  end;

procedure TScheduleDialog.LabelAt(const S: string; X, Y, Size: Integer; Bold: Boolean);
var L: TLabel;
begin
  L := TLabel.Create(Self);
  L.Parent := Self;
  L.Caption := S;
  L.SetBounds(X, Y, 430, 30);
  L.Font.Size := Size;
  if Bold then L.Font.Style := [fsBold];
end;

function TScheduleDialog.TimeSpin(X, Y, MaxVal, Value: Integer): TSpinEdit;
begin
  Result := TSpinEdit.Create(Self);
  Result.Parent := Self;
  Result.SetBounds(X, Y, 88, 38);
  Result.MinValue := 0;
  Result.MaxValue := MaxVal;
  Result.Value := Value;
  Result.Font.Size := 15;
end;

constructor TScheduleDialog.CreateSchedule(AOwner: TComponent; const Config: TClockConfig);
var B: TButton;
begin
  inherited CreateNew(AOwner);
  Caption := '倒计时设置';
  BorderStyle := bsDialog;
  ShowInTaskBar := stAlways;
  Position := poScreenCenter;
  Font.Name := 'Microsoft YaHei UI';
  Font.Size := 10;
  Color := $00F8F7F4;
  ClientWidth := 460;
  ClientHeight := 458;
  LabelAt('让下班，变得看得见。', 28, 22, 18, True);
  LabelAt('设置每天的工作时段和卡片显示内容。', 28, 62, 10);
  LabelAt('上班时间', 28, 112, 11, True);
  LabelAt('下班时间', 248, 112, 11, True);
  FStartHour := TimeSpin(28, 148, 23, Config.StartMinute div 60);
  LabelAt(':', 122, 150, 17);
  FStartMin := TimeSpin(140, 148, 59, Config.StartMinute mod 60);
  FEndHour := TimeSpin(248, 148, 23, Config.EndMinute div 60);
  LabelAt(':', 342, 150, 17);
  FEndMin := TimeSpin(360, 148, 59, Config.EndMinute mod 60);
  FStartHour.Hint := '上班小时（0 至 23）';
  FStartMin.Hint := '上班分钟（0 至 59）';
  FEndHour.Hint := '下班小时（0 至 23）';
  FEndMin.Hint := '下班分钟（0 至 59）';
  ShowHint := True;
  LabelAt('采用 24 小时制；下班早于上班时，按跨午夜班次计算。', 28, 208, 9);
  LabelAt('每天重复，包括周末。位置请在卡片上拖拽后另行保存。', 28, 234, 9);
  LabelAt('卡片显示', 28, 270, 11, True);
  FShowTitle := TCheckBox.Create(Self);
  FShowTitle.Parent := Self;
  FShowTitle.Caption := '显示标题（下班倒计时）';
  FShowTitle.SetBounds(28, 302, 400, 24);
  FShowTitle.Checked := Config.ShowTitle;
  FShowProgress := TCheckBox.Create(Self);
  FShowProgress.Parent := Self;
  FShowProgress.Caption := '显示工作进度（百分比和进度条）';
  FShowProgress.SetBounds(28, 332, 400, 24);
  FShowProgress.Checked := Config.ShowProgress;
  FError := TLabel.Create(Self);
  FError.Parent := Self;
  FError.SetBounds(28, 366, 410, 22);
  FError.Font.Color := clRed;
  B := TButton.Create(Self);
  B.Parent := Self;
  B.SetBounds(28, 400, 142, 36);
  B.Caption := '仅调整桌面位置';
  B.ModalResult := mrRetry;
  B := TButton.Create(Self);
  B.Parent := Self;
  B.SetBounds(196, 400, 102, 36);
  B.Caption := '取消';
  B.Cancel := True;
  B.ModalResult := mrCancel;
  B := TButton.Create(Self);
  B.Parent := Self;
  B.SetBounds(314, 400, 118, 36);
  B.Caption := '保存设置';
  B.Default := True;
  B.OnClick := @Accept;
  ActiveControl := FStartHour;
end;

function TScheduleDialog.StartMinute: Integer;
begin
  Result := FStartHour.Value * 60 + FStartMin.Value;
end;

function TScheduleDialog.EndMinute: Integer;
begin
  Result := FEndHour.Value * 60 + FEndMin.Value;
end;

function TScheduleDialog.TitleVisible: Boolean;
begin
  Result := FShowTitle.Checked;
end;

function TScheduleDialog.ProgressVisible: Boolean;
begin
  Result := FShowProgress.Checked;
end;

procedure TScheduleDialog.Accept(Sender: TObject);
begin
  if StartMinute = EndMinute then
  begin
    FError.Caption := '上下班时间不能相同，请重新设置。';
    Exit;
  end;
  ModalResult := mrOK;
end;

constructor TCountdownForm.Create(AOwner: TComponent);
begin
  inherited CreateNew(AOwner);
  Caption := '下班倒计时';
  BorderStyle := bsNone;
  ShowInTaskBar := stNever;
  Position := poDesigned;
  Scaled := False;
  DoubleBuffered := True;
  Color := CBackground;
  Font.Name := 'Microsoft YaHei UI';
  ClientWidth := CardWidth;
  ClientHeight := CardHeight;
  KeyPreview := True;
  OnPaint := @PaintCard;
  OnMouseDown := @MouseDownCard;
  OnMouseMove := @MouseMoveCard;
  OnMouseUp := @MouseUpCard;
  OnKeyDown := @KeyDownCard;
  OnDblClick := @OpenSettings;
  OnClose := @CloseCard;
  FConfig := LoadConfig;
  FEditOpacity := FConfig.OpacityPercent;
  FFrame := TBitmap.Create;
  FFrame.SetSize(CardWidth, CardHeight);
  FRequestEvent := CreateEvent(nil, False, False,
    'Local\OffWorkCountdown.OpenSettings.v1');
  if not FConfig.HasPosition then
  begin
    FConfig.X := Screen.WorkAreaRect.Right - CardWidth - 48;
    FConfig.Y := Screen.WorkAreaRect.Top + 80;
  end;
  KeepOnScreen(FConfig.X, FConfig.Y, CardWidth, CardHeight);
  SetBounds(FConfig.X, FConfig.Y, CardWidth, CardHeight);
  FMenu := TPopupMenu.Create(Self);
  AddMenu('设置…', @OpenSettings);
  AddMenu('调整位置（拖拽）', @BeginEdit);
  AddMenu('-', nil);
  AddMenu('退出', @QuitApp);
  PopupMenu := FMenu;
  FSave := TButton.Create(Self);
  FSave.Parent := Self;
  FSave.Caption := '保存';
  FSave.OnClick := @SavePosition;
  FSettings := TButton.Create(Self);
  FSettings.Parent := Self;
  FSettings.Caption := '设置';
  FSettings.OnClick := @OpenSettings;
  FCancel := TButton.Create(Self);
  FCancel.Parent := Self;
  FCancel.Caption := '取消';
  FCancel.OnClick := @CancelEdit;
  FOpacityLabel := TLabel.Create(Self);
  FOpacityLabel.Parent := Self;
  FOpacityLabel.Font.Color := CMuted;
  FOpacityLabel.Font.Size := 9;
  FOpacitySlider := TTrackBar.Create(Self);
  FOpacitySlider.Parent := Self;
  FOpacitySlider.Min := 40;
  FOpacitySlider.Max := 100;
  FOpacitySlider.Position := FEditOpacity;
  FOpacitySlider.Frequency := 10;
  FOpacitySlider.TickStyle := tsNone;
  FOpacitySlider.LineSize := 1;
  FOpacitySlider.PageSize := 5;
  FOpacitySlider.OnChange := @OpacityChanged;
  FTray := TTrayIcon.Create(Self);
  FTray.Icon.LoadFromResourceName(HInstance, 'MAINICON');
  Application.Icon.Assign(FTray.Icon);
  FTray.PopupMenu := FMenu;
  FTray.Hint := '下班倒计时 · 双击设置 / 右键调整位置';
  FTray.OnDblClick := @OpenSettings;
  FTray.Visible := not (FindCmdLineSwitch('preview') or FindCmdLineSwitch('-preview'));
  FBoot := True;
  FTimer := TTimer.Create(Self);
  FTimer.Interval := 100;
  FTimer.OnTimer := @Tick;
  RefreshClock;
end;

destructor TCountdownForm.Destroy;
begin
  FTray.Visible := False;
  FreeAndNil(FComposition);
  FFrame.Free;
  if FRequestEvent <> 0 then CloseHandle(FRequestEvent);
  inherited Destroy;
end;

procedure TCountdownForm.AddMenu(const AText: string; Handler: TNotifyEvent);
var Item: TMenuItem;
begin
  Item := TMenuItem.Create(FMenu);
  Item.Caption := AText;
  Item.OnClick := Handler;
  FMenu.Items.Add(Item);
end;

procedure TCountdownForm.ApplyRegion;
begin
  SetWindowRgn(Handle, CreateRoundRectRgn(0, 0, CardWidth + 1,
    CardHeight + 1, 28, 28), True);
  Windows.SetProp(Handle, 'OffWorkCountdown.Widget', 1);
end;

function TCountdownForm.ContentHeight: Integer;
begin
  Result := 176;
  if FConfig.ShowTitle then Inc(Result, 28);
  if FConfig.ShowProgress then Inc(Result, 32);
end;

function TCountdownForm.CardHeight: Integer;
begin
  Result := ContentHeight;
  if FEditing then Inc(Result, 110);
end;

procedure TCountdownForm.OpacityChanged(Sender: TObject);
begin
  if not FEditing then Exit;
  FEditOpacity := FOpacitySlider.Position;
  FOpacityLabel.Caption := Format('不透明度 %d%%', [FEditOpacity]);
  SetWidgetOpacity(Handle, FEditOpacity);
end;

procedure TCountdownForm.WndProc(var Message: TLMessage);
var P: TPoint;
begin
  inherited WndProc(Message);
  if (Message.Msg = LM_NCHITTEST) and FEditing and not FSettingsOpen then
  begin
    GetCursorPos(P);
    Windows.ScreenToClient(Handle, P);
    if (P.Y >= 0) and (P.Y < ContentHeight + 22) then Message.Result := HTCAPTION;
  end;
end;

procedure TCountdownForm.UpdateButtons;
begin
  FSave.Visible := FEditing;
  FSettings.Visible := FEditing;
  FCancel.Visible := FEditing and FConfig.Docked;
  FOpacitySlider.Visible := FEditing;
  FOpacityLabel.Visible := FEditing;
  FSettings.SetBounds(24, CardHeight - 42, 64, 28);
  FCancel.SetBounds(100, CardHeight - 42, 64, 28);
  FSave.SetBounds(CardWidth - 108, CardHeight - 42, 84, 28);
  FOpacityLabel.SetBounds(24, ContentHeight + 34, 100, 22);
  FOpacitySlider.SetBounds(126, ContentHeight + 28, CardWidth - 150, 30);
  FOpacityLabel.Caption := Format('不透明度 %d%%', [FEditOpacity]);
  if FEditing then Cursor := crSizeAll else Cursor := crDefault;
  Invalidate;
end;

procedure TCountdownForm.Tick(Sender: TObject);
begin
  if FBoot then
  begin
    FBoot := False;
    FTimer.Interval := 33;
    Show;
    ApplyRegion;
    if FConfig.Docked then
    begin
      if not AttachToDesktop then
      begin
        BeginEdit(nil);
        TrayMessage('桌面层暂不可用，已切换为可拖拽模式。可稍后再次保存。');
      end;
    end
    else
    begin
      BeginEdit(nil);
      if not FConfig.HasPosition then OpenSettings(nil);
    end;
  end;
  RefreshClock;
  if (FRequestEvent <> 0) and
     (WaitForSingleObject(FRequestEvent, 0) = WAIT_OBJECT_0) and not FSettingsOpen then
    OpenSettings(nil);
  if (GetTickCount64 >= FNextHealthCheck) and not FEditing and not FSettingsOpen then
  begin
    FNextHealthCheck := GetTickCount64 + 5000;
    if not IsWindow(FHost) or not IsWindow(Handle) or
       (GetParent(Handle) <> FHost) then
    begin
      if not IsWindow(Handle) then RecreateWnd(Self);
      if not AttachToDesktop then
      begin
        BeginEdit(nil);
        TrayMessage('桌面环境发生变化，暂时恢复为调整模式。请重新保存位置。');
      end;
    end;
    MaintainDesktopOrder(Handle, FHost);
  end;
end;

procedure TCountdownForm.RefreshClock;
var OldState: TWorkState;
begin
  OldState := FInfo.State;
  FInfo := CalculateShift(Now, FConfig.StartMinute, FConfig.EndMinute);
  if (OldState = ssWorking) and (FInfo.State = ssFinished) then
    TrayMessage('今天辛苦了，下班时间到！');
  if GetTickCount64 >= FNextTrayUpdate then
  begin
    FNextTrayUpdate := GetTickCount64 + 1000;
    FTray.Hint := UTF8String('下班倒计时 ') + CountdownText(FInfo.RemainingSeconds) +
      UTF8String(' · 双击设置 / 右键调整');
  end;
  Invalidate;
  if not FEditing and (FComposition <> nil) then
    try
      PresentDesktop;
    except
      on E: Exception do
      begin
        BeginEdit(nil);
        TrayMessage('桌面画面更新失败，已恢复为可见的调整模式。' + E.Message);
      end;
    end;
end;

procedure TCountdownForm.PaintCard(Sender: TObject);
begin
  DrawCard(Canvas);
end;

procedure TCountdownForm.PresentDesktop;
begin
  FFrame.SetSize(CardWidth, CardHeight);
  DrawCard(FFrame.Canvas);
  FComposition.Present(FFrame.Canvas.Handle);
  Windows.SetProp(Handle, 'OffWorkCountdown.CommittedFrames', THandle(FComposition.Frames));
end;

procedure TCountdownForm.ExportPreview(const Path: string);
var Png: TPortableNetworkGraphic;
begin
  FConfig.ShowTitle := FindCmdLineSwitch('show-title') or FindCmdLineSwitch('-show-title');
  FConfig.ShowProgress := FindCmdLineSwitch('show-progress') or FindCmdLineSwitch('-show-progress');
  FFrame.SetSize(CardWidth, CardHeight);
  DrawCard(FFrame.Canvas);
  Png := TPortableNetworkGraphic.Create;
  try
    Png.Assign(FFrame);
    Png.SaveToFile(Path);
  finally
    Png.Free;
  end;
end;

procedure TCountdownForm.DrawCard(DrawCanvas: TCanvas);
var Badge, Heading, ScheduleEnd, MainTime, Millis, ProgressText: string;
  BarWidth, TitleOffset, ProgressOffset, MainY, RuleY: Integer;
  procedure TextAt(X, Y, Size: Integer; const S: string; AColor: TColor;
    Bold: Boolean = False; const Name: string = 'Microsoft YaHei UI');
  begin
    DrawCanvas.Font.Name := Name;
    DrawCanvas.Font.Size := Size;
    DrawCanvas.Font.Color := AColor;
    if Bold then DrawCanvas.Font.Style := [fsBold] else DrawCanvas.Font.Style := [];
    DrawCanvas.Brush.Style := bsClear;
    DrawCanvas.TextOut(X, Y, S);
    DrawCanvas.Brush.Style := bsSolid;
  end;
begin
  TitleOffset := 0;
  ProgressOffset := 0;
  if FConfig.ShowTitle then TitleOffset := 28;
  if FConfig.ShowProgress then ProgressOffset := 32;
  MainY := 52 + TitleOffset;
  RuleY := 125 + TitleOffset + ProgressOffset;
  DrawCanvas.Brush.Color := CBackground;
  DrawCanvas.FillRect(Rect(0, 0, CardWidth, CardHeight));
  DrawCanvas.Pen.Color := CBorder;
  DrawCanvas.RoundRect(0, 0, CardWidth, CardHeight, 28, 28);
  if FConfig.ShowTitle then
    TextAt(24, 20, 10, '下班倒计时', CText, True);
  case FInfo.State of
    ssBefore: begin Badge := '待上班'; Heading := '距离下班'; end;
    ssWorking: begin Badge := '上班中'; Heading := '距离下班'; end;
    ssFinished: begin Badge := '已下班'; Heading := '今天辛苦了'; end;
  end;
  TextAt(24, 22 + TitleOffset, 9, Heading, CMuted);
  DrawCanvas.Brush.Color := $00383D20;
  DrawCanvas.Pen.Color := $00383D20;
  DrawCanvas.RoundRect(CardWidth - 96, 18, CardWidth - 24, 44, 12, 12);
  DrawCanvas.Brush.Color := CAccent;
  DrawCanvas.Pen.Color := CAccent;
  DrawCanvas.Ellipse(CardWidth - 85, 29, CardWidth - 81, 33);
  TextAt(CardWidth - 75, 23, 8, Badge, CAccent);
  MainTime := CountdownText(FInfo.RemainingMilliseconds div 1000);
  Millis := Format('.%.3d', [FInfo.RemainingMilliseconds mod 1000]);
  TextAt(20, MainY, 38, MainTime, CText, True, 'Consolas');
  TextAt(266, MainY + 23, 16, Millis, CAccent, False, 'Consolas');
  if FConfig.ShowProgress then
  begin
    TextAt(24, 114 + TitleOffset, 8, '今日进度', CMuted);
    ProgressText := IntToStr(Round(FInfo.Progress * 100)) + '%';
    TextAt(304, 114 + TitleOffset, 8, ProgressText, CAccent);
    DrawCanvas.Brush.Color := $00473A29;
    DrawCanvas.Pen.Color := $00473A29;
    DrawCanvas.RoundRect(24, 137 + TitleOffset, CardWidth - 24,
      141 + TitleOffset, 4, 4);
    BarWidth := Round((CardWidth - 48) * FInfo.Progress);
    if BarWidth > 2 then
    begin
      DrawCanvas.Brush.Color := CAccent;
      DrawCanvas.Pen.Color := CAccent;
      DrawCanvas.RoundRect(24, 137 + TitleOffset, 24 + BarWidth,
        141 + TitleOffset, 4, 4);
    end;
  end;
  DrawCanvas.Pen.Color := $00473A29;
  DrawCanvas.Line(24, RuleY, CardWidth - 24, RuleY);
  TextAt(24, RuleY + 15, 8, MinuteText(FConfig.StartMinute) + UTF8String(' 上班'), CMuted);
  ScheduleEnd := MinuteText(FConfig.EndMinute) + UTF8String(' 下班');
  if FConfig.EndMinute < FConfig.StartMinute then ScheduleEnd := UTF8String('次日 ') + ScheduleEnd;
  DrawCanvas.Font.Name := 'Microsoft YaHei UI';
  DrawCanvas.Font.Size := 8;
  DrawCanvas.Font.Style := [];
  TextAt(CardWidth - 24 - DrawCanvas.TextWidth(ScheduleEnd), RuleY + 15, 8,
    ScheduleEnd, CMuted);
  if FEditing then
    TextAt(24, ContentHeight + 4, 8, '拖动定位 · Enter 保存 · Esc 取消', CMuted);
end;

procedure TCountdownForm.MouseDownCard(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if (Button <> mbLeft) or not FEditing then Exit;
  FDragging := True;
  GetCursorPos(FDragPoint);
  FDragOrigin := Point(Left, Top);
  MouseCapture := True;
end;

procedure TCountdownForm.MouseMoveCard(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var P: TPoint; NX, NY: Integer;
begin
  if not FDragging then Exit;
  GetCursorPos(P);
  NX := FDragOrigin.X + P.X - FDragPoint.X;
  NY := FDragOrigin.Y + P.Y - FDragPoint.Y;
  SetBounds(NX, NY, CardWidth, CardHeight);
end;

procedure TCountdownForm.MouseUpCard(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var NX, NY: Integer;
begin
  if not FDragging then Exit;
  FDragging := False;
  MouseCapture := False;
  NX := Left;
  NY := Top;
  KeepOnScreen(NX, NY, CardWidth, CardHeight);
  SetBounds(NX, NY, CardWidth, CardHeight);
end;

procedure TCountdownForm.KeyDownCard(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if not FEditing then Exit;
  if Key = VK_RETURN then begin SavePosition(nil); Key := 0; end
  else if Key = VK_ESCAPE then begin CancelEdit(nil); Key := 0; end;
end;

procedure TCountdownForm.BeginEdit(Sender: TObject);
var R: TRect; X, Y: Integer;
begin
  if FEditing then begin BringToFront; Exit; end;
  if IsWindow(Handle) then
  begin
    GetWindowRect(Handle, R);
    X := R.Left;
    Y := R.Top;
  end
  else begin X := FConfig.X; Y := FConfig.Y; end;
  FEditing := True;
  FEditOpacity := FConfig.OpacityPercent;
  FOpacitySlider.Position := FEditOpacity;
  KeepOnScreen(X, Y, CardWidth, CardHeight);
  FreeAndNil(FComposition);
  Windows.RemoveProp(Handle, 'OffWorkCountdown.CommittedFrames');
  FHost := 0;
  FloatWindow(Handle, X, Y, CardWidth, CardHeight);
  SetWidgetOpacity(Handle, FEditOpacity);
  // Synchronize LCL coordinates after changing the native parent.
  SetBounds(X, Y, CardWidth, CardHeight);
  ApplyRegion;
  UpdateButtons;
  BringToFront;
end;

function TCountdownForm.AttachToDesktop: Boolean;
begin
  FRenderError := '';
  FreeAndNil(FComposition);
  FEditing := False;
  FHost := FindWallpaperHost;
  KeepOnScreen(FConfig.X, FConfig.Y, CardWidth, CardHeight);
  Result := EmbedWindow(Handle, FHost, FConfig.X, FConfig.Y, CardWidth, CardHeight,
    FConfig.OpacityPercent);
  if Result then
  begin
    FEditing := False;
    ApplyRegion;
    UpdateButtons;
    Repaint;
    try
      FComposition := TCompositionRenderer.Create(Handle, CardWidth, CardHeight);
      PresentDesktop;
    except
      on E: Exception do
      begin
        FRenderError := E.Message;
        BeginEdit(nil);
        Result := False;
      end;
    end;
  end;
end;

procedure TCountdownForm.SavePosition(Sender: TObject);
var OldConfig: TClockConfig; R: TRect;
begin
  if not FEditing then Exit;
  OldConfig := FConfig;
  GetWindowRect(Handle, R);
  FConfig.X := R.Left;
  FConfig.Y := R.Top;
  FConfig.HasPosition := True;
  FConfig.Docked := True;
  FConfig.OpacityPercent := FEditOpacity;
  if not AttachToDesktop then
  begin
    FConfig := OldConfig;
    BeginEdit(nil);
    MessageDlg('暂时无法嵌入桌面', '没有找到可用的 Windows 壁纸层。' + LineEnding +
      '请确认资源管理器正在运行，稍后再点“保存并嵌入桌面”。' +
      LineEnding + FRenderError, mtWarning, [mbOK], 0);
    Exit;
  end;
  try
    SaveConfig(FConfig);
  except
    on E: Exception do
    begin
      FConfig := OldConfig;
      BeginEdit(nil);
      MessageDlg('保存失败', E.Message, mtError, [mbOK], 0);
    end;
  end;
end;

procedure TCountdownForm.CancelEdit(Sender: TObject);
begin
  if FEditing and FConfig.Docked then
  begin
    if not AttachToDesktop then TrayMessage('桌面层暂不可用，请稍后再次保存。');
  end;
end;

procedure TCountdownForm.OpenSettings(Sender: TObject);
var D: TScheduleDialog; NewConfig: TClockConfig; DialogResult: Integer;
begin
  if FSettingsOpen then Exit;
  FSettingsOpen := True;
  D := TScheduleDialog.CreateSchedule(Self, FConfig);
  try
    DialogResult := D.ShowModal;
    if DialogResult = mrOK then
    begin
      NewConfig := FConfig;
      NewConfig.StartMinute := D.StartMinute;
      NewConfig.EndMinute := D.EndMinute;
      NewConfig.ShowTitle := D.TitleVisible;
      NewConfig.ShowProgress := D.ProgressVisible;
      try
        SaveConfig(NewConfig);
        FConfig := NewConfig;
        if FEditing then
        begin
          SetBounds(Left, Top, CardWidth, CardHeight);
          ApplyRegion;
          UpdateButtons;
        end
        else if not AttachToDesktop then
          BeginEdit(nil);
        // Refresh without triggering a false shift-complete notification.
        FInfo := CalculateShift(Now, FConfig.StartMinute, FConfig.EndMinute);
        RefreshClock;
      except
        on E: Exception do MessageDlg('时间保存失败', E.Message, mtError, [mbOK], 0);
      end;
    end;
  finally
    D.Free;
    FSettingsOpen := False;
  end;
  if DialogResult = mrRetry then BeginEdit(nil);
end;

procedure TCountdownForm.TrayMessage(const AText: string);
begin
  FTray.BalloonTitle := '下班倒计时';
  FTray.BalloonHint := AText;
  FTray.BalloonFlags := bfInfo;
  FTray.ShowBalloonHint;
end;

procedure TCountdownForm.CloseCard(Sender: TObject; var CloseAction: TCloseAction);
begin
  if FQuitting then CloseAction := caFree
  else
  begin
    CloseAction := caNone;
    if FEditing then CancelEdit(nil);
  end;
end;

procedure TCountdownForm.QuitApp(Sender: TObject);
begin
  FQuitting := True;
  FTimer.Enabled := False;
  FreeAndNil(FComposition);
  FTray.Visible := False;
  // Detach our window before shutdown; wallpaper and desktop icons are untouched.
  if FHost <> 0 then Windows.SetParent(Handle, 0);
  Application.Terminate;
end;

end.
