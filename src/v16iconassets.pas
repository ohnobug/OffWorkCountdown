unit V16IconAssets;
{$mode objfpc}{$H+}
interface
uses Classes,SysUtils,Types,Windows,Graphics;
function TryDrawV16Icon(Canvas:TCanvas;const Bounds:TRect;Kind:Integer;Ink:TColor):Boolean;
implementation
var Images:array[0..8,0..3]of TPortableNetworkGraphic;Attempted:array[0..8,0..3]of Boolean;
function TryDrawV16Icon(Canvas:TCanvas;const Bounds:TRect;Kind:Integer;Ink:TColor):Boolean;
const Names:array[0..3]of string=('normal','selected','blue','white');
var State,Mode:Integer;Base,Path:string;
begin
 Result:=False;if(Kind<0)or(Kind>8)then Exit;
 Ink:=ColorToRGB(Ink);State:=0;
 if(Ink<>RGB($53,$61,$75))and(Ink<>RGB($24,$5F,$C9))and(Ink<>RGB($39,$75,$E9))and(Ink<>clWhite)then Exit;
 if Ink=RGB($24,$5F,$C9)then State:=1 else if Ink=RGB($39,$75,$E9)then State:=2 else if Ink=clWhite then State:=3;
 if not Attempted[Kind,State]then begin
   Attempted[Kind,State]:=True;Base:=ExtractFilePath(ParamStr(0));
   if not DirectoryExists(Base+'assets')then Base:=ExpandFileName(Base+'..')+PathDelim;
   Path:=Base+'assets'+PathDelim+'ui'+PathDelim+'nav-'+IntToStr(Kind)+'-'+Names[State]+'.png';
   if FileExists(Path)then begin Images[Kind,State]:=TPortableNetworkGraphic.Create;try Images[Kind,State].LoadFromFile(Path);except FreeAndNil(Images[Kind,State]);end;end;
 end;
 if Images[Kind,State]=nil then Exit;
 Mode:=SetStretchBltMode(Canvas.Handle,HALFTONE);
 try Canvas.StretchDraw(Bounds,Images[Kind,State]);finally SetStretchBltMode(Canvas.Handle,Mode);end;
 Result:=True;
end;
procedure FreeImages;
var I,J:Integer;
begin for I:=0 to 8 do for J:=0 to 3 do Images[I,J].Free;end;
finalization
 FreeImages;
end.
