unit AnnotationCursor;
{$mode objfpc}{$H+}
interface
uses Windows,Forms,Controls,Graphics,Types,Math,SysUtils;
function PenToolCursor(DPI:Integer):TCursor;
implementation
const CursorBase=24000;
var Handles:array[4..12]of HCURSOR;
function PenToolCursor(DPI:Integer):TCursor;
var Step,Size:Integer;Mask:TBitmap;Info:TIconInfo;Points:array[0..4]of TPoint;
  procedure Shape(const Values:array of TPoint;Offset:Integer;Ink:TColor);
  var J:Integer;
  begin
    for J:=0 to High(Values)do Points[J]:=Types.Point(MulDiv(Values[J].X,Size,32),Offset+MulDiv(Values[J].Y,Size,32));
    Mask.Canvas.Brush.Color:=Ink;Mask.Canvas.Pen.Color:=Ink;Mask.Canvas.Polygon(Points);
  end;
begin
  Step:=EnsureRange((DPI+12)div 24,4,12);Size:=Step*8;Result:=CursorBase+Step;
  if Handles[Step]<>0 then Exit;
  Mask:=TBitmap.Create;
  try
    Mask.PixelFormat:=pf1bit;Mask.SetSize(Size,Size*2);
    Mask.Canvas.Brush.Color:=clWhite;Mask.Canvas.FillRect(0,0,Size,Size);
    Mask.Canvas.Brush.Color:=clBlack;Mask.Canvas.FillRect(0,Size,Size,Size*2);
    Shape([Types.Point(3,29),Types.Point(7,18),Types.Point(23,2),Types.Point(29,8),Types.Point(13,24)],0,clBlack);
    Shape([Types.Point(3,29),Types.Point(7,18),Types.Point(23,2),Types.Point(29,8),Types.Point(13,24)],Size,clWhite);
    Shape([Types.Point(5,26),Types.Point(9,19),Types.Point(23,5),Types.Point(26,8),Types.Point(12,22)],Size,clBlack);
    FillChar(Info,SizeOf(Info),0);Info.fIcon:=False;Info.xHotspot:=MulDiv(3,Size,32);Info.yHotspot:=MulDiv(29,Size,32);Info.hbmMask:=Mask.Handle;
    Handles[Step]:=CreateIconIndirect(Info);if Handles[Step]=0 then RaiseLastOSError;
    Screen.Cursors[Result]:=Handles[Step];
  finally Mask.Free;end;
end;
procedure ReleaseCursors;
var I:Integer;
begin for I:=Low(Handles)to High(Handles)do if Handles[I]<>0 then begin Screen.Cursors[CursorBase+I]:=0;DestroyCursor(Handles[I]);end;end;
finalization ReleaseCursors;
end.
