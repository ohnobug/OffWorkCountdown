unit CaptureIcons;
{$mode objfpc}{$H+}
interface
uses Classes, Types, Windows, Graphics, Buttons;
type
  TCaptureIconButton=class(TSpeedButton)
  private
    FKind:Integer;
  protected
    procedure Paint; override;
  public
    property Kind:Integer read FKind write FKind;
  end;
procedure DrawCaptureIcon(Target:TCanvas; const Bounds:TRect; Kind:Integer; Ink,Background:TColor);
implementation
procedure DrawCaptureIcon(Target:TCanvas; const Bounds:TRect; Kind:Integer; Ink,Background:TColor);
var B:TBitmap; C:TCanvas; I,J,OldMode:Integer;
  procedure Line(X,Y,EX,EY:Integer);
  begin C.Line(X*4,Y*4,EX*4,EY*4); end;
  procedure Box(L,T,R,D:Integer);
  begin C.Rectangle(L*4,T*4,R*4,D*4); end;
begin
  B:=TBitmap.Create;
  try
    B.SetSize(96,96); C:=B.Canvas; C.Brush.Color:=Background; C.FillRect(0,0,96,96);
    C.Pen.Color:=Ink; C.Pen.Width:=7; C.Brush.Style:=bsClear;
    case Kind of
      0:begin
        Line(4,12,20,12); Line(12,4,12,20); Line(4,12,8,8); Line(4,12,8,16);
        Line(20,12,16,8); Line(20,12,16,16); Line(12,4,8,8); Line(12,4,16,8);
        Line(12,20,8,16); Line(12,20,16,16);
      end;
      1:C.RoundRect(4*4,5*4,20*4,19*4,8,8);
      2:C.Ellipse(4*4,4*4,20*4,20*4);
      3:begin Line(5,19,19,5); Line(10,5,19,5); Line(19,5,19,14); end;
      4:begin
        C.Polygon([Types.Point(80,16),Types.Point(68,8),Types.Point(20,56),Types.Point(12,80),Types.Point(36,72)]);
        Line(7,13,12,18); Line(3,21,21,21);
      end;
      5:begin
        C.Polygon([Types.Point(48,16),Types.Point(80,48),Types.Point(48,80),Types.Point(16,48)]);
        Line(7,18,12,21); C.Pen.Color:=$00BDE9A6; C.Pen.Width:=12; Line(3,22,20,22);
      end;
      6:begin
        for I:=0 to 2 do for J:=0 to 2 do
        begin
          C.Brush.Style:=bsSolid; if (I+J)mod 2=0 then C.Brush.Color:=Ink else C.Brush.Color:=$00837463;
          C.Pen.Style:=psClear; Box(4+I*6,4+J*6,9+I*6,9+J*6);
        end;
      end;
      7:begin Line(4,5,20,5); Line(12,5,12,20); Line(8,20,16,20); end;
      8:begin
        C.Polygon([Types.Point(12,56),Types.Point(52,16),Types.Point(84,48),Types.Point(52,80),Types.Point(36,80)]);
        Line(8,11,16,19); Line(10,21,21,21);
      end;
      9:begin C.Arc(5*4,7*4,21*4,21*4,20*4,18*4,6*4,9*4); Line(5,4,5,11); Line(5,11,12,11); end;
      10:begin C.Arc(3*4,7*4,19*4,21*4,18*4,9*4,4*4,18*4); Line(19,4,19,11); Line(19,11,12,11); end;
      11:begin C.Brush.Style:=bsSolid; C.Brush.Color:=$008DE0B1; C.Ellipse(4*4,4*4,20*4,20*4); end;
      12:begin Box(3,5,17,19); Line(17,9,22,6); Line(22,6,22,18); Line(22,18,17,15); end;
      13:begin Box(3,6,21,19); C.Ellipse(8*4,8*4,16*4,16*4); Line(6,6,8,3); Line(8,3,16,3); Line(16,3,18,6); end;
      14:begin C.Ellipse(9*4,9*4,15*4,15*4); C.Arc(4*4,4*4,20*4,20*4,17*4,5*4,17*4,19*4); C.Arc(1*4,1*4,23*4,23*4,19*4,2*4,19*4,22*4); end;
      15:begin C.Ellipse(3*4,3*4,21*4,21*4); Line(12,6,12,12); Line(12,12,17,15); end;
      16:begin Box(2,5,22,19); Line(6,9,8,9); Line(11,9,13,9); Line(16,9,18,9); Line(6,13,8,13); Line(11,13,13,13); Line(16,13,18,13); Line(7,16,17,16); end;
    end;
    OldMode:=SetStretchBltMode(Target.Handle,HALFTONE);
    try Target.CopyRect(Bounds,C,Types.Rect(0,0,96,96)); finally SetStretchBltMode(Target.Handle,OldMode); end;
  finally B.Free; end;
end;
procedure TCaptureIconButton.Paint;
var Background,Ink:TColor;
begin
  Background:=$00251B11; Ink:=$00E8DED2;
  if Down then begin Background:=$004B4930; Ink:=$00BDE9A6; end
  else if MouseInControl then Background:=$003C3124;
  if not Enabled then Ink:=$00756857;
  Canvas.Brush.Color:=$00251B11; Canvas.FillRect(ClientRect);
  Canvas.Pen.Style:=psClear; Canvas.Brush.Color:=Background;
  Canvas.RoundRect(1,1,Width-1,Height-1,10,10);
  DrawCaptureIcon(Canvas,Types.Rect((Width-22)div 2,(Height-22)div 2,(Width+22)div 2,(Height+22)div 2),FKind,Ink,Background);
end;
end.
