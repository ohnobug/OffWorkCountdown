program RecordingFrameParity;
{$mode objfpc}{$H+}{$codepage utf8}
{$R ../app.res}
uses Interfaces,Forms,Classes,SysUtils,Types,Windows,Graphics,Controls,StdCtrls,LMessages,
  CaptureIcons,RegionPicker;
type TFormAccess=class(TForm)procedure PaintInto(DC:HDC);end;
procedure TFormAccess.PaintInto(DC:HDC);
var Old:HDC;
begin Old:=Canvas.Handle;Canvas.Handle:=DC;try Paint;finally Canvas.Handle:=Old;end;end;
var P:TRegionPicker;Bitmap,Sheet:TBitmap;PNG:TPortableNetworkGraphic;Base:string;I:Integer;Button:TCaptureIconButton;
procedure PaintNative(F:TForm);
var R:HRGN;Saved,K,Local:Integer;C:TControl;
begin
  F.HandleNeeded;Bitmap.SetSize(F.Width,F.Height);Bitmap.Canvas.Brush.Color:=clWhite;Bitmap.Canvas.FillRect(0,0,Bitmap.Width,Bitmap.Height);
  R:=CreateRectRgn(0,0,0,0);Saved:=SaveDC(Bitmap.Canvas.Handle);if GetWindowRgn(F.Handle,R)<>ERROR then SelectClipRgn(Bitmap.Canvas.Handle,R);
  Bitmap.Canvas.Brush.Color:=F.Color;Bitmap.Canvas.FillRect(0,0,Bitmap.Width,Bitmap.Height);TFormAccess(F).PaintInto(Bitmap.Canvas.Handle);
  for K:=0 to F.ControlCount-1 do begin C:=F.Controls[K];if not C.Visible then Continue;Local:=SaveDC(Bitmap.Canvas.Handle);SetViewportOrgEx(Bitmap.Canvas.Handle,C.Left,C.Top,nil);IntersectClipRect(Bitmap.Canvas.Handle,0,0,C.Width,C.Height);C.Perform(LM_PAINT,Bitmap.Canvas.Handle,0);RestoreDC(Bitmap.Canvas.Handle,Local);end;
  RestoreDC(Bitmap.Canvas.Handle,Saved);DeleteObject(R);Sheet.Canvas.Draw(F.Left,F.Top,Bitmap);
end;
procedure Save(const Name:string;Menus,Tools:Boolean);
begin
  Sheet.SetSize(900,650);Sheet.Canvas.Brush.Color:=clWhite;Sheet.Canvas.FillRect(0,0,900,650);PaintNative(P);PaintNative(P.Toolbar);PaintNative(P.ResizeGrip);
  if Tools then PaintNative(P.Overlay.Tools);if Menus then begin P.PaintMenuShadow(Sheet.Canvas);PaintNative(P.MenuCanvas);end;
  PNG.Assign(Sheet);PNG.SaveToFile(Base+'\'+Name+'.png');
end;
begin
  Application.Initialize;Base:=ExpandFileName('lib\frame-parity');ForceDirectories(Base);ForceDirectories(Base+'\config');SetEnvironmentVariable('LOCALAPPDATA',PChar(Base+'\config'));
  P:=TRegionPicker.CreatePicker(Types.Rect(67,57,473,513),'开始录屏',True);Bitmap:=TBitmap.Create;Sheet:=TBitmap.Create;PNG:=TPortableNetworkGraphic.Create;
  try
    Save('native',False,False);
    for I:=0 to P.Toolbar.ControlCount-1 do if(P.Toolbar.Controls[I]is TCaptureIconButton)and(TCaptureIconButton(P.Toolbar.Controls[I]).Kind=4)then begin Button:=TCaptureIconButton(P.Toolbar.Controls[I]);Button.Click;end;
    for I:=0 to P.Toolbar.ControlCount-1 do if(P.Toolbar.Controls[I]is TCaptureIconButton)and(TCaptureIconButton(P.Toolbar.Controls[I]).Kind=17)then TCaptureIconButton(P.Toolbar.Controls[I]).Click;
    Save('native-open',True,True);
    P.MenuCanvas.Perform(LM_MOUSEMOVE,0,(18 shl 16)or 25);Save('native-hover',True,True);
    for I:=0 to P.Toolbar.ControlCount-1 do if(P.Toolbar.Controls[I]is TCaptureIconButton)and(TCaptureIconButton(P.Toolbar.Controls[I]).Kind=20)then TCaptureIconButton(P.Toolbar.Controls[I]).Click;
    Save('native-opacity',True,True);
    WriteLn('PASS native V5 ready/menu/draw/hover/opacity states rendered from actual controls');
  finally P.Free;Bitmap.Free;Sheet.Free;PNG.Free;end;
end.
