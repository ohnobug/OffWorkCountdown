program AlphaWidgetTests;
{$mode objfpc}{$H+}{$codepage utf8}
{$R ../app.res}
uses Interfaces,Forms,Classes,SysUtils,Types,Windows,Graphics,WidgetModel,WidgetManager,AlphaWidgetRaster,CompositionRenderer,AppConfig;
type TPixel=packed record B,G,R,A:Byte;end;TPixels=array[0..$7FFFFFF]of TPixel;PPixels=^TPixels;
var M:TWidgetManager;C:TClockInstance;Raster:TAlphaWidgetRaster;P:PPixels;I,ClearCount,InkCount,BlackCount,Checks:Integer;W:HWND;Base:string;HostClass:array[0..63]of Char;Background:TBitmap;
procedure Check(OK:Boolean;const S:string);
begin Inc(Checks);if not OK then raise Exception.Create(S);WriteLn('PASS ',S);end;
begin
  Application.Initialize;Base:=ExpandFileName('lib\tests\alpha-widget-'+IntToStr(GetCurrentProcessId));ForceDirectories(Base);SetEnvironmentVariable('LOCALAPPDATA',PChar(Base));
  try
    M:=TWidgetManager.Create;
    try
      C:=M.Collection.Add(33);C.Enabled:=False;C.X:=80;C.Y:=80;C.Opacity:=100;C.ClickThrough:=True;
      Raster:=TAlphaWidgetRaster.Create(220,220);
      try
        Raster.Render(C,M.Collection.Template(33),EncodeDate(2026,12,3)+EncodeTime(10,10,20,0));P:=PPixels(Raster.Pixels);ClearCount:=0;InkCount:=0;
        for I:=0 to 220*220-1 do begin if P^[I].A=0 then Inc(ClearCount);if P^[I].A>0 then Inc(InkCount);if(P^[I].R>P^[I].A)or(P^[I].G>P^[I].A)or(P^[I].B>P^[I].A)then raise Exception.Create('non-premultiplied output');end;
        Check((ClearCount>45000)and(InkCount>400),'outline background has true zero alpha, with visible opaque linework');
        Background:=TBitmap.Create;
        try
          Background.SetSize(220,220);Background.Canvas.Brush.Color:=RGB(32,64,96);Background.Canvas.FillRect(0,0,220,220);
          Raster.PaintTo(Background.Canvas,Types.Rect(0,0,220,220));
          Check(ColorToRGB(Background.Canvas.Pixels[0,0])=RGB(32,64,96),'layout preview alpha-composes without black rectangular background');
        finally Background.Free;end;
        WriteLn('ALPHA clear=',ClearCount,' ink=',InkCount,' total=',220*220);
        // The V16 106/160 clock places the twelve-o'clock tick at y=30 in
        // this scaled test surface. Sample the empty interior below that tick.
        Check(P^[70*220+110].A=0,'interior face stays transparent');
        C.HandColor:='0';Raster.Render(C,M.Collection.Template(33),EncodeDate(2026,12,3)+EncodeTime(10,10,20,0));BlackCount:=0;
        for I:=0 to 220*220-1 do if(P^[I].A=255)and(P^[I].R=0)and(P^[I].G=0)and(P^[I].B=0)then Inc(BlackCount);
        Check(BlackCount>50,'configured black hands remain opaque instead of becoming transparent');
      finally Raster.Free;end;
      C.Enabled:=True;M.Refresh;W:=M.WindowFor(C);Check((W<>0)and(M.ErrorText=''),'transparent clock attaches to real desktop layer');
      FillChar(HostClass,SizeOf(HostClass),0);GetClassName(GetParent(W),HostClass,Length(HostClass));WriteLn('DESKTOP HOST ',StrPas(HostClass));
      Check(GetParent(W)<>0,'transparent clock remains embedded');Check(GetProp(W,'OffWorkCountdown.AlphaSurface')=1,'desktop uses the premultiplied alpha surface');
      for I:=0 to 4 do begin Application.ProcessMessages;Sleep(35);end;
      Check(GetProp(W,'OffWorkCountdown.CommittedFrames')>1,'Direct2D alpha pixels actually submit through shared DComp device');
      WriteLn('COMMITTED ALPHA FRAMES ',GetProp(W,'OffWorkCountdown.CommittedFrames'));
      Check(C.Opacity=100,'transparency does not lower the global opacity');
      C.Opacity:=45;M.Refresh;Check(M.ErrorText='','independent global opacity also works with pixel alpha');
      C.Enabled:=False;M.Refresh;
    finally M.Free;end;
    WriteLn('PASS ',Checks,' transparent outline clock checks');
  except on E:Exception do begin WriteLn('FAIL ',E.ClassName,': ',E.Message);Halt(1);end;end;
end.
