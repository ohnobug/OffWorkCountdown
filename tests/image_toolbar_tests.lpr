program ImageToolbarTests;
{$mode objfpc}{$H+}
uses SysUtils,Types,ImageToolbarPlacement;
var R,Image,Work:TRect;Checks,DPI,I:Integer;
procedure Check(OK:Boolean;const S:string);
begin Inc(Checks);if not OK then raise Exception.Create(S);WriteLn('PASS ',S);end;
procedure Inside;
begin Check((R.Left>=Work.Left)and(R.Top>=Work.Top)and(R.Right<=Work.Right)and(R.Bottom<=Work.Bottom)and(R.Right>R.Left)and(R.Bottom>R.Top),'entire toolbar stays inside the selected monitor');end;
function Overlap:Boolean;
begin Result:=(R.Left<Image.Right)and(R.Right>Image.Left)and(R.Top<Image.Bottom)and(R.Bottom>Image.Top);end;
begin
  try
    for I:=0 to 2 do begin
      DPI:=96+I*48;Work:=Rect(0,0,1920*DPI div 96,1040*DPI div 96);Image:=Rect(200*DPI div 96,200*DPI div 96,800*DPI div 96,600*DPI div 96);
      R:=ImageToolbarBounds(Image,Work,456*DPI div 96,82*DPI div 96,8*DPI div 96);Inside;Check((R.Top=Image.Bottom+8*DPI div 96)and not Overlap,'prefer below with the DPI-scaled logical gap');
      Image:=Rect(200*DPI div 96,700*DPI div 96,800*DPI div 96,1030*DPI div 96);R:=ImageToolbarBounds(Image,Work,456*DPI div 96,82*DPI div 96,8*DPI div 96);Inside;
      Check((R.Bottom=Image.Top-8*DPI div 96)and not Overlap,'bottom-edge image moves the complete toolbar above');
    end;
    Work:=Rect(-1920,-200,0,840);Image:=Rect(-1600,-190,-1200,830);R:=ImageToolbarBounds(Image,Work,456,82,8);Inside;Check((R.Left=Image.Right+8)and not Overlap,'negative-coordinate tall image uses an external side slot');
    Work:=Rect(1920,100,3840,1140);Image:=Rect(3300,110,3820,1130);R:=ImageToolbarBounds(Image,Work,456,82,8);Inside;Check((R.Right=Image.Left-8)and not Overlap,'right-hand monitor uses the available left side');
    Work:=Rect(0,0,1920,1040);Image:=Work;R:=ImageToolbarBounds(Image,Work,456,82,8);Inside;Check(R.Bottom=Work.Bottom,'full-monitor image keeps tools visible at the least-obscuring edge');
    Work:=Rect(0,0,320,240);Image:=Rect(-50,-50,600,400);R:=ImageToolbarBounds(Image,Work,456,82,8);Inside;
    Check(R.Right-R.Left=320,'tiny work area retains a visible bounded toolbar instead of losing it');
    Image:=Rect(20000,20000,20200,20140);Work:=Rect(0,0,1920,1040);R:=ImageToolbarBounds(Image,Work,456,82,8);Inside;
    Check(not Overlap,'offscreen image never moves the toolbar outside the nearest work area');
    WriteLn('PASS ',Checks,' screenshot toolbar placement checks');
  except on E:Exception do begin WriteLn('FAIL ',E.Message);ExitCode:=1;end;end;
end.
