program V16CheckboxTests;
{$mode objfpc}{$H+}{$codepage utf8}
{$R ../app.res}
uses Interfaces,Forms,SysUtils,Types,Windows,Classes,Controls,Graphics,StdCtrls,V16Style;
type TEvents=class Count:Integer;procedure Changed(Sender:TObject);end;
procedure TEvents.Changed(Sender:TObject);begin Inc(Count);end;
procedure Check(B:Boolean;const S:string);begin if not B then raise Exception.Create(S);WriteLn('PASS ',S);end;
var F:TForm;C:TV16CheckBox;E:TEvents;B:TBitmap;PNG:TPortableNetworkGraphic;I,X,Y,N,DPI:Integer;
begin
 Application.Initialize;ForceDirectories('lib\checkbox-parity');
 for DPI in[96,144,192]do begin
  F:=TForm.CreateNew(nil);E:=TEvents.Create;B:=TBitmap.Create;PNG:=TPortableNetworkGraphic.Create;
  try
   F.Color:=clWhite;F.Font.Name:='Microsoft YaHei UI';F.Font.Height:=-13;F.ClientWidth:=150;F.ClientHeight:=50;
   C:=TV16CheckBox.Create(F);C.Parent:=F;C.SetBounds(10,10,100,24);C.Caption:='启用';C.OnChange:=@E.Changed;
   F.AutoAdjustLayout(lapAutoAdjustForDPI,96,DPI,1,1);F.HandleNeeded;C.HandleNeeded;
   Check(IsWindowUnicode(C.Handle),'Unicode HWND '+IntToStr(DPI));
   SendMessageW(C.Handle,BM_CLICK,0,0);Check(C.Checked and(E.Count=1),'native click fires one change '+IntToStr(DPI));
   SendMessageW(C.Handle,WM_KEYDOWN,VK_SPACE,0);SendMessageW(C.Handle,WM_KEYUP,VK_SPACE,0);Check(not C.Checked and(E.Count=2),'Space toggles once '+IntToStr(DPI));
   C.Checked:=True;B.SetSize(C.Width,C.Height);SendMessageW(C.Handle,WM_PRINTCLIENT,B.Canvas.Handle,PRF_CLIENT);N:=0;
   for Y:=0 to B.Height-1 do for X:=0 to B.Width-1 do if ColorToRGB(B.Canvas.Pixels[X,Y])=ColorToRGB(V16Blue)then Inc(N);
   Check(N>10,'custom blue check pixels '+IntToStr(DPI));PNG.Assign(B);PNG.SaveToFile('lib\checkbox-parity\checked-'+IntToStr(DPI)+'.png');
   C.Checked:=False;SendMessageW(C.Handle,WM_PRINTCLIENT,B.Canvas.Handle,PRF_CLIENT);PNG.Assign(B);PNG.SaveToFile('lib\checkbox-parity\unchecked-'+IntToStr(DPI)+'.png');
  finally PNG.Free;B.Free;E.Free;F.Free;end;
 end;
end.
