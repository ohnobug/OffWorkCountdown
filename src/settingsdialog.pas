unit SettingsDialog;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses Classes, SysUtils, Math, DateUtils, Windows, Forms, Controls, Graphics, StdCtrls,
  ComCtrls, ExtCtrls, Spin, Types, Dialogs, ShellAPI, LCLType, AppConfig, WorkClock, CardRenderer, ToolsConfig, RecordingListForm, RecordingLibrary;

type
  TClockSettingsForm = class(TForm)
  private
    FValue: TClockConfig;
    FStart, FEnd, FLunchStart: TEdit;
    FLunchH, FLunchM: TSpinEdit;
    FPay: TFloatSpinEdit;
    FDays: array[0..6] of TCheckBox;
    FDigital, FAnalog, FIncome, FProgress, FTitle: TCheckBox;
    FLayout: TComboBox;
    FLabels: array[0..6] of TEdit;
    FSummary, FError: TLabel;
    FPreview: TPaintBox;
    FReady: Boolean;
    FTools:TDesktopToolsConfig;
    FShotKey,FRecordKey,FLiveKey,FShotDir,FRecordDir:TEdit;
    FRecordFPS,FLiveFPS,FLivePort,FLiveQuality,FLiveMaxViewers:TSpinEdit;
    FRecordCursor:TCheckBox;
    FSaveShotHistory:TCheckBox;
    FAllShotKey,FAllRecordKey,FAllLiveKey:TEdit;
    FSyncHotkeys:Boolean;
    FNavigation:TListBox;
    FCategories:TPageControl;
    FPageTitle:TLabel;
    FMediaPage:TTabSheet;
    FMedia:TRecordingListForm;
    FSaveButton,FCancelButton:TButton;
    FOnApply,FOnAdjust,FOnCancel,FOnPageChanged:TNotifyEvent;
    procedure RequestCancel(Sender:TObject);
    procedure RequestAdjust(Sender:TObject);
    procedure NavigationChanged(Sender:TObject; User:Boolean);
    procedure DrawNavigation(Control:TWinControl; Index:Integer; ARect:TRect; State:TOwnerDrawState);
    procedure HotkeyChanged(Sender:TObject);
    procedure HelpClicked(Sender:TObject);
    procedure BrowseFolder(Sender:TObject);
    procedure InstallComponents(Sender:TObject);
    procedure Changed(Sender: TObject);
    procedure Accept(Sender: TObject);
    procedure PaintPreview(Sender: TObject);
    function Collect(out C: TClockConfig; out ErrorText: string): Boolean;
    function LabelAt(ParentControl: TWinControl; const CaptionText: string;
      X, Y: Integer; Size: Integer = 10): TLabel;
    function EditAt(ParentControl: TWinControl; const Value: string; X, Y, W: Integer): TEdit;
    function HourSpin(ParentControl: TWinControl; X, Y, MaxValue, Value: Integer): TSpinEdit;
    function CheckAt(ParentControl: TWinControl; const CaptionText: string;
      X, Y: Integer; Checked: Boolean): TCheckBox;
  public
    constructor CreateSettings(AOwner: TComponent; const Config: TClockConfig);
    function Value: TClockConfig;
    function ToolsValue:TDesktopToolsConfig;
    function MediaList:TRecordingListForm;
    function IsFileView:Boolean;
    procedure ShowFiles(Kind:TMediaKind; const Folder,Excluded,SelectedPath:string);
    procedure SelectSettings;
    property OnApply:TNotifyEvent read FOnApply write FOnApply;
    property OnAdjust:TNotifyEvent read FOnAdjust write FOnAdjust;
    property OnCancel:TNotifyEvent read FOnCancel write FOnCancel;
    property OnPageChanged:TNotifyEvent read FOnPageChanged write FOnPageChanged;
  end;

implementation
uses CaptureIcons;


function ParseTime(const Text: string; out Minute: Integer): Boolean;
var P, H, M: Integer;
begin
  P := Pos(':', Text);
  Result := (P > 0) and TryStrToInt(Copy(Text, 1, P - 1), H) and
    TryStrToInt(Copy(Text, P + 1, Length(Text)), M);
  if Result then Result := (H >= 0) and (H <= 23) and (M >= 0) and (M <= 59);
  if Result then Minute := H * 60 + M;
end;

function DurationText(Minutes: Integer): string;
begin
  Result := Format('%d 小时 %d 分钟', [Minutes div 60, Minutes mod 60]);
end;

function TClockSettingsForm.LabelAt(ParentControl: TWinControl; const CaptionText: string;
  X, Y, Size: Integer): TLabel;
begin
  Result := TLabel.Create(Self); Result.Parent := ParentControl;
  Result.Caption := CaptionText; Result.Left := X; Result.Top := Y;
  Result.Font.Size := Size;
  if Size<10 then Result.Font.Color:=$00675B51 else Result.Font.Color:=$00362E27;
  if Size>=14 then Result.Font.Style:=[fsBold];
end;

function TClockSettingsForm.EditAt(ParentControl: TWinControl; const Value: string;
  X, Y, W: Integer): TEdit;
begin
  Result := TEdit.Create(Self); Result.Parent := ParentControl;
  Result.SetBounds(X, Y, W, 30); Result.Text := Value;
  Result.OnChange := @Changed;
end;

function TClockSettingsForm.HourSpin(ParentControl: TWinControl; X, Y, MaxValue,
  Value: Integer): TSpinEdit;
begin
  Result := TSpinEdit.Create(Self); Result.Parent := ParentControl;
  Result.SetBounds(X, Y, 64, 30); Result.MinValue := 0;
  Result.MaxValue := MaxValue; Result.Value := Value; Result.OnChange := @Changed;
end;

function TClockSettingsForm.CheckAt(ParentControl: TWinControl; const CaptionText: string;
  X, Y: Integer; Checked: Boolean): TCheckBox;
begin
  Result := TCheckBox.Create(Self); Result.Parent := ParentControl;
  Result.Caption := CaptionText; Result.SetBounds(X, Y, 210, 26);
  Result.Checked := Checked; Result.OnChange := @Changed;
end;

{$I settingslayout.inc}

function TClockSettingsForm.Collect(out C: TClockConfig; out ErrorText: string): Boolean;
var I, Span, LunchMinutes, RestStart: Integer;
begin
  C := FValue; ErrorText := '';
  if not ParseTime(Trim(FStart.Text), C.StartMinute) or not ParseTime(Trim(FEnd.Text), C.EndMinute) then
  begin ErrorText := '时间请填写为 09:00 这样的 24 小时格式。'; Exit(False); end;
  if C.StartMinute = C.EndMinute then
  begin ErrorText := '开始时间和结束时间不能相同。'; Exit(False); end;
  Span := (C.EndMinute - C.StartMinute + 1440) mod 1440;
  LunchMinutes := FLunchH.Value * 60 + FLunchM.Value;
  if LunchMinutes = 0 then
  begin
    C.MorningMinutes := 0;
    if ParseTime(Trim(FLunchStart.Text), RestStart) and
      (((RestStart - C.StartMinute + 1440) mod 1440) <= Span) then
      C.MorningMinutes := (RestStart - C.StartMinute + 1440) mod 1440;
  end
  else
  begin
    if not ParseTime(Trim(FLunchStart.Text), RestStart) then
    begin ErrorText := '午休开始时间请填写为 12:00 这样的格式。'; Exit(False); end;
    C.MorningMinutes := (RestStart - C.StartMinute + 1440) mod 1440;
  end;
  C.AfternoonMinutes := Span - C.MorningMinutes - LunchMinutes;
  if C.AfternoonMinutes < 0 then
  begin
    ErrorText := '午休必须位于开始与结束时间之间，请检查午休开始及休息时长。';
    Exit(False);
  end;
  C.DailyPayCents := Round(FPay.Value * 100); C.WorkDaysMask := 0;
  for I := 0 to 6 do if FDays[I].Checked then C.WorkDaysMask := C.WorkDaysMask or (1 shl I);
  C.LayoutStyle := FLayout.ItemIndex;
  C.ShowDigital := FDigital.Checked; C.ShowAnalog := FAnalog.Checked;
  C.ShowIncome := FIncome.Checked; C.ShowProgress := FProgress.Checked; C.ShowTitle := FTitle.Checked;
  C.StartLabel := Trim(FLabels[0].Text); C.EndLabel := Trim(FLabels[1].Text);
  C.IncomeLabel := Trim(FLabels[2].Text); C.CurrencyText := Trim(FLabels[3].Text);
  C.TitleText := Trim(FLabels[4].Text); C.HeadingText := Trim(FLabels[5].Text);
  C.BadgeText := Trim(FLabels[6].Text);
  if not (C.ShowDigital or C.ShowAnalog or C.ShowIncome) then
  begin ErrorText := '请至少显示数码倒计时、指针钟或收入中的一项。'; Exit(False); end;
  Result := ValidateSchedule(ConfigSchedule(C), ErrorText);
end;

procedure TClockSettingsForm.Changed(Sender: TObject);
var C: TClockConfig; Err: string; Span, BreakMinutes: Integer;
begin
  if not FReady then Exit;
  if (Sender = FLayout) and (FLayout.ItemIndex = 2) then FAnalog.Checked := True;
  if Collect(C, Err) then
  begin
    Span := (C.EndMinute - C.StartMinute + 1440) mod 1440;
    BreakMinutes := Span - C.MorningMinutes - C.AfternoonMinutes;
    if BreakMinutes = 0 then
      FSummary.Caption := UTF8String('连续工作 ') + MinuteText(C.StartMinute) + ' - ' +
        MinuteText(C.EndMinute) + LineEnding + UTF8String('全天计薪：') + DurationText(Span)
    else FSummary.Caption := UTF8String('上午 ') + MinuteText(C.StartMinute) + ' - ' +
      MinuteText((C.StartMinute + C.MorningMinutes) mod 1440) + UTF8String('；休息 ') + DurationText(BreakMinutes) + LineEnding +
      UTF8String('下午 ') + MinuteText((C.EndMinute - C.AfternoonMinutes + 1440) mod 1440) + ' - ' +
      MinuteText(C.EndMinute) + LineEnding + UTF8String('全天计薪：') + DurationText(C.MorningMinutes + C.AfternoonMinutes);
    FError.Caption := '';
  end
  else FSummary.Caption := Err;
  FPreview.Invalidate;
end;

procedure TClockSettingsForm.PaintPreview(Sender: TObject);
var C: TClockConfig; Err: string; B: TBitmap; W, H, DW, DH: Integer; Ratio: Double;
begin
  if not FReady or not Collect(C, Err) then Exit;
  WidgetSize(C, W, H); Ratio := Math.Min(FPreview.Width / W, FPreview.Height / H);
  DW := Round(W * Ratio); DH := Round(H * Ratio);
  B := TBitmap.Create;
  try
    B.SetSize(W, H); RenderCard(B.Canvas, C, CalculateSchedule(Now, ConfigSchedule(C)), Now, False);
    FPreview.Canvas.StretchDraw(Rect((FPreview.Width - DW) div 2, 0,
      (FPreview.Width + DW) div 2, DH), B);
  finally B.Free; end;
end;

procedure TClockSettingsForm.Accept(Sender: TObject);
var C: TClockConfig; Err: string; Tools:TDesktopToolsConfig;
begin
  if not Collect(C, Err) then begin FError.Caption := Err; Exit; end;
  Tools:=ToolsValue;
  if not ValidateToolsConfig(Tools,Err) then begin FError.Caption:=Err; Exit; end;
  FValue := C; FTools:=Tools;
  if Assigned(FOnApply) then
  begin
    try FOnApply(Self); FError.Font.Color:=$003F6547; FError.Caption:='已保存';
    except on E:Exception do begin FError.Font.Color:=clRed; FError.Caption:=E.Message; end; end;
  end
  else ModalResult := mrOK;
end;

function TClockSettingsForm.ToolsValue:TDesktopToolsConfig;
begin
  Result:=FTools; Result.ScreenshotKey:=Trim(FShotKey.Text); Result.RecordKey:=Trim(FRecordKey.Text);
  Result.LiveKey:=Trim(FLiveKey.Text); Result.ScreenshotDir:=Trim(FShotDir.Text); Result.RecordDir:=Trim(FRecordDir.Text);
  Result.RecordFPS:=FRecordFPS.Value; Result.RecordCursor:=FRecordCursor.Checked;
  Result.SaveScreenshotHistory:=FSaveShotHistory.Checked;
  Result.LiveFPS:=FLiveFPS.Value; Result.LivePort:=FLivePort.Value; Result.LiveQuality:=FLiveQuality.Value;
  Result.LiveMaxViewers:=FLiveMaxViewers.Value;
end;
procedure TClockSettingsForm.BrowseFolder(Sender:TObject);
var Path:string;
begin
  if TControl(Sender).Tag=0 then Path:=FShotDir.Text else Path:=FRecordDir.Text;
  if SelectDirectory('选择保存目录','',Path) then
    if TControl(Sender).Tag=0 then FShotDir.Text:=Path else FRecordDir.Text:=Path;
end;
procedure TClockSettingsForm.InstallComponents(Sender:TObject);
var Path:string; Parameters:UnicodeString;
begin
  Path:=ToolsRoot+'\Install-Components.cmd';
  if not FileExists(Path) then begin MessageDlg('找不到安装入口，请完整解压下载包后重试。',mtError,[mbOK],0); Exit; end;
  case TComponent(Sender).Tag of 1:Parameters:='Recording'; 2:Parameters:='Live'; else Parameters:='OCR'; end;
  if ShellExecuteW(Handle,'open',PWideChar(UTF8Decode(Path)),PWideChar(Parameters),
    PWideChar(UTF8Decode(ToolsRoot)),SW_SHOWNORMAL)<=32 then
    MessageDlg('无法启动组件安装，请打开软件目录中的 Install-Components.cmd。',mtError,[mbOK],0);
end;

function TClockSettingsForm.Value: TClockConfig;
begin
  Result := FValue;
end;

end.
