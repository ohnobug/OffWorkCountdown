unit DesktopWallpaperImage;
{$mode objfpc}{$H+}{$codepage utf8}
interface
uses Classes,SysUtils,Types,Math,Windows,ActiveX,Graphics;
type
  TDesktopWallpaperImage=class
  private FPicture:TPicture;FPosition:Integer;FBackground:TColor;
  public
    constructor Create;
    destructor Destroy;override;
    procedure Load(const MonitorBounds:TRect);
    procedure Paint(Canvas:TCanvas;const MonitorBounds,VirtualBounds:TRect);
    property Position:Integer read FPosition;
    property Background:TColor read FBackground;
    property Picture:TPicture read FPicture;
  end;
function WallpaperImageRect(ImageWidth,ImageHeight:Integer;const Bounds:TRect;Position:Integer):TRect;
implementation
uses Registry;
type
  // SDK IDesktopWallpaper vtable prefix, through GetPosition. No external library.
  IDesktopWallpaper=interface(IUnknown)
    ['{B92B56A9-8B55-4E14-9A89-0199BBB6F93B}']
    function SetWallpaper(MonitorID,Wallpaper:PWideChar):HRESULT;stdcall;
    function GetWallpaper(MonitorID:PWideChar;out Wallpaper:PWideChar):HRESULT;stdcall;
    function GetMonitorDevicePathAt(Index:UINT;out MonitorID:PWideChar):HRESULT;stdcall;
    function GetMonitorDevicePathCount(out Count:UINT):HRESULT;stdcall;
    function GetMonitorRECT(MonitorID:PWideChar;out DisplayRect:TRect):HRESULT;stdcall;
    function SetBackgroundColor(Color:COLORREF):HRESULT;stdcall;
    function GetBackgroundColor(out Color:COLORREF):HRESULT;stdcall;
    function SetPosition(Position:Integer):HRESULT;stdcall;
    function GetPosition(out Position:Integer):HRESULT;stdcall;
  end;
const CLSID_DesktopWallpaper:TGUID='{C2CF3110-460E-4FC1-B9D0-8A1C0C9CC4BD}';
constructor TDesktopWallpaperImage.Create;
begin inherited;FPicture:=TPicture.Create;FPosition:=4;FBackground:=TColor(GetSysColor(COLOR_DESKTOP));end;
destructor TDesktopWallpaperImage.Destroy;begin FPicture.Free;inherited;end;
procedure TDesktopWallpaperImage.Load(const MonitorBounds:TRect);
var W:IDesktopWallpaper;HR:HRESULT;Count,I:UINT;ID,Path:PWideChar;R:TRect;C:COLORREF;
  FileName:UnicodeString;Buf:array[0..32767]of WideChar;Reg:TRegistry;S:string;H:THandle;Stream:THandleStream;
begin
  FPicture.Clear;FPosition:=4;FBackground:=TColor(GetSysColor(COLOR_DESKTOP));FileName:='';
  HR:=CoInitializeEx(nil,COINIT_APARTMENTTHREADED);W:=nil;
  try
    if CoCreateInstance(CLSID_DesktopWallpaper,nil,CLSCTX_INPROC_SERVER,IDesktopWallpaper,W)>=0 then begin
      if W.GetBackgroundColor(C)>=0 then FBackground:=TColor(C);
      W.GetPosition(FPosition);
      if(W.GetMonitorDevicePathCount(Count)>=0)and(Count>0)then for I:=0 to Count-1 do begin
        ID:=nil;Path:=nil;
        if W.GetMonitorDevicePathAt(I,ID)<0 then Continue;
        try
          if(W.GetMonitorRECT(ID,R)>=0)and EqualRect(R,MonitorBounds)and(W.GetWallpaper(ID,Path)>=0)and(Path<>nil)then FileName:=UnicodeString(Path);
        finally CoTaskMemFree(Path);CoTaskMemFree(ID);end;
        if FileName<>''then Break;
      end;
    end;
  finally W:=nil;if(HR=S_OK)or(HR=S_FALSE)then CoUninitialize;end;
  if FileName=''then begin
    FillChar(Buf,SizeOf(Buf),0);if SystemParametersInfoW($0073,Length(Buf),@Buf[0],0)then FileName:=UnicodeString(PWideChar(@Buf[0]));
    Reg:=TRegistry.Create(KEY_READ);try Reg.RootKey:=HKEY_CURRENT_USER;if Reg.OpenKeyReadOnly('Control Panel\Desktop')then begin
      if Reg.ValueExists('WallpaperStyle')then begin S:=Reg.ReadString('WallpaperStyle');case StrToIntDef(S,10)of 0:FPosition:=0;2:FPosition:=2;6:FPosition:=3;10:FPosition:=4;22:FPosition:=5;end;end;
      if Reg.ValueExists('TileWallpaper')and(Reg.ReadString('TileWallpaper')='1')then FPosition:=1;
    end;finally Reg.Free;end;
  end;
  if FileName=''then Exit;
  H:=CreateFileW(PWideChar(FileName),GENERIC_READ,FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE,nil,OPEN_EXISTING,FILE_ATTRIBUTE_NORMAL,0);
  if H=INVALID_HANDLE_VALUE then Exit;
  Stream:=THandleStream.Create(H);try try FPicture.LoadFromStream(Stream);except FPicture.Clear;end;finally Stream.Free;CloseHandle(H);end;
end;
function WallpaperImageRect(ImageWidth,ImageHeight:Integer;const Bounds:TRect;Position:Integer):TRect;
var W,H:Integer;Factor:Double;
begin
  Result:=Bounds;if(ImageWidth<=0)or(ImageHeight<=0)then Exit;
  W:=ImageWidth;H:=ImageHeight;
  if Position=2 then Exit;
  if Position in[3,4,5]then begin
    if Position=3 then Factor:=Math.Min((Bounds.Right-Bounds.Left)/ImageWidth,(Bounds.Bottom-Bounds.Top)/ImageHeight)
    else Factor:=Math.Max((Bounds.Right-Bounds.Left)/ImageWidth,(Bounds.Bottom-Bounds.Top)/ImageHeight);
    W:=Round(ImageWidth*Factor);H:=Round(ImageHeight*Factor);
  end;
  Result.Left:=Bounds.Left+((Bounds.Right-Bounds.Left)-W)div 2;Result.Top:=Bounds.Top+((Bounds.Bottom-Bounds.Top)-H)div 2;
  Result.Right:=Result.Left+W;Result.Bottom:=Result.Top+H;
end;
procedure TDesktopWallpaperImage.Paint(Canvas:TCanvas;const MonitorBounds,VirtualBounds:TRect);
var R,Target:TRect;X,Y,W,H:Integer;
begin
  W:=MonitorBounds.Right-MonitorBounds.Left;H:=MonitorBounds.Bottom-MonitorBounds.Top;
  Canvas.Brush.Color:=FBackground;Canvas.FillRect(Types.Rect(0,0,W,H));
  if(FPicture.Graphic=nil)or FPicture.Graphic.Empty then Exit;
  if FPosition=1 then begin
    // Tiles share the virtual-desktop origin, rather than restarting on each screen.
    X:=-(MonitorBounds.Left-VirtualBounds.Left)mod FPicture.Width;if X>0 then Dec(X,FPicture.Width);
    while X<W do begin Y:=-(MonitorBounds.Top-VirtualBounds.Top)mod FPicture.Height;if Y>0 then Dec(Y,FPicture.Height);
      while Y<H do begin Canvas.Draw(X,Y,FPicture.Graphic);Inc(Y,FPicture.Height);end;Inc(X,FPicture.Width);end;
  end else begin
    Target:=MonitorBounds;if FPosition=5 then Target:=VirtualBounds;
    R:=WallpaperImageRect(FPicture.Width,FPicture.Height,Target,FPosition);OffsetRect(R,-MonitorBounds.Left,-MonitorBounds.Top);
    SetStretchBltMode(Canvas.Handle,HALFTONE);SetBrushOrgEx(Canvas.Handle,0,0,nil);Canvas.StretchDraw(R,FPicture.Graphic);
  end;
end;
end.
