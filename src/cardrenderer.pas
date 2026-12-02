unit CardRenderer;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses Classes, SysUtils, Math, DateUtils, Types, Graphics, LazUTF8, AppConfig, WorkClock;

procedure WidgetSize(const C: TClockConfig; out W, H: Integer);
procedure RenderCard(Canvas: TCanvas; const C: TClockConfig; const Info: TShiftInfo;
  ClockTime: TDateTime; Editing: Boolean);

implementation

const Ink = $00251B11; Edge = $0050402D; White = $00FFFAF5;
  Muted = $00C4B5A3; Mint = $00C4E89C; Track = $00473A29;

function HeaderHeight(const C: TClockConfig): Integer;
begin
  Result := 24;
  if C.ShowTitle and (C.TitleText <> '') then Inc(Result, 24);
  if C.HeadingText <> '' then Inc(Result, 22);
end;

function BodyHeight(const C: TClockConfig): Integer;
begin
  if C.LayoutStyle = 0 then Exit(68);
  if C.LayoutStyle = 2 then
  begin
    Result := 0;
    if C.ShowAnalog then Inc(Result, 176);
    if C.ShowDigital then Inc(Result, 54);
    Exit;
  end;
  if C.ShowAnalog and C.ShowDigital then Result := 104
  else if C.ShowAnalog then Result := 160
  else if C.ShowDigital then Result := 66
  else Result := 0;
end;

procedure WidgetSize(const C: TClockConfig; out W, H: Integer);
begin
  case C.LayoutStyle of
    0: begin W := 420; if C.ShowAnalog then W := 510; end;
    2: W := 280;
    else begin W := 360; if C.ShowAnalog and C.ShowDigital then W := 440; end;
  end;
  H := HeaderHeight(C) + BodyHeight(C) + 42;
  if C.ShowIncome and (C.LayoutStyle <> 0) then Inc(H, 50);
  if C.ShowProgress then Inc(H, 26);
end;

procedure RenderCard(Canvas: TCanvas; const C: TClockConfig; const Info: TShiftInfo;
  ClockTime: TDateTime; Editing: Boolean);
var W, H, Y, HeaderY, BodyY, X, TimeFont, MillisFont, MainWidth, StartX,
  DialSize, DialX, DialY, Bar: Integer; S, Main, Milli: string;
  procedure Text(XP, YP, Size: Integer; const Value: string; Color: TColor;
    Bold: Boolean = False; const FontName: string = 'Microsoft YaHei UI'; MaxWidth: Integer = 0);
  var V: string;
  begin
    Canvas.Font.Name := FontName;
    Canvas.Font.Size := Size;
    Canvas.Font.Color := Color;
    if Bold then Canvas.Font.Style := [fsBold] else Canvas.Font.Style := [];
    V := Value;
    if MaxWidth > 0 then
      while (V <> '') and (Canvas.TextWidth(V) > MaxWidth) do
        V := UTF8Copy(V, 1, UTF8Length(V) - 1);
    Canvas.Brush.Style := bsClear;
    Canvas.TextOut(XP, YP, V);
    Canvas.Brush.Style := bsSolid;
  end;
  function TextWidth(const Value: string; Size: Integer; const FontName: string = 'Microsoft YaHei UI';
    Bold: Boolean = False): Integer;
  begin
    Canvas.Font.Name := FontName; Canvas.Font.Size := Size;
    if Bold then Canvas.Font.Style := [fsBold] else Canvas.Font.Style := [];
    Result := Canvas.TextWidth(Value);
  end;
  procedure Dial(CX, CY, Radius: Integer);
  var I, Inner, Len: Integer; A: Double; HH, MM, SS, MS: Word;
    procedure Hand(Angle: Double; Length, Width: Integer; Color: TColor);
    begin
      Canvas.Pen.Color := Color; Canvas.Pen.Width := Width;
      Canvas.Line(CX, CY, CX + Round(Sin(Angle) * Length), CY - Round(Cos(Angle) * Length));
    end;
  begin
    Canvas.Brush.Color := $002D2117; Canvas.Pen.Color := Edge; Canvas.Pen.Width := 1;
    Canvas.Ellipse(CX - Radius, CY - Radius, CX + Radius, CY + Radius);
    for I := 0 to 59 do
    begin
      A := I * Pi / 30;
      if I mod 5 = 0 then begin Inner := Radius - 11; Canvas.Pen.Color := Muted; end
      else begin Inner := Radius - 6; Canvas.Pen.Color := Track; end;
      Canvas.Line(CX + Round(Sin(A) * Inner), CY - Round(Cos(A) * Inner),
        CX + Round(Sin(A) * (Radius - 3)), CY - Round(Cos(A) * (Radius - 3)));
    end;
    DecodeTime(ClockTime, HH, MM, SS, MS);
    Hand((HH mod 12 + MM / 60) * Pi / 6, Round(Radius * 0.48), 3, White);
    Hand((MM + SS / 60) * Pi / 30, Round(Radius * 0.72), 2, White);
    Hand((SS + MS / 1000) * Pi / 30, Round(Radius * 0.80), 1, Mint);
    Canvas.Pen.Width := 1; Canvas.Pen.Color := Mint; Canvas.Brush.Color := Mint;
    Canvas.Ellipse(CX - 3, CY - 3, CX + 4, CY + 4);
  end;
begin
  WidgetSize(C, W, H);
  Canvas.Brush.Color := Ink; Canvas.FillRect(Rect(0, 0, W, H + Ord(Editing) * 110));
  Canvas.Pen.Color := Edge; Canvas.Pen.Width := 1;
  Canvas.RoundRect(0, 0, W, H + Ord(Editing) * 110, 28, 28);
  HeaderY := 16;
  if C.ShowTitle and (C.TitleText <> '') then
  begin Text(24, HeaderY, 10, C.TitleText, White, True, 'Microsoft YaHei UI', W - 110); Inc(HeaderY, 24); end;
  if C.HeadingText <> '' then Text(24, HeaderY, 9, C.HeadingText, Muted, False, 'Microsoft YaHei UI', W - 110);
  if C.BadgeText <> '' then
  begin
    Canvas.Brush.Color := $00383D20; Canvas.Pen.Color := $00383D20;
    Canvas.RoundRect(W - 94, 14, W - 18, 40, 12, 12);
    Text(W - 83, 19, 8, C.BadgeText, Mint, False, 'Microsoft YaHei UI', 58);
  end;
  BodyY := HeaderHeight(C);
  X := 22; TimeFont := 38; MillisFont := 15;
  if C.LayoutStyle = 0 then
  begin
    TimeFont := 26; MillisFont := 12;
    if C.ShowAnalog then begin Dial(62, BodyY + 29, 36); X := 112; end;
  end
  else if C.LayoutStyle = 2 then
  begin
    if C.ShowAnalog then Dial(W div 2, BodyY + 82, 78);
    if C.ShowAnalog then Inc(BodyY, 176);
    TimeFont := 25; MillisFont := 12;
  end
  else if C.ShowAnalog then
  begin
    if C.ShowDigital then
    begin Dial(72, BodyY + 48, 46); X := 140; TimeFont := 29; MillisFont := 12; Inc(BodyY, 21); end
    else Dial(W div 2, BodyY + 74, 70);
  end;
  if C.ShowDigital then
  begin
    Main := CountdownText(Info.RemainingMilliseconds div 1000);
    Milli := Format('.%.3d', [Info.RemainingMilliseconds mod 1000]);
    MainWidth := TextWidth(Main, TimeFont, 'Consolas', True);
    if C.LayoutStyle = 2 then X := (W - MainWidth - TextWidth(Milli, MillisFont, 'Consolas') - 8) div 2;
    Text(X, BodyY, TimeFont, Main, White, True, 'Consolas');
    Text(X + MainWidth + 8, BodyY + Round((TimeFont - MillisFont) * 1.16),
      MillisFont, Milli, Mint, False, 'Consolas');
  end;
  Y := HeaderHeight(C) + BodyHeight(C);
  if C.ShowIncome then
  begin
    if C.LayoutStyle = 0 then
    begin
      Canvas.Brush.Color := $0031281C; Canvas.Pen.Color := $0031281C;
      StartX := W - 172;
      if not C.ShowDigital and not C.ShowAnalog then StartX := 18;
      Canvas.RoundRect(StartX, HeaderHeight(C) - 2, W - 18, HeaderHeight(C) + 58, 12, 12);
      Text(StartX + 12, HeaderHeight(C) + 5, 8, C.IncomeLabel, Muted,
        False, 'Microsoft YaHei UI', W - StartX - 36);
      S := Trim(C.CurrencyText + ' ' + MoneyText(Info.IncomeCents));
      Text(W - 30 - TextWidth(S, 17, 'Consolas', True), HeaderHeight(C) + 26,
        17, S, Mint, True, 'Consolas');
    end
    else
    begin
    Canvas.Brush.Color := $0031281C; Canvas.Pen.Color := $0031281C;
    Canvas.RoundRect(18, Y + 3, W - 18, Y + 45, 12, 12);
    Text(28, Y + 15, 9, C.IncomeLabel, Muted, False, 'Microsoft YaHei UI', W div 3);
    S := Trim(C.CurrencyText + ' ' + MoneyText(Info.IncomeCents));
    Text(W - 28 - TextWidth(S, 20, 'Consolas', True), Y + 6, 20, S, Mint, True, 'Consolas');
    Inc(Y, 50);
    end;
  end;
  if C.ShowProgress then
  begin
    S := IntToStr(Round(Info.Progress * 100)) + '%';
    Text(W - 54, Y + 2, 8, S, Muted);
    Canvas.Brush.Color := Track; Canvas.Pen.Color := Track;
    Canvas.RoundRect(24, Y + 12, W - 72, Y + 16, 4, 4);
    Bar := Round((W - 96) * Info.Progress);
    if Bar > 1 then
    begin Canvas.Brush.Color := Mint; Canvas.Pen.Color := Mint;
      Canvas.RoundRect(24, Y + 12, 24 + Bar, Y + 16, 4, 4); end;
    Inc(Y, 26);
  end;
  Canvas.Pen.Color := Track; Canvas.Line(24, H - 34, W - 24, H - 34);
  S := Trim(C.StartLabel + ' ' + MinuteText(C.StartMinute));
  Text(24, H - 23, 8, S, Muted, False, 'Microsoft YaHei UI', W div 2 - 30);
  S := Trim(C.EndLabel + ' ' + MinuteText(C.EndMinute));
  Text(W - 24 - TextWidth(S, 8), H - 23, 8, S, Muted, False, 'Microsoft YaHei UI', W div 2 - 30);
  if Editing then Text(24, H + 4, 8, '拖动定位 · Enter 保存 · Esc 取消', Muted);
end;

end.
