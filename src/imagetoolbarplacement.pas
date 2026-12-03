unit ImageToolbarPlacement;
{$mode objfpc}{$H+}
interface
uses Types,Math;
function ImageToolbarBounds(const Image,WorkArea:TRect;Width,Height,Gap:Integer):TRect;
implementation
function ImageToolbarBounds(const Image,WorkArea:TRect;Width,Height,Gap:Integer):TRect;
var Work,Candidate,Best:TRect;X,Y,I:Integer;Overlap,BestOverlap,Distance,BestDistance:Int64;
    Points:array[0..9]of TPoint;
  function ClampX(Value:Integer):Integer;
  begin Result:=EnsureRange(Value,Work.Left,Work.Right-Width);end;
  function ClampY(Value:Integer):Integer;
  begin Result:=EnsureRange(Value,Work.Top,Work.Bottom-Height);end;
  function Fits(const R:TRect):Boolean;
  begin Result:=(R.Left>=Work.Left)and(R.Top>=Work.Top)and(R.Right<=Work.Right)and(R.Bottom<=Work.Bottom);end;
begin
  Work:=WorkArea;if Work.Right<=Work.Left then Work.Right:=Work.Left+1;if Work.Bottom<=Work.Top then Work.Bottom:=Work.Top+1;
  Width:=EnsureRange(Width,1,Work.Right-Work.Left);Height:=EnsureRange(Height,1,Work.Bottom-Work.Top);Gap:=Max(0,Gap);
  X:=ClampX(Image.Left);Candidate:=Rect(X,Image.Bottom+Gap,X+Width,Image.Bottom+Gap+Height);if Fits(Candidate)then Exit(Candidate);
  Candidate:=Rect(X,Image.Top-Gap-Height,X+Width,Image.Top-Gap);if Fits(Candidate)then Exit(Candidate);
  Y:=ClampY(Image.Top);Candidate:=Rect(Image.Right+Gap,Y,Image.Right+Gap+Width,Y+Height);if Fits(Candidate)then Exit(Candidate);
  Candidate:=Rect(Image.Left-Gap-Width,Y,Image.Left-Gap,Y+Height);if Fits(Candidate)then Exit(Candidate);
  // There is no fully external slot. Keep every tool visible inside this
  // monitor and choose the candidate with the least covered image area.
  Points[0]:=Point(X,Work.Bottom-Height);Points[1]:=Point(X,Work.Top);
  Points[2]:=Point(Work.Left,Y);Points[3]:=Point(Work.Right-Width,Y);
  Points[4]:=Point(Work.Left,Work.Top);Points[5]:=Point(Work.Right-Width,Work.Top);
  Points[6]:=Point(Work.Left,Work.Bottom-Height);Points[7]:=Point(Work.Right-Width,Work.Bottom-Height);
  Points[8]:=Point(ClampX(Image.Right+Gap),Y);Points[9]:=Point(ClampX(Image.Left-Gap-Width),Y);
  BestOverlap:=High(Int64);BestDistance:=High(Int64);Best:=Rect(X,ClampY(Image.Bottom+Gap),X+Width,ClampY(Image.Bottom+Gap)+Height);
  for I:=0 to High(Points)do begin
    Candidate:=Rect(Points[I].X,Points[I].Y,Points[I].X+Width,Points[I].Y+Height);
    Overlap:=Int64(Max(0,Min(Candidate.Right,Image.Right)-Max(Candidate.Left,Image.Left)))*Max(0,Min(Candidate.Bottom,Image.Bottom)-Max(Candidate.Top,Image.Top));
    Distance:=Abs(Int64(Candidate.Left)-Image.Left)+Abs(Int64(Candidate.Top)-Image.Bottom-Gap);
    if(Overlap<BestOverlap)or((Overlap=BestOverlap)and(Distance<BestDistance))then begin Best:=Candidate;BestOverlap:=Overlap;BestDistance:=Distance;end;
  end;
  Result:=Best;
end;
end.
