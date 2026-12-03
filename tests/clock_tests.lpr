program ClockTests;

{$mode objfpc}{$H+}{$codepage utf8}

uses SysUtils, DateUtils, Math, Windows, fpjson, ConfigStore, WorkClock, AppConfig;

var Count: Integer = 0; I: TShiftInfo; C, Loaded: TClockConfig;
  Rejected: Boolean; TestDir: string; G:TGUID;O,Future:TJSONObject;

procedure Check(Condition: Boolean; const Name: string);
begin
  Inc(Count);
  if not Condition then begin WriteLn('FAIL: ', Name); Halt(1); end;
end;

function At(H, M, S: Integer; MS: Integer = 0): TDateTime;
begin
  Result := EncodeDate(2026, 12, 2) + EncodeTime(H, M, S, MS);
end;

begin
  SetMultiByteConversionCodePage(CP_UTF8);SetMultiByteRTLFileSystemCodePage(CP_UTF8);DefaultSystemCodePage:=CP_UTF8;
  I := CalculateShift(At(8, 0, 0), 540, 1080);
  Check(I.State = ssBefore, 'before work');
  Check(I.RemainingSeconds = 36000, 'before work target is today end');
  I := CalculateShift(At(9, 0, 0), 540, 1080);
  Check((I.State = ssWorking) and (I.RemainingSeconds = 32400), 'exact start');
  I := CalculateShift(At(13, 30, 0), 540, 1080);
  Check(Abs(I.Progress - 0.5) < 0.00001, 'half progress');
  I := CalculateShift(At(17, 59, 59), 540, 1080);
  Check(I.RemainingSeconds = 1, 'last second');
  I := CalculateShift(At(17, 59, 59, 123), 540, 1080);
  Check(I.RemainingMilliseconds = 877, 'subsecond countdown');
  I := CalculateShift(At(17, 59, 59, 999), 540, 1080);
  Check(I.RemainingMilliseconds = 1, 'last millisecond');
  I := CalculateShift(At(18, 0, 0), 540, 1080);
  Check((I.State = ssFinished) and (I.RemainingSeconds = 0), 'exact end');
  Check(I.RemainingMilliseconds = 0, 'milliseconds stop at end');
  Check(Abs(I.NextStart - (At(9, 0, 0) + 1)) < 0.00001, 'next workday');
  I := CalculateShift(At(23, 0, 0), 1320, 360);
  Check((I.State = ssWorking) and (I.RemainingSeconds = 25200), 'night shift before midnight');
  I := CalculateShift(At(2, 0, 0), 1320, 360);
  Check((I.State = ssWorking) and (I.RemainingSeconds = 14400), 'night shift after midnight');
  Check(Abs(I.Progress - 0.5) < 0.00001, 'night progress');
  I := CalculateShift(At(6, 0, 0), 1320, 360);
  Check((I.State = ssFinished) and (I.RemainingSeconds = 0), 'night exact end');
  Check(Abs(I.NextStart - At(22, 0, 0)) < 0.00001, 'night next start');
  I := CalculateShift(At(22, 0, 0), 1320, 360);
  Check((I.State = ssWorking) and (I.RemainingSeconds = 28800), 'night exact start');
  I := CalculateShift(At(23, 59, 59), 540, 0);
  Check(I.RemainingSeconds = 1, 'midnight end');
  I := CalculateShift(At(0, 0, 0), 540, 0);
  Check(I.State = ssFinished, 'midnight completion');
  Check(CountdownText(3661) = '01:01:01', 'formatted countdown');
  Check(CountdownText(-1) = '00:00:00', 'no negative countdown');
  Check(CountdownMillisecondsText(3661007) = '01:01:01.007', 'millisecond formatting');
  Check(CountdownMillisecondsText(-1) = '00:00:00.000', 'no negative milliseconds');
  Check(MinuteText(7) = '00:07', 'minute padding');
  Rejected := False;
  try I := CalculateShift(At(9, 0, 0), 540, 540);
  except on E: EArgumentException do Rejected := True; end;
  Check(Rejected, 'reject identical times');
  // Isolate persistence checks from the real user's settings.
  CreateGUID(G);TestDir:=GetTempDir+'OffWorkCountdown-tests-'+GUIDToString(G);
  SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(TestDir)));
  C := LoadConfig;
  Check((C.StartMinute = 540) and not C.HasPosition, 'first-run defaults');
  Check(not FileExists(ConfigFileName),'default reads leave config absent');
  Check(ExtractFileName(ConfigFileName)='config.json','clock uses unified JSON filename');
  O:=LoadConfigObject('app');try Future:=TJSONObject.Create;Future.Add('keep','未来文字');O.Add('FutureGroup',Future);SaveConfigValue('app',O);finally O.Free;end;
  Check(not C.ShowTitle and not C.ShowProgress, 'title and progress hidden by default');
  Check(C.OpacityPercent = 90, 'default opacity');
  Check(C.CurrencyText = '', 'currency prefix hidden by default');
  Check(C.ShowDigital and C.ShowIncome and not C.ShowAnalog, 'default display composition');
  C.StartMinute := 1320; C.EndMinute := 360;
  C.X := -1200; C.Y := 80; C.HasPosition := True; C.Docked := True;
  C.ShowTitle := True; C.ShowProgress := True;
  C.OpacityPercent := 64;
  C.DailyPayCents := 12345; C.MorningMinutes := 210; C.AfternoonMinutes := 240;
  C.StartLabel := ''; C.EndLabel := ''; C.IncomeLabel := ''; C.CurrencyText := '$';
  C.LayoutStyle := 2; C.ShowDigital := False; C.ShowAnalog := True;
  SaveConfig(C);
  Loaded := LoadConfig;
  Check((Loaded.StartMinute = 1320) and (Loaded.EndMinute = 360) and
    (Loaded.X = -1200) and Loaded.Docked, 'settings round trip with negative monitor coordinates');
  Check(Loaded.ShowTitle and Loaded.ShowProgress, 'persist enabled display options');
  Check(Loaded.OpacityPercent = 64, 'persist opacity');
  Check((Loaded.DailyPayCents = 12345) and (Loaded.MorningMinutes = 210) and
    (Loaded.AfternoonMinutes = 240), 'persist paid work schedule');
  Check((Loaded.StartLabel = '') and (Loaded.EndLabel = '') and (Loaded.IncomeLabel = ''),
    'empty labels stay empty');
  Check((Loaded.CurrencyText = '$') and (Loaded.LayoutStyle = 2) and Loaded.ShowAnalog and
    not Loaded.ShowDigital, 'persist currency and clock layout');
  C.ShowTitle := False; C.ShowProgress := False;
  C.CurrencyText := '';
  SaveConfig(C);
  Loaded := LoadConfig;
  Check(not Loaded.ShowTitle and not Loaded.ShowProgress, 'persist disabled display options');
  Check(Loaded.CurrencyText = '', 'currency prefix can be cleared');
  O:=LoadConfigObject('app');try Check((O.Find('FutureGroup')is TJSONObject)and(O.Objects['FutureGroup'].Get('keep','')='未来文字'),'typed clock writes preserve unknown JSON groups');finally O.Free;end;
  C.StartMinute := 2000;
  C.OpacityPercent := 999;
  SaveConfig(C);
  Loaded := LoadConfig;
  Check((Loaded.StartMinute = 540) and (Loaded.EndMinute = 1080), 'invalid schedule recovery');
  Check(Loaded.OpacityPercent = 90, 'invalid opacity recovery');
  Check(not FileExists(ExtractFilePath(ConfigFileName)+'settings.ini'),'no legacy clock INI is written');
  SysUtils.DeleteFile(ConfigFileName+'.bak');
  SysUtils.DeleteFile(ConfigFileName);
  RemoveDir(ExtractFileDir(ConfigFileName));
  RemoveDir(TestDir);
  WriteLn('PASS: ', Count, ' checks');
end.
