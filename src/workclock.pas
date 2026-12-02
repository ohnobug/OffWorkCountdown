unit WorkClock;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses SysUtils, DateUtils, Math;

type
  TWorkState = (ssBefore, ssWorking, ssFinished);
  TShiftInfo = record
    State: TWorkState;
    StartsAt, EndsAt, NextStart: TDateTime;
    RemainingSeconds: Int64;
    RemainingMilliseconds: Int64;
    Progress: Double;
  end;

function CalculateShift(AtTime: TDateTime; StartMinute, EndMinute: Integer): TShiftInfo;
function CountdownText(Seconds: Int64): string;
function CountdownMillisecondsText(Milliseconds: Int64): string;
function MinuteText(Value: Integer): string;

implementation

function CalculateShift(AtTime: TDateTime; StartMinute, EndMinute: Integer): TShiftInfo;
var
  DayStart: TDateTime;
begin
  if (StartMinute < 0) or (StartMinute > 1439) or
     (EndMinute < 0) or (EndMinute > 1439) or (StartMinute = EndMinute) then
    raise EArgumentException.Create('上下班时间必须不同，且处于 00:00 至 23:59。');
  DayStart := Trunc(AtTime);
  Result.StartsAt := DayStart + StartMinute / 1440;
  Result.EndsAt := DayStart + EndMinute / 1440;
  if EndMinute < StartMinute then
  begin
    // After midnight, the active shift started on the previous calendar day.
    if AtTime < Result.EndsAt then
      Result.StartsAt := Result.StartsAt - 1
    else if AtTime < Result.StartsAt then
      Result.StartsAt := Result.StartsAt - 1
    else
      Result.EndsAt := Result.EndsAt + 1;
  end;
  Result.NextStart := Result.StartsAt;
  if AtTime < Result.StartsAt then
  begin
    Result.State := ssBefore;
    Result.Progress := 0;
  end
  else if AtTime < Result.EndsAt then
  begin
    Result.State := ssWorking;
    Result.Progress := EnsureRange((AtTime - Result.StartsAt) /
      (Result.EndsAt - Result.StartsAt), 0.0, 1.0);
    Result.NextStart := Result.StartsAt + 1;
  end
  else
  begin
    Result.State := ssFinished;
    Result.Progress := 1;
    Result.NextStart := Result.StartsAt + 1;
  end;
  if Result.State = ssFinished then Result.RemainingMilliseconds := 0
  else Result.RemainingMilliseconds := Max(Int64(0), Round(
    (Result.EndsAt - AtTime) * MSecsPerDay));
  Result.RemainingSeconds := (Result.RemainingMilliseconds + 999) div 1000;
end;

function CountdownText(Seconds: Int64): string;
begin
  Seconds := Max(Int64(0), Seconds);
  Result := Format('%.2d:%.2d:%.2d', [Seconds div 3600,
    (Seconds mod 3600) div 60, Seconds mod 60]);
end;

function CountdownMillisecondsText(Milliseconds: Int64): string;
begin
  Milliseconds := Max(Int64(0), Milliseconds);
  Result := CountdownText(Milliseconds div 1000) +
    Format('.%.3d', [Milliseconds mod 1000]);
end;

function MinuteText(Value: Integer): string;
begin
  Result := Format('%.2d:%.2d', [Value div 60, Value mod 60]);
end;

end.
