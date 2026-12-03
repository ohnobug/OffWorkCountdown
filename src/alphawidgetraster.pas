unit AlphaWidgetRaster;
{$mode objfpc}{$H+}
interface
uses Classes,SysUtils,Windows,Types,Graphics,WidgetModel,WidgetRenderer;
type
  TAlphaWidgetRaster=class
  private
    FColorDC,FMaskDC:HDC;
    FColorBitmap,FMaskBitmap,FOldColor,FOldMask:HBITMAP;
    FColorCanvas,FMaskCanvas:TCanvas;
    FColor,FMask:Pointer;
    FWidth,FHeight:Integer;
  public
    constructor Create(Width,Height:Integer);
    destructor Destroy;override;
    procedure Render(M:TClockInstance;const Template:TClockTemplate;UTC:TDateTime;Adjusting:Boolean=False);
    property Pixels:Pointer read FColor;
    property Width:Integer read FWidth;
    property Height:Integer read FHeight;
  end;
implementation
type TPixel=packed record B,G,R,A:Byte;end;TPixels=array[0..$7FFFFFF]of TPixel;PPixels=^TPixels;
constructor TAlphaWidgetRaster.Create(Width,Height:Integer);
var Info:TBitmapInfo;
begin
  inherited Create;FWidth:=Width;FHeight:=Height;FillChar(Info,SizeOf(Info),0);
  Info.bmiHeader.biSize:=SizeOf(Info.bmiHeader);Info.bmiHeader.biWidth:=Width;Info.bmiHeader.biHeight:=-Height;Info.bmiHeader.biPlanes:=1;Info.bmiHeader.biBitCount:=32;Info.bmiHeader.biCompression:=BI_RGB;
  FColorDC:=CreateCompatibleDC(0);FMaskDC:=CreateCompatibleDC(0);
  FColorBitmap:=CreateDIBSection(FColorDC,Info,DIB_RGB_COLORS,FColor,0,0);FMaskBitmap:=CreateDIBSection(FMaskDC,Info,DIB_RGB_COLORS,FMask,0,0);
  if(FColorDC=0)or(FMaskDC=0)or(FColorBitmap=0)or(FMaskBitmap=0)then RaiseLastOSError;
  FOldColor:=SelectObject(FColorDC,FColorBitmap);FOldMask:=SelectObject(FMaskDC,FMaskBitmap);
  FColorCanvas:=TCanvas.Create;FColorCanvas.Handle:=FColorDC;FMaskCanvas:=TCanvas.Create;FMaskCanvas.Handle:=FMaskDC;
end;
destructor TAlphaWidgetRaster.Destroy;
begin
  if FColorCanvas<>nil then begin FColorCanvas.Handle:=0;FColorCanvas.Free;end;
  if FMaskCanvas<>nil then begin FMaskCanvas.Handle:=0;FMaskCanvas.Free;end;
  if FOldColor<>0 then SelectObject(FColorDC,FOldColor);if FOldMask<>0 then SelectObject(FMaskDC,FOldMask);
  if FColorBitmap<>0 then DeleteObject(FColorBitmap);if FMaskBitmap<>0 then DeleteObject(FMaskBitmap);
  if FColorDC<>0 then DeleteDC(FColorDC);if FMaskDC<>0 then DeleteDC(FMaskDC);inherited;
end;
procedure TAlphaWidgetRaster.Render(M:TClockInstance;const Template:TClockTemplate;UTC:TDateTime;Adjusting:Boolean);
var I:Integer;C,A:PPixels;
begin
  if M.TemplateIndex<>33 then raise Exception.Create('Transparent raster is only used by the outline clock');
  RenderWidget(FColorCanvas,Types.Rect(0,0,FWidth,FHeight),M,Template,UTC,True,False);
  RenderWidget(FMaskCanvas,Types.Rect(0,0,FWidth,FHeight),M,Template,UTC,True,True);
  if Adjusting then begin
    FColorCanvas.Brush.Style:=bsClear;FColorCanvas.Pen.Color:=$e97539;FColorCanvas.Pen.Width:=3;FColorCanvas.Rectangle(2,2,FWidth-2,FHeight-2);FColorCanvas.Brush.Style:=bsSolid;
    FMaskCanvas.Brush.Style:=bsClear;FMaskCanvas.Pen.Color:=clWhite;FMaskCanvas.Pen.Width:=3;FMaskCanvas.Rectangle(2,2,FWidth-2,FHeight-2);FMaskCanvas.Brush.Style:=bsSolid;
  end;
  GdiFlush;C:=PPixels(FColor);A:=PPixels(FMask);
  for I:=0 to FWidth*FHeight-1 do begin
    C^[I].A:=A^[I].B;
    // Drawing over black already premultiplies GDI's edge coverage. The
    // separate white mask keeps genuinely black configured hands opaque.
    if C^[I].A=0 then begin C^[I].R:=0;C^[I].G:=0;C^[I].B:=0;end;
  end;
end;
end.
