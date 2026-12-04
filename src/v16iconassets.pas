unit V16IconAssets;
{$mode objfpc}{$H+}
interface
uses Classes,SysUtils,Types,Windows,Graphics;
function TryDrawV16Icon(Canvas:TCanvas;const Bounds:TRect;Kind:Integer;Ink:TColor):Boolean;
{$ifdef V16_ICON_ASSET_TESTS}
function V16IconCacheCount:Integer;
procedure ResetV16IconAssets;
{$endif}
implementation
uses ToolsConfig,IntfGraphics,FPImage;
type
 TIconPixel=packed record B,G,R,A:Byte;end;
 TIconPixels=array of TIconPixel;
 TIconSource=class
  W,H:Integer;
  Pixels:TIconPixels;
  constructor Create(Image:TPortableNetworkGraphic);
 end;
 TScaledIcon=class
  Kind,State,W,H:Integer;
  DC:HDC;Bitmap:HBITMAP;Previous:HGDIOBJ;
  constructor Create(Source:TIconSource;AWidth,AHeight:Integer);
  destructor Destroy;override;
 end;
const MaxCachedIcons=256;MaxCacheBytes=4*1024*1024;MaxTargetSize=512;
var Sources:array[0..8,0..3]of TIconSource;
 Attempted:array[0..8,0..3]of Boolean;
 Scaled:TList;CacheBytes:SizeInt;
function IconAlphaBlend(Dest:HDC;X,Y,W,H:Integer;Source:HDC;SX,SY,SW,SH:Integer;Blend:TBlendFunction):BOOL;stdcall;external 'msimg32.dll' name 'AlphaBlend';
constructor TIconSource.Create(Image:TPortableNetworkGraphic);
var Raw:TLazIntfImage;X,Y:Integer;Color:TFPColor;Pixel:TIconPixel;
begin
 inherited Create;W:=Image.Width;H:=Image.Height;
 if(W<=0)or(H<=0)or(W>4096)or(H>4096)then raise EInvalidGraphic.Create('Invalid icon size');
 SetLength(Pixels,W*H);Raw:=Image.CreateIntfImage;
 try
  for Y:=0 to H-1 do for X:=0 to W-1 do begin
   Color:=Raw.Colors[X,Y];Pixel.A:=(Color.Alpha+128)div 257;
   // Filter premultiplied BGRA, avoiding fringes at transparent boundaries.
   Pixel.R:=(((Color.Red+128)div 257)*Pixel.A+127)div 255;
   Pixel.G:=(((Color.Green+128)div 257)*Pixel.A+127)div 255;
   Pixel.B:=(((Color.Blue+128)div 257)*Pixel.A+127)div 255;
   Pixels[Y*W+X]:=Pixel;
  end;
 finally Raw.Free;end;
end;
function Min(A,B:Integer):Integer;inline;
begin if A<B then Result:=A else Result:=B;end;
function Max(A,B:Integer):Integer;inline;
begin if A>B then Result:=A else Result:=B;end;
constructor TScaledIcon.Create(Source:TIconSource;AWidth,AHeight:Integer);
var Info:TBitmapInfo;Bits:Pointer;X,Y,SX,SY,X0,X1,Y0,Y1,WX,WY:Integer;
 Weight,Area,Half,SB,SG,SR,SA:Int64;P:TIconPixel;Target:TIconPixel;
begin
 inherited Create;W:=AWidth;H:=AHeight;
 FillChar(Info,SizeOf(Info),0);Info.bmiHeader.biSize:=SizeOf(Info.bmiHeader);
 Info.bmiHeader.biWidth:=W;Info.bmiHeader.biHeight:=-H;
 Info.bmiHeader.biPlanes:=1;Info.bmiHeader.biBitCount:=32;Info.bmiHeader.biCompression:=BI_RGB;
 DC:=CreateCompatibleDC(0);if DC=0 then RaiseLastOSError;
 Bitmap:=CreateDIBSection(DC,Info,DIB_RGB_COLORS,Bits,0,0);if(Bitmap=0)or(Bits=nil)then RaiseLastOSError;
 Previous:=SelectObject(DC,Bitmap);if(Previous=0)or(Previous=HGDIOBJ(-1))then RaiseLastOSError;
 // Integer box-area integration handles fractional 96 -> 17 ratios exactly.
 // All four channels use identical coverage; the cached DIB is physical size.
 Area:=Int64(Source.W)*Source.H;Half:=Area div 2;
 for Y:=0 to H-1 do begin
  Y0:=Y*Source.H div H;Y1:=((Y+1)*Source.H+H-1)div H-1;
  for X:=0 to W-1 do begin
   X0:=X*Source.W div W;X1:=((X+1)*Source.W+W-1)div W-1;
   SB:=0;SG:=0;SR:=0;SA:=0;
   for SY:=Y0 to Y1 do begin
    WY:=Min((SY+1)*H,(Y+1)*Source.H)-Max(SY*H,Y*Source.H);
    for SX:=X0 to X1 do begin
     WX:=Min((SX+1)*W,(X+1)*Source.W)-Max(SX*W,X*Source.W);
     Weight:=Int64(WX)*WY;P:=Source.Pixels[SY*Source.W+SX];
     Inc(SB,Int64(P.B)*Weight);Inc(SG,Int64(P.G)*Weight);
     Inc(SR,Int64(P.R)*Weight);Inc(SA,Int64(P.A)*Weight);
    end;
   end;
   Target.B:=(SB+Half)div Area;Target.G:=(SG+Half)div Area;
   Target.R:=(SR+Half)div Area;Target.A:=(SA+Half)div Area;
   Move(Target,PByte(PtrUInt(Bits)+SizeOf(Target)*(Y*W+X))^,SizeOf(Target));
  end;
 end;
end;
destructor TScaledIcon.Destroy;
begin
 if(DC<>0)and(Previous<>0)and(Previous<>HGDIOBJ(-1))then SelectObject(DC,Previous);
 if Bitmap<>0 then DeleteObject(Bitmap);if DC<>0 then DeleteDC(DC);inherited Destroy;
end;
function LoadSource(Kind,State:Integer):TIconSource;
const Names:array[0..3]of string=('normal','selected','blue','white');
var Image:TPortableNetworkGraphic;Path:string;
begin
 if not Attempted[Kind,State]then begin
  Attempted[Kind,State]:=True;Path:=IncludeTrailingPathDelimiter(ToolsRoot)+'assets'+PathDelim+'ui'+PathDelim+'nav-'+IntToStr(Kind)+'-'+Names[State]+'.png';
  if FileExists(Path)then begin
   Image:=TPortableNetworkGraphic.Create;
   try try Image.LoadFromFile(Path);Sources[Kind,State]:=TIconSource.Create(Image);except FreeAndNil(Sources[Kind,State]);end;
   finally Image.Free;end;
  end;
 end;
 Result:=Sources[Kind,State];
end;
procedure RemoveOldest;
var Image:TScaledIcon;
begin Image:=TScaledIcon(Scaled[0]);Dec(CacheBytes,Image.W*Image.H*4);Scaled.Delete(0);Image.Free;end;
function CachedIcon(Source:TIconSource;Kind,State,W,H:Integer):TScaledIcon;
var I:Integer;
begin
 if Scaled=nil then Scaled:=TList.Create;
 for I:=0 to Scaled.Count-1 do begin
  Result:=TScaledIcon(Scaled[I]);
  if(Result.Kind=Kind)and(Result.State=State)and(Result.W=W)and(Result.H=H)then begin
   Scaled.Delete(I);Scaled.Add(Result);Exit;
  end;
 end;
 while(Scaled.Count>0)and((Scaled.Count>=MaxCachedIcons)or(CacheBytes+W*H*4>MaxCacheBytes))do RemoveOldest;
 Result:=TScaledIcon.Create(Source,W,H);Result.Kind:=Kind;Result.State:=State;
 Scaled.Add(Result);Inc(CacheBytes,W*H*4);
end;
function TryDrawV16Icon(Canvas:TCanvas;const Bounds:TRect;Kind:Integer;Ink:TColor):Boolean;
var State,W,H:Integer;Source:TIconSource;Image:TScaledIcon;Blend:TBlendFunction;
begin
 Result:=False;if(Canvas=nil)or(Kind<0)or(Kind>8)then Exit;
 W:=Bounds.Right-Bounds.Left;H:=Bounds.Bottom-Bounds.Top;
 if(W<=0)or(H<=0)or(W>MaxTargetSize)or(H>MaxTargetSize)then Exit;
 Ink:=ColorToRGB(Ink);State:=0;
 if(Ink<>RGB($53,$61,$75))and(Ink<>RGB($24,$5F,$C9))and(Ink<>RGB($39,$75,$E9))and(Ink<>clWhite)then Exit;
 if Ink=RGB($24,$5F,$C9)then State:=1 else if Ink=RGB($39,$75,$E9)then State:=2 else if Ink=clWhite then State:=3;
 Source:=LoadSource(Kind,State);if Source=nil then Exit;
 try Image:=CachedIcon(Source,Kind,State,W,H);except Exit;end;
 Blend.BlendOp:=AC_SRC_OVER;Blend.BlendFlags:=0;Blend.SourceConstantAlpha:=255;Blend.AlphaFormat:=AC_SRC_ALPHA;
 // Source and destination sizes match: this never invokes AlphaBlend stretch.
 Result:=IconAlphaBlend(Canvas.Handle,Bounds.Left,Bounds.Top,W,H,Image.DC,0,0,W,H,Blend);
end;
procedure FreeIcons;
var I,J:Integer;
begin
 if Scaled<>nil then begin while Scaled.Count>0 do RemoveOldest;FreeAndNil(Scaled);end;
 for I:=0 to 8 do for J:=0 to 3 do begin FreeAndNil(Sources[I,J]);Attempted[I,J]:=False;end;
 CacheBytes:=0;
end;
{$ifdef V16_ICON_ASSET_TESTS}
function V16IconCacheCount:Integer;
begin if Scaled=nil then Result:=0 else Result:=Scaled.Count;end;
procedure ResetV16IconAssets;
begin FreeIcons;end;
{$endif}
finalization
 FreeIcons;
end.
