unit AppConfig;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses SysUtils, IniFiles, Windows, WorkClock;

type
  TClockConfig = record
    StartMinute, EndMinute, X, Y: Integer;
    HasPosition, Docked: Boolean;
    ShowTitle, ShowProgress: Boolean;
    OpacityPercent: Integer;
    MorningMinutes, AfternoonMinutes, WorkDaysMask, LayoutStyle: Integer;
    DailyPayCents: Int64;
    ShowDigital, ShowAnalog, ShowIncome: Boolean;
    StartLabel, EndLabel, IncomeLabel, CurrencyText, TitleText, HeadingText, BadgeText: string;
  end;

function ConfigFileName: string;
function IsPortableMode:Boolean;
function LoadConfig: TClockConfig;
procedure SaveConfig(const Config: TClockConfig);
function ConfigSchedule(const Config: TClockConfig): TWorkSchedule;

implementation

function ConfigSchedule(const Config: TClockConfig): TWorkSchedule;
begin
  Result.StartMinute := Config.StartMinute;
  Result.EndMinute := Config.EndMinute;
  Result.MorningMinutes := Config.MorningMinutes;
  Result.AfternoonMinutes := Config.AfternoonMinutes;
  Result.WorkDaysMask := Config.WorkDaysMask;
  Result.DailyPayCents := Config.DailyPayCents;
end;

function IsPortableMode:Boolean;
begin Result:=FileExists(ExtractFilePath(ExpandFileName(ParamStr(0)))+'portable.ini'); end;
function ConfigFileName: string;
var Base: string;
begin
  if IsPortableMode then Exit(ExtractFilePath(ExpandFileName(ParamStr(0)))+'data'+DirectorySeparator+'settings.ini');
  Base := SysUtils.GetEnvironmentVariable('LOCALAPPDATA');
  if Base = '' then Base := GetAppConfigDir(False);
  Result := IncludeTrailingPathDelimiter(Base) + 'OffWorkCountdown' +
    DirectorySeparator + 'settings.ini';
end;

function LoadConfig: TClockConfig;
var Ini: TMemIniFile; ErrorText: string;
begin
  Result.StartMinute := 9 * 60;
  Result.EndMinute := 18 * 60;
  Result.X := 0;
  Result.Y := 0;
  Result.HasPosition := False;
  Result.Docked := False;
  Result.ShowTitle := False;
  Result.ShowProgress := False;
  Result.OpacityPercent := 90;
  Ini := TMemIniFile.Create(ConfigFileName);
  try
    Result.StartMinute := Ini.ReadInteger('Schedule', 'StartMinute', 540);
    Result.EndMinute := Ini.ReadInteger('Schedule', 'EndMinute', 1080);
    if (Result.StartMinute < 0) or (Result.StartMinute > 1439) or
       (Result.EndMinute < 0) or (Result.EndMinute > 1439) or
       (Result.StartMinute = Result.EndMinute) then
    begin
      Result.StartMinute := 540;
      Result.EndMinute := 1080;
    end;
    Result.X := Ini.ReadInteger('Desktop', 'X', 0);
    Result.Y := Ini.ReadInteger('Desktop', 'Y', 0);
    Result.HasPosition := Ini.ReadBool('Desktop', 'HasPosition', False);
    Result.Docked := Ini.ReadBool('Desktop', 'Docked', False);
    Result.ShowTitle := Ini.ReadBool('Display', 'ShowTitle', False);
    Result.ShowProgress := Ini.ReadBool('Display', 'ShowProgress', False);
    Result.OpacityPercent := Ini.ReadInteger('Display', 'OpacityPercent', 90);
    if (Result.OpacityPercent < 40) or (Result.OpacityPercent > 100) then
      Result.OpacityPercent := 90;
    Result.MorningMinutes := Ini.ReadInteger('Schedule', 'MorningMinutes', 180);
    Result.AfternoonMinutes := Ini.ReadInteger('Schedule', 'AfternoonMinutes', 300);
    Result.WorkDaysMask := Ini.ReadInteger('Schedule', 'WorkDaysMask', 31);
    if (Result.WorkDaysMask < 1) or (Result.WorkDaysMask > 127) then Result.WorkDaysMask := 31;
    Result.DailyPayCents := Ini.ReadInt64('Income', 'DailyPayCents', 0);
    if (Result.DailyPayCents < 0) or (Result.DailyPayCents > 100000000) then Result.DailyPayCents := 0;
    if not ValidateSchedule(ConfigSchedule(Result), ErrorText) then
    begin
      Result.MorningMinutes := ((Result.EndMinute - Result.StartMinute + 1440) mod 1440) div 2;
      Result.AfternoonMinutes := ((Result.EndMinute - Result.StartMinute + 1440) mod 1440) - Result.MorningMinutes;
    end;
    Result.LayoutStyle := Ini.ReadInteger('Display', 'LayoutStyle', 1);
    if (Result.LayoutStyle < 0) or (Result.LayoutStyle > 2) then Result.LayoutStyle := 1;
    Result.ShowDigital := Ini.ReadBool('Display', 'ShowDigital', True);
    Result.ShowAnalog := Ini.ReadBool('Display', 'ShowAnalog', False);
    Result.ShowIncome := Ini.ReadBool('Display', 'ShowIncome', True);
    if not (Result.ShowDigital or Result.ShowAnalog or Result.ShowIncome) then Result.ShowDigital := True;
    Result.StartLabel := Ini.ReadString('Labels', 'Start', '上班');
    Result.EndLabel := Ini.ReadString('Labels', 'End', '下班');
    Result.IncomeLabel := Ini.ReadString('Labels', 'Income', '收入');
    Result.CurrencyText := Ini.ReadString('Labels', 'Currency', '');
    Result.TitleText := Ini.ReadString('Labels', 'Title', '');
    Result.HeadingText := Ini.ReadString('Labels', 'Heading', '');
    Result.BadgeText := Ini.ReadString('Labels', 'Badge', '');
  finally
    Ini.Free;
  end;
end;

procedure SaveConfig(const Config: TClockConfig);
var Ini: TMemIniFile; Path, Temp: string;
begin
  Path := ConfigFileName;
  if not ForceDirectories(ExtractFileDir(Path)) then
    raise Exception.Create('无法创建设置目录。');
  Temp := Path + '.tmp';
  Ini := TMemIniFile.Create(Temp);
  try
    Ini.WriteInteger('Schedule', 'StartMinute', Config.StartMinute);
    Ini.WriteInteger('Schedule', 'EndMinute', Config.EndMinute);
    Ini.WriteInteger('Desktop', 'X', Config.X);
    Ini.WriteInteger('Desktop', 'Y', Config.Y);
    Ini.WriteBool('Desktop', 'HasPosition', Config.HasPosition);
    Ini.WriteBool('Desktop', 'Docked', Config.Docked);
    Ini.WriteBool('Display', 'ShowTitle', Config.ShowTitle);
    Ini.WriteBool('Display', 'ShowProgress', Config.ShowProgress);
    Ini.WriteInteger('Display', 'OpacityPercent', Config.OpacityPercent);
    Ini.WriteInteger('Schedule', 'MorningMinutes', Config.MorningMinutes);
    Ini.WriteInteger('Schedule', 'AfternoonMinutes', Config.AfternoonMinutes);
    Ini.WriteInteger('Schedule', 'WorkDaysMask', Config.WorkDaysMask);
    Ini.WriteInt64('Income', 'DailyPayCents', Config.DailyPayCents);
    Ini.WriteInteger('Display', 'LayoutStyle', Config.LayoutStyle);
    Ini.WriteBool('Display', 'ShowDigital', Config.ShowDigital);
    Ini.WriteBool('Display', 'ShowAnalog', Config.ShowAnalog);
    Ini.WriteBool('Display', 'ShowIncome', Config.ShowIncome);
    Ini.WriteString('Labels', 'Start', Config.StartLabel);
    Ini.WriteString('Labels', 'End', Config.EndLabel);
    Ini.WriteString('Labels', 'Income', Config.IncomeLabel);
    Ini.WriteString('Labels', 'Currency', Config.CurrencyText);
    Ini.WriteString('Labels', 'Title', Config.TitleText);
    Ini.WriteString('Labels', 'Heading', Config.HeadingText);
    Ini.WriteString('Labels', 'Badge', Config.BadgeText);
    Ini.UpdateFile;
  finally
    Ini.Free;
  end;
  if not MoveFileExW(PWideChar(UTF8Decode(Temp)), PWideChar(UTF8Decode(Path)),
    MOVEFILE_REPLACE_EXISTING or $00000008 {MOVEFILE_WRITE_THROUGH}) then
    RaiseLastOSError;
end;

end.
