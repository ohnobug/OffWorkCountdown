program IncomeTests;
{$mode objfpc}{$H+}{$codepage utf8}
uses SysUtils, DateUtils, WorkClock;
var S: TWorkSchedule; I: TShiftInfo; Count: Integer = 0; Err: string;

procedure Check(C: Boolean; const Name: string);
begin
  Inc(Count); if not C then begin WriteLn('FAIL: ', Name); Halt(1); end;
end;
function At(H, M: Integer; Sec: Integer = 0; MS: Integer = 0): TDateTime;
begin Result := EncodeDate(2026, 12, 2) + EncodeTime(H, M, Sec, MS); end;

begin
  S.StartMinute := 540; S.EndMinute := 1080;
  S.MorningMinutes := 180; S.AfternoonMinutes := 300;
  S.WorkDaysMask := 31; S.DailyPayCents := 30000;
  Check(ValidateSchedule(S, Err), 'default split schedule');
  I := CalculateSchedule(At(8, 0), S);
  Check((I.IncomeCents = 0) and (I.State = ssBefore), 'no income before work');
  I := CalculateSchedule(At(9, 0, 0, 959), S);
  Check(I.IncomeCents = 0, 'no cent credited early');
  I := CalculateSchedule(At(9, 0, 0, 960), S);
  Check(I.IncomeCents = 1, 'first earned cent');
  I := CalculateSchedule(At(12, 0), S);
  Check((I.State = ssBreak) and (I.IncomeCents = 11250), 'morning complete');
  Check(I.RemainingMilliseconds = 21600000, 'countdown includes lunch');
  I := CalculateSchedule(At(12, 59, 59, 999), S);
  Check((I.State = ssBreak) and (I.IncomeCents = 11250), 'lunch does not earn');
  I := CalculateSchedule(At(13, 0), S);
  Check((I.State = ssWorking) and (I.IncomeCents = 11250), 'afternoon resumes at boundary');
  I := CalculateSchedule(At(14, 0), S);
  Check(I.IncomeCents = 15000, 'half paid day');
  I := CalculateSchedule(At(18, 0), S);
  Check((I.State = ssFinished) and (I.IncomeCents = 30000), 'exact end equals daily pay');
  Check(I.PaidMilliseconds = 28800000, 'eight hours excludes lunch');
  I := CalculateSchedule(At(23, 0), S);
  Check(I.IncomeCents = 30000, 'after work stays at daily pay');
  I := CalculateSchedule(EncodeDate(2026,12,5) + EncodeTime(14,0,0,0), S);
  Check((I.State = ssRest) and (I.IncomeCents = 0), 'non working day');
  Check(Trunc(I.NextStart) = EncodeDate(2026,12,7), 'next Monday');
  S.MorningMinutes := 400; S.AfternoonMinutes := 400;
  Check(not ValidateSchedule(S, Err), 'reject overlapping hours');
  S.MorningMinutes := 0; S.AfternoonMinutes := 0;
  Check(not ValidateSchedule(S, Err), 'reject zero paid duration');
  S.StartMinute := 1320; S.EndMinute := 360;
  S.MorningMinutes := 180; S.AfternoonMinutes := 240;
  I := CalculateSchedule(At(1,30), S);
  Check((I.State = ssBreak) and (I.PaidMilliseconds = 10800000), 'overnight rest');
  I := CalculateSchedule(At(4,0), S);
  Check(I.PaidMilliseconds = 18000000, 'overnight paid time');
  I := CalculateSchedule(At(6,0), S);
  Check((I.State = ssFinished) and (I.IncomeCents = 30000), 'overnight final pay');
  S.DailyPayCents := 100000000;
  I := CalculateSchedule(At(6,0), S);
  Check(I.IncomeCents = 100000000, 'large daily pay uses integer cents safely');
  Check(MoneyText(1) = '0.01', 'format one cent');
  Check(MoneyText(30000) = '300.00', 'format daily pay');
  WriteLn('PASS: ', Count, ' income and work schedule checks');
end.
