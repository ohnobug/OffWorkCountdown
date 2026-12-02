unit PixelInspector;
{$mode objfpc}{$H+}
interface
uses SysUtils, Types, Windows, Graphics;
function PixelColorText(Color:TColor; HexFormat:Boolean):string;
function PixelPosition(const Local:TPoint; const VirtualBounds:TRect):string;
implementation
function PixelColorText(Color:TColor; HexFormat:Boolean):string;
var C:LongWord;
begin
  C:=ColorToRGB(Color);
  if HexFormat then Result:=Format('#%.2x%.2x%.2x',[GetRValue(C),GetGValue(C),GetBValue(C)])
  else Result:=Format('%d, %d, %d',[GetRValue(C),GetGValue(C),GetBValue(C)]);
end;
function PixelPosition(const Local:TPoint; const VirtualBounds:TRect):string;
begin Result:=Format('(%d, %d)',[Local.X+VirtualBounds.Left,Local.Y+VirtualBounds.Top]); end;
end.
