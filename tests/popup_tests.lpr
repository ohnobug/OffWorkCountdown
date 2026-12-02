program PopupTests;

{$mode objfpc}{$H+}

uses SysUtils, Types, PopupPlacement;

var Count: Integer = 0; Area, R: TRect; I, J: Integer;

procedure Check(Condition: Boolean; const Name: string);
begin
  Inc(Count);
  if not Condition then begin WriteLn('FAIL: ', Name); Halt(1); end;
end;

procedure CheckPlacement(const Anchor: TPoint; const Work: TRect; W, H: Integer);
var B: TRect;
begin
  B := PopupBounds(Anchor, W, H, Work);
  Check((B.Left >= Work.Left) and (B.Top >= Work.Top) and
    (B.Right <= Work.Right) and (B.Bottom <= Work.Bottom) and
    (B.Right > B.Left) and (B.Bottom > B.Top), 'popup stays inside monitor work area');
end;

begin
  Area := Rect(0, 0, 1920, 1032);
  // All four edges and corners, including a cursor over the taskbar.
  CheckPlacement(Point(0, 0), Area, 288, 164);
  CheckPlacement(Point(1919, 0), Area, 288, 164);
  CheckPlacement(Point(0, 1031), Area, 288, 164);
  CheckPlacement(Point(1919, 1031), Area, 288, 164);
  CheckPlacement(Point(0, 516), Area, 288, 164);
  CheckPlacement(Point(1919, 516), Area, 288, 164);
  CheckPlacement(Point(960, 0), Area, 288, 164);
  CheckPlacement(Point(960, 1031), Area, 288, 164);
  CheckPlacement(Point(960, 1079), Area, 288, 164);
  R := PopupBounds(Point(1919, 1031), 288, 164, Area);
  Check((R.Right < 1919) and (R.Bottom < 1031), 'bottom right opens above and to the left');
  R := PopupBounds(Point(400, 400), 288, 164, Area);
  Check((R.Left > 400) and (R.Top > 400), 'unconstrained popup opens beside the click');
  CheckPlacement(Point(-1919, 20), Rect(-1840, 0, 0, 1080), 288, 164);
  CheckPlacement(Point(-1, 1079), Rect(-1920, 48, 0, 1080), 288, 164);
  CheckPlacement(Point(-1, -1), Rect(-1280, -1024, 0, 0), 288, 164);
  CheckPlacement(Point(2879, 1559), Rect(0, 0, 2880, 1560), 432, 246);
  CheckPlacement(Point(200, 100), Rect(10, 20, 220, 120), 288, 164);
  for I := 0 to 4 do
    for J := 0 to 4 do
    begin
      CheckPlacement(Point(I * 480, J * 258), Area, 288, 164);
      CheckPlacement(Point(-1920 + I * 480, J * 258), Rect(-1920, 0, 0, 1032), 288, 164);
    end;
  WriteLn('PASS: ', Count, ' popup edge and placement checks');
end.
