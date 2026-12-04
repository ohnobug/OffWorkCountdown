unit ImageShadow;
{$mode objfpc}{$H+}
interface
uses Windows, Types, SysUtils, Math;
type
  TImageShadow=class
  private
    FWindow:HWND;
    FBitmap:HBITMAP;
    FDC:HDC;
    FOld:HGDIOBJ;
    FWidth,FHeight:Integer;
    FVisible:Boolean;
    FHasSurface:Boolean;FLastX,FLastY:Integer;
    procedure Build(W,H:Integer);
  public
    constructor Create(Owner:HWND);
    destructor Destroy; override;
    procedure Update(const Bounds:TRect);
    procedure SetVisible(Value:Boolean);
    property Handle:HWND read FWindow;
  end;
function ShadowAlpha(Distance:Double):Byte;
implementation
function NativeUpdateLayeredWindow(Wnd:HWND; Dest:HDC; DestPoint,Size:Pointer; Src:HDC;
  SrcPoint:Pointer; Key:COLORREF; Blend:Pointer; Flags:DWORD):BOOL;
  stdcall; external 'user32.dll' name 'UpdateLayeredWindow';
type TPixelArray=array[0..MaxInt div SizeOf(TRGBQuad)-1]of TRGBQuad; PPixelArray=^TPixelArray;
const Margin=12;
function ShadowAlpha(Distance:Double):Byte;
begin
  if Distance>=Margin then Exit(0);
  Result:=Round(110*Sqr(Max(0,1-Distance/Margin)));
end;
constructor TImageShadow.Create(Owner:HWND);
begin
  inherited Create; FVisible:=True;
  FWindow:=CreateWindowExW(WS_EX_LAYERED or WS_EX_NOACTIVATE or WS_EX_TRANSPARENT or WS_EX_TOOLWINDOW or WS_EX_TOPMOST,
    'STATIC',nil,WS_POPUP,0,0,0,0,Owner,0,HInstance,nil);
  if FWindow=0 then RaiseLastOSError;
  FDC:=CreateCompatibleDC(0);
end;
destructor TImageShadow.Destroy;
begin
  if IsWindow(FWindow) then DestroyWindow(FWindow);
  if FBitmap<>0 then begin SelectObject(FDC,FOld); DeleteObject(FBitmap); end;
  if FDC<>0 then DeleteDC(FDC); inherited Destroy;
end;
procedure TImageShadow.Build(W,H:Integer);
var Info:BITMAPINFO; Bits:Pointer; Pixels:PPixelArray; X,Y,DX,DY,I:Integer; A:Byte;
begin
  if FBitmap<>0 then begin SelectObject(FDC,FOld); DeleteObject(FBitmap); FBitmap:=0; end;
  FillChar(Info,SizeOf(Info),0); Info.bmiHeader.biSize:=SizeOf(BITMAPINFOHEADER);
  Info.bmiHeader.biWidth:=W+Margin*2; Info.bmiHeader.biHeight:=-(H+Margin*2);
  Info.bmiHeader.biPlanes:=1; Info.bmiHeader.biBitCount:=32; Info.bmiHeader.biCompression:=BI_RGB;
  FBitmap:=CreateDIBSection(FDC,Info,DIB_RGB_COLORS,Bits,0,0);
  if FBitmap=0 then RaiseLastOSError;
  FOld:=SelectObject(FDC,FBitmap); Pixels:=PPixelArray(Bits);
  FWidth:=W; FHeight:=H;
  for Y:=0 to H+Margin*2-1 do for X:=0 to W+Margin*2-1 do
  begin
    DX:=Max(Max(Margin-X,X-(Margin+W-1)),0); DY:=Max(Max(Margin-Y,Y-(Margin+H-1)),0);
    if (DX=0)and(DY=0) then A:=0 else A:=ShadowAlpha(Sqrt(Sqr(DX)+Sqr(DY)));
    I:=Y*(W+Margin*2)+X;
    Pixels^[I].rgbRed:=0; Pixels^[I].rgbGreen:=0; Pixels^[I].rgbBlue:=0; Pixels^[I].rgbReserved:=A;
    if ((DX=1)and(DY=0))or((DY=1)and(DX=0)) then
    begin
      Pixels^[I].rgbRed:=Round(A*0.45); Pixels^[I].rgbGreen:=Round(A*0.62); Pixels^[I].rgbBlue:=Round(A*0.76);
    end;
  end;
end;
procedure TImageShadow.Update(const Bounds:TRect);
var P,Zero:TPoint; Size:TSize; Blend:BLENDFUNCTION; W,H:Integer;
begin
  W:=Bounds.Right-Bounds.Left; H:=Bounds.Bottom-Bounds.Top;
  if (W<1)or(H<1) then Exit;
  P:=Types.Point(Bounds.Left-Margin,Bounds.Top-Margin); Zero:=Types.Point(0,0);
  // Windows retains the uploaded layered bitmap. Moving it does not need to
  // upload every transparent pixel in the image-sized shadow again.
  if FHasSurface and(W=FWidth)and(H=FHeight)then begin
    if(P.X<>FLastX)or(P.Y<>FLastY)then
      SetWindowPos(FWindow,0,P.X,P.Y,0,0,SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE);
    FLastX:=P.X;FLastY:=P.Y;Exit;
  end;
  if (W<>FWidth)or(H<>FHeight) then Build(W,H);
  Size.cx:=W+Margin*2; Size.cy:=H+Margin*2;
  Blend.BlendOp:=AC_SRC_OVER; Blend.BlendFlags:=0; Blend.SourceConstantAlpha:=255; Blend.AlphaFormat:=AC_SRC_ALPHA;
  if not NativeUpdateLayeredWindow(FWindow,0,@P,@Size,FDC,@Zero,0,@Blend,2) then RaiseLastOSError;
  FHasSurface:=True;FLastX:=P.X;FLastY:=P.Y;
  if FVisible then ShowWindow(FWindow,SW_SHOWNOACTIVATE) else ShowWindow(FWindow,SW_HIDE);
end;
procedure TImageShadow.SetVisible(Value:Boolean);
begin if FVisible=Value then Exit;FVisible:=Value;if FVisible then ShowWindow(FWindow,SW_SHOWNOACTIVATE)else ShowWindow(FWindow,SW_HIDE);end;
end.
