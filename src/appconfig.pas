unit AppConfig;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses SysUtils, IniFiles, Windows;

type
  TClockConfig = record
    StartMinute, EndMinute, X, Y: Integer;
    HasPosition, Docked: Boolean;
    ShowTitle, ShowProgress: Boolean;
    OpacityPercent: Integer;
  end;

function ConfigFileName: string;
function LoadConfig: TClockConfig;
procedure SaveConfig(const Config: TClockConfig);

implementation

function ConfigFileName: string;
var Base: string;
begin
  Base := SysUtils.GetEnvironmentVariable('LOCALAPPDATA');
  if Base = '' then Base := GetAppConfigDir(False);
  Result := IncludeTrailingPathDelimiter(Base) + 'OffWorkCountdown' +
    DirectorySeparator + 'settings.ini';
end;

function LoadConfig: TClockConfig;
var Ini: TMemIniFile;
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
    Ini.UpdateFile;
  finally
    Ini.Free;
  end;
  if not MoveFileExW(PWideChar(UTF8Decode(Temp)), PWideChar(UTF8Decode(Path)),
    MOVEFILE_REPLACE_EXISTING or $00000008 {MOVEFILE_WRITE_THROUGH}) then
    RaiseLastOSError;
end;

end.
