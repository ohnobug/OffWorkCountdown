program ShareQRTests;
{$mode objfpc}{$H+}{$codepage utf8}
{$R ../app.res}
uses Interfaces,Forms,Classes,SysUtils,Types,Graphics,Controls,StdCtrls,ExtCtrls,ShareQREncoder,ShareQRDialog,QRDecoder,TestWindowIsolation;
var Code:TShareQR;Pic:TBitmap;Results:TQRCodeResults;Error,URL,SVG:string;X,Y,I,Checks:Integer;Failed:Boolean;Dialog:TShareQRForm;Buttons:Integer;
procedure Check(Value:Boolean;const Text:string);begin Inc(Checks);if not Value then raise Exception.Create(Text);WriteLn('PASS ',Text);end;
procedure Verify(const Value:string);
begin
 Code:=EncodeShareQRCode(Value);Check((Code.Size>=21)and(Length(Code.Modules)=Code.Size*Code.Size),'native encoder returns a complete QR matrix');
 Pic.SetSize((Code.Size+8)*6,(Code.Size+8)*6);Pic.Canvas.Brush.Color:=clWhite;Pic.Canvas.FillRect(Pic.Canvas.ClipRect);Pic.Canvas.Brush.Color:=clBlack;
 for Y:=0 to Code.Size-1 do for X:=0 to Code.Size-1 do if Code.Modules[Y*Code.Size+X]<>0 then Pic.Canvas.FillRect((X+4)*6,(Y+4)*6,(X+5)*6,(Y+5)*6);
 Check(DecodeQRCode(Pic,Results,Error)and(Length(Results)=1)and(string(Results[0].Text)=Value),'real native decoder recovers the exact address');
 SVG:=string(ShareQRCodeSVG(Value));Check((Pos('viewBox=',SVG)>0)and(Pos('<script',SVG)=0)and(Pos('<foreignObject',SVG)=0)and(Pos('http://www.w3.org/2000/svg',SVG)>0),'SVG consists only of local geometric modules');
end;
begin
 Application.Initialize;HideTestApplicationWindow;Pic:=TBitmap.Create;Dialog:=nil;
 try
  try
   URL:='http://192.168.204.81:8080/share/';Verify(URL);
   Verify('http://192.168.204.81:8080/share/%E6%96%87%E4%BB%B6%E5%A4%B9/');
   Verify('http://127.0.0.1:8080/'+StringOfChar('x',64)+'/');
   Failed:=False;try EncodeShareQRCode('');except on EConvertError do Failed:=True;end;Check(Failed,'empty address does not create a misleading QR');
   Failed:=False;try EncodeShareQRCode(StringOfChar('x',2049));except on EConvertError do Failed:=True;end;Check(Failed,'overlong URL produces a readable error');
   Dialog:=TShareQRForm.CreateForAddress(nil,URL);Dialog.Position:=poDesigned;Dialog.SetBounds(20000,20000,Dialog.Width,Dialog.Height);
   Check(TEdit(Dialog.FindComponent('ShareQRCodeURL')).Text=URL,'native dialog shows the complete committed URL');
   Check(Dialog.FindComponent('ShareQRCodeImage')is TPaintBox,'native dialog draws a real QR without a browser');
   Buttons:=0;for I:=0 to Dialog.ComponentCount-1 do if Dialog.Components[I]is TButton then begin Inc(Buttons);Check(TButton(Dialog.Components[I]).Top+TButton(Dialog.Components[I]).Height<Dialog.ClientHeight,'dialog actions retain bottom padding');end;
   Check((Buttons=2)and not Dialog.Visible and TestApplicationWindowIsolated,'test does not show a desktop QR dialog or change clipboard');
   WriteLn('PASS ',Checks,' generated sharing QR and native dialog checks');
  except on E:Exception do begin WriteLn('FAIL ',E.Message);ExitCode:=1;end;end;
 finally Dialog.Free;Pic.Free;end;
end.
