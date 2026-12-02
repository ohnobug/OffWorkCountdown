unit SettingsDialog;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses Classes, SysUtils, Math, DateUtils, Windows, Forms, Controls, Graphics, StdCtrls,
  ComCtrls, ExtCtrls, Spin, Types, Dialogs, ShellAPI, AppConfig, WorkClock, CardRenderer, ToolsConfig;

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
  end;

implementation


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

constructor TClockSettingsForm.CreateSettings(AOwner: TComponent; const Config: TClockConfig);
const Weekdays: array[0..6] of string = ('周一','周二','周三','周四','周五','周六','周日');
  Names: array[0..6] of string = ('开始标签','结束标签','收入标签','金额前缀','标题','倒计时提示','角标文字');
var Pages,Categories: TPageControl; Work, View, Words, Shot, RecordPage, Live, ClockPage: TTabSheet; B: TButton;
  I, X, Y, LunchMinutes: Integer; Values: array[0..6] of string;
begin
  inherited CreateNew(AOwner);
  FValue := Config; FTools:=LoadToolsConfig;
  Caption := '设置'; BorderStyle := bsDialog; ShowInTaskBar := stAlways;
  Position := poScreenCenter; Font.Name := 'Microsoft YaHei UI'; Font.Size := 10;
  Color := $00F8F7F4; ClientWidth := 680; ClientHeight := 650;
  Categories:=TPageControl.Create(Self); Categories.Parent:=Self; Categories.SetBounds(20,16,640,554);
  Shot:=TTabSheet.Create(Self); Shot.PageControl:=Categories; Shot.Caption:='截屏设置';
  RecordPage:=TTabSheet.Create(Self); RecordPage.PageControl:=Categories; RecordPage.Caption:='录屏设置';
  Live:=TTabSheet.Create(Self); Live.PageControl:=Categories; Live.Caption:='直播设置';
  ClockPage:=TTabSheet.Create(Self); ClockPage.PageControl:=Categories; ClockPage.Caption:='下班倒计时设置';
  LabelAt(Shot,'框选截图与提取文本',20,20,14);
  LabelAt(Shot,'截屏快捷键',20,72); FShotKey:=EditAt(Shot,FTools.ScreenshotKey,20,100,240);
  LabelAt(Shot,'例如 F1、Ctrl+Alt+A；默认 F1。',20,140,9);
  LabelAt(Shot,'截图保存目录',20,190); FShotDir:=EditAt(Shot,FTools.ScreenshotDir,20,218,480);
  B:=TButton.Create(Self); B.Parent:=Shot; B.Caption:='浏览'; B.SetBounds(510,218,80,30); B.Tag:=0; B.OnClick:=@BrowseFolder;
  LabelAt(Shot,'F1 框选 → 拖拽截图窗口 → 点击“提取文本”调用 PP-OCR。',20,284,10);
  LabelAt(Shot,'复制、拖动和保存图片不会自动识别，识别结果可编辑和复制。',20,326,9);
  if OcrComponentsReady then LabelAt(Shot,'本机识字组件已就绪；截图不上传到云端。',20,386,9)
  else LabelAt(Shot,'请点击“安装 / 修复组件”，准备本机识字组件。',20,386,9);
  B:=TButton.Create(Self); B.Parent:=Shot; B.Caption:='安装 / 修复组件'; B.SetBounds(20,430,160,32); B.OnClick:=@InstallComponents;
  LabelAt(RecordPage,'框选录屏',20,20,14);
  LabelAt(RecordPage,'录屏 / 暂停 / 继续快捷键',20,72); FRecordKey:=EditAt(RecordPage,FTools.RecordKey,20,100,240);
  LabelAt(RecordPage,'默认 F2，首次先框选，松开开始录制；录屏区域始终显示红框。',20,140,9);
  LabelAt(RecordPage,'录屏保存目录',20,190); FRecordDir:=EditAt(RecordPage,FTools.RecordDir,20,218,480);
  B:=TButton.Create(Self); B.Parent:=RecordPage; B.Caption:='浏览'; B.SetBounds(510,218,80,30); B.Tag:=1; B.OnClick:=@BrowseFolder;
  LabelAt(RecordPage,'帧率（1–60）',20,284); FRecordFPS:=HourSpin(RecordPage,20,312,60,FTools.RecordFPS); FRecordFPS.MinValue:=1;
  FRecordCursor:=CheckAt(RecordPage,'录制鼠标光标',220,312,FTools.RecordCursor);
  LabelAt(RecordPage,'录制中 F2 暂停，再按 F2 继续；点浮窗“停止并保存”生成 MP4。',20,376,9);
  LabelAt(RecordPage,'暂停时间不计入成片；当前录制画面，不采集声音。',20,412,9);
  B:=TButton.Create(Self); B.Parent:=RecordPage; B.Caption:='安装 / 修复组件'; B.SetBounds(20,452,160,32); B.OnClick:=@InstallComponents;
  LabelAt(Live,'选区直播 · 浏览器观看',20,20,14);
  LabelAt(Live,'框选直播快捷键',20,72); FLiveKey:=EditAt(Live,FTools.LiveKey,20,100,240);
  LabelAt(Live,'默认 F3；框选后点击选框内部“开始推流”，再显示观看地址。',20,140,9);
  LabelAt(Live,'端口',20,198); FLivePort:=HourSpin(Live,20,226,65535,FTools.LivePort); FLivePort.MinValue:=1024; FLivePort.Width:=140;
  LabelAt(Live,'帧率（1–30）',220,198); FLiveFPS:=HourSpin(Live,220,226,30,FTools.LiveFPS); FLiveFPS.MinValue:=1;
  LabelAt(Live,'画质（30–95）',420,198); FLiveQuality:=HourSpin(Live,420,226,95,FTools.LiveQuality); FLiveQuality.MinValue:=30;
  LabelAt(Live,'观看人数上限（1–100）',20,282); FLiveMaxViewers:=HourSpin(Live,20,310,100,FTools.LiveMaxViewers); FLiveMaxViewers.MinValue:=1;
  LabelAt(Live,'默认 10 人共享画面；请按本机性能与网络带宽设置。',180,316,9);
  LabelAt(Live,'复制观看地址，发给同一局域网的其他机器，用浏览器打开。',20,365,9);
  LabelAt(Live,'只直播选区；停止后当前地址失效，下次启动生成新地址。',20,397,9);
  LabelAt(Live,'WebRTC 实时画面，不接收声音，也不能控制你的电脑。',20,429,9);
  B:=TButton.Create(Self); B.Parent:=Live; B.Caption:='安装 / 修复组件'; B.SetBounds(20,474,160,32); B.OnClick:=@InstallComponents;
  Pages := TPageControl.Create(Self); Pages.Parent := ClockPage; Pages.Align:=alClient;
  Work := TTabSheet.Create(Self); Work.PageControl := Pages; Work.Caption := '工作与收入';
  View := TTabSheet.Create(Self); View.PageControl := Pages; View.Caption := '外观';
  Words := TTabSheet.Create(Self); Words.PageControl := Pages; Words.Caption := '文字';
  LabelAt(Work, '开始时间', 18, 14); LabelAt(Work, '结束时间', 250, 14);
  FStart := EditAt(Work, MinuteText(Config.StartMinute), 18, 40, 180);
  FEnd := EditAt(Work, MinuteText(Config.EndMinute), 250, 40, 180);
  LabelAt(Work, '午休开始时间', 18, 90); LabelAt(Work, '中午休息多久', 250, 90);
  FLunchStart := EditAt(Work, MinuteText((Config.StartMinute + Config.MorningMinutes) mod 1440), 18, 116, 180);
  LunchMinutes := (Config.EndMinute - Config.StartMinute + 1440) mod 1440 -
    Config.MorningMinutes - Config.AfternoonMinutes;
  FLunchH := HourSpin(Work, 250, 116, 23, LunchMinutes div 60);
  FLunchM := HourSpin(Work, 358, 116, 59, LunchMinutes mod 60);
  LabelAt(Work, '小时', 318, 122, 9); LabelAt(Work, '分钟', 426, 122, 9);
  LabelAt(Work, '每日工资', 18, 164);
  FPay := TFloatSpinEdit.Create(Self); FPay.Parent := Work;
  FPay.SetBounds(18, 190, 180, 32); FPay.MinValue := 0; FPay.MaxValue := 1000000;
  FPay.DecimalPlaces := 2; FPay.Increment := 10; FPay.Value := Config.DailyPayCents / 100;
  FPay.OnChange := @Changed;
  FSummary := LabelAt(Work, '', 18, 238, 9);
  FSummary.AutoSize := False; FSummary.SetBounds(18, 238, 450, 80); FSummary.WordWrap := True;
  LabelAt(Work, '工作日', 18, 324);
  for I := 0 to 6 do
  begin
    FDays[I] := CheckAt(Work, Weekdays[I], 18 + I * 65, 350,
      (Config.WorkDaysMask and (1 shl I)) <> 0);
    FDays[I].Width := 64;
  end;
  LabelAt(Work, '按工作段估算收入；休息时金额暂停增长。', 18, 392, 9);
  LabelAt(View, '布局', 18, 18);
  FLayout := TComboBox.Create(Self); FLayout.Parent := View; FLayout.Style := csDropDownList;
  FLayout.SetBounds(18, 44, 442, 30); FLayout.Items.Add('极简横条');
  FLayout.Items.Add('信息卡片'); FLayout.Items.Add('圆钟布局'); FLayout.ItemIndex := Config.LayoutStyle;
  FLayout.OnChange := @Changed;
  FDigital := CheckAt(View, '数码倒计时', 18, 94, Config.ShowDigital);
  FAnalog := CheckAt(View, '圆形指针钟', 250, 94, Config.ShowAnalog);
  FIncome := CheckAt(View, '收入', 18, 130, Config.ShowIncome);
  FProgress := CheckAt(View, '工作进度', 250, 130, Config.ShowProgress);
  FTitle := CheckAt(View, '标题', 18, 166, Config.ShowTitle);
  LabelAt(View, '指针钟显示当前时间，数码显示剩余时间。', 18, 212, 9);
  LabelAt(View, '位置和透明度在“调整位置”中设置。', 18, 238, 9);
  FPreview := TPaintBox.Create(Self); FPreview.Parent := View; FPreview.SetBounds(18, 274, 442, 154);
  FPreview.OnPaint := @PaintPreview;
  Values[0] := Config.StartLabel; Values[1] := Config.EndLabel; Values[2] := Config.IncomeLabel;
  Values[3] := Config.CurrencyText; Values[4] := Config.TitleText;
  Values[5] := Config.HeadingText; Values[6] := Config.BadgeText;
  for I := 0 to 6 do
  begin
    X := 18 + (I mod 2) * 232; Y := 18 + (I div 2) * 88;
    LabelAt(Words, Names[I], X, Y); FLabels[I] := EditAt(Words, Values[I], X, Y + 26, 210);
  end;
  LabelAt(Words, '文字和金额前缀均可清空；金额前缀不会转换币种。', 18, 382, 9);
  LabelAt(Words, '标题开关位于“外观”页面。', 18, 410, 9);
  Categories.ActivePage:=ClockPage;
  FError := LabelAt(Self, '', 22, 574, 9); FError.Font.Color := clRed;
  B := TButton.Create(Self); B.Parent := Self; B.SetBounds(20, 608, 138, 30);
  B.Caption := '调整位置'; B.ModalResult := mrRetry;
  B := TButton.Create(Self); B.Parent := Self; B.SetBounds(450, 608, 90, 30);
  B.Caption := '取消'; B.Cancel := True; B.ModalResult := mrCancel;
  B := TButton.Create(Self); B.Parent := Self; B.SetBounds(554, 608, 106, 30);
  B.Caption := '保存'; B.Default := True; B.OnClick := @Accept;
  FReady := True; Changed(nil); ActiveControl := FStart;
end;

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
  FValue := C; FTools:=Tools; ModalResult := mrOK;
end;

function TClockSettingsForm.ToolsValue:TDesktopToolsConfig;
begin
  Result:=FTools; Result.ScreenshotKey:=Trim(FShotKey.Text); Result.RecordKey:=Trim(FRecordKey.Text);
  Result.LiveKey:=Trim(FLiveKey.Text); Result.ScreenshotDir:=Trim(FShotDir.Text); Result.RecordDir:=Trim(FRecordDir.Text);
  Result.RecordFPS:=FRecordFPS.Value; Result.RecordCursor:=FRecordCursor.Checked;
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
var Path:string;
begin
  Path:=ToolsRoot+'\Install-Components.cmd';
  if not FileExists(Path) then begin MessageDlg('找不到安装入口，请完整解压下载包后重试。',mtError,[mbOK],0); Exit; end;
  if ShellExecuteW(Handle,'open',PWideChar(UTF8Decode(Path)),nil,
    PWideChar(UTF8Decode(ToolsRoot)),SW_SHOWNORMAL)<=32 then
    MessageDlg('无法启动组件安装，请打开软件目录中的 Install-Components.cmd。',mtError,[mbOK],0);
end;

function TClockSettingsForm.Value: TClockConfig;
begin
  Result := FValue;
end;

end.
