unit PopupPlacement;

{$mode objfpc}{$H+}

interface

uses Types, Math;

function PopupBounds(const Anchor: TPoint; Width, Height: Integer;
  const WorkArea: TRect): TRect;

implementation

function PopupBounds(const Anchor: TPoint; Width, Height: Integer;
  const WorkArea: TRect): TRect;
var X, Y, MarginX, MarginY: Integer;
begin
  Width := Min(Max(1, Width), Max(1, WorkArea.Right - WorkArea.Left));
  Height := Min(Max(1, Height), Max(1, WorkArea.Bottom - WorkArea.Top));
  MarginX := Min(8, Max(0, (WorkArea.Right - WorkArea.Left - Width) div 2));
  MarginY := Min(8, Max(0, (WorkArea.Bottom - WorkArea.Top - Height) div 2));
  X := Anchor.X + 12;
  Y := Anchor.Y + 12;
  if X + Width > WorkArea.Right - MarginX then X := Anchor.X - Width - 12;
  if Y + Height > WorkArea.Bottom - MarginY then Y := Anchor.Y - Height - 12;
  X := EnsureRange(X, WorkArea.Left + MarginX, WorkArea.Right - MarginX - Width);
  Y := EnsureRange(Y, WorkArea.Top + MarginY, WorkArea.Bottom - MarginY - Height);
  Result := Rect(X, Y, X + Width, Y + Height);
end;

end.
