unit MainForm;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses
  Classes, SysUtils, Math, DateUtils, Windows, Types, Forms, Controls,
  Graphics, ExtCtrls, StdCtrls, Spin, Menus, Dialogs, ComCtrls, LCLType, LCLIntf, LMessages,
  WorkClock, AppConfig, DesktopHost, CompositionRenderer, CardRenderer, SettingsDialog;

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
    FClockTime: TDateTime;
    FComposition: TCompositionRenderer;
    FFrame: TBitmap;
    FRenderError: string;
    procedure Tick(Sender: TObject);
    procedure PaintCard(Sender: TObject);
    procedure DrawCard(DrawCanvas: TCanvas);
    procedure PresentDesktop;
    procedure OpacityChanged(Sender: TObject);
    function ContentHeight: Integer;
    function CardWidth: Integer;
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
  CBackground = $00251B11;
  CBorder = $0050402D;
  CText = $00FFFAF5;
  CMuted = $00C4B5A3;
  CAccent = $00C4E89C;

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
var W: Integer;
begin
  WidgetSize(FConfig, W, Result);
end;

function TCountdownForm.CardWidth: Integer;
var H: Integer;
begin
  WidgetSize(FConfig, Result, H);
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
  FClockTime := Now;
  FInfo := CalculateSchedule(FClockTime, ConfigSchedule(FConfig));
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
  FTimer.Enabled := False;
  FConfig.ShowTitle := FindCmdLineSwitch('show-title') or FindCmdLineSwitch('-show-title');
  FConfig.ShowProgress := FindCmdLineSwitch('show-progress') or FindCmdLineSwitch('-show-progress');
  if FindCmdLineSwitch('-layout0') then FConfig.LayoutStyle := 0;
  if FindCmdLineSwitch('-layout1') then FConfig.LayoutStyle := 1;
  if FindCmdLineSwitch('-layout2') then FConfig.LayoutStyle := 2;
  if FindCmdLineSwitch('-analog') then FConfig.ShowAnalog := True;
  if FindCmdLineSwitch('-sample') then
  begin
    FConfig.StartMinute := 540; FConfig.EndMinute := 1080;
    FConfig.MorningMinutes := 180; FConfig.AfternoonMinutes := 300;
    FConfig.DailyPayCents := 30000; FConfig.WorkDaysMask := 127;
    FConfig.StartLabel := '上班'; FConfig.EndLabel := '下班'; FConfig.IncomeLabel := '收入';
    FConfig.CurrencyText := ''; FConfig.TitleText := ''; FConfig.HeadingText := ''; FConfig.BadgeText := '';
    FClockTime := EncodeDate(2026, 12, 2) + EncodeTime(15, 35, 42, 253);
    FInfo := CalculateSchedule(FClockTime, ConfigSchedule(FConfig));
  end;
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
begin
  RenderCard(DrawCanvas, FConfig, FInfo, FClockTime, FEditing);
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
var D: TClockSettingsForm; NewConfig: TClockConfig; DialogResult: Integer;
begin
  if FSettingsOpen then Exit;
  FSettingsOpen := True;
  D := TClockSettingsForm.CreateSettings(Self, FConfig);
  try
    DialogResult := D.ShowModal;
    if DialogResult = mrOK then
    begin
      NewConfig := D.Value;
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
        FClockTime := Now;
        FInfo := CalculateSchedule(FClockTime, ConfigSchedule(FConfig));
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
