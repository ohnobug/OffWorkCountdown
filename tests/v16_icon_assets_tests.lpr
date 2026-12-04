program V16IconAssetsTests;
{$mode objfpc}{$H+}{$codepage utf8}
{$ifndef V16_ICON_ASSET_TESTS}{$fatal Compile with -dV16_ICON_ASSET_TESTS in isolated units.}{$endif}
uses Interfaces,Forms,Classes,SysUtils,Types,Windows,Graphics,IntfGraphics,FPImage,FPWritePNG,
 V16IconAssets,ToolsConfig,TestWindowIsolation;
type
 TDIB=class
  W,H:Integer;DC:HDC;Bitmap:HBITMAP;Previous:HGDIOBJ;Bits:Pointer;Canvas:TCanvas;
  constructor Create(AW,AH:Integer);destructor Destroy;override;
  procedure Clear(Color:TColor;Alpha:Byte=255);
  function Pixel(X,Y:Integer):Cardinal;
  procedure SavePNG(const Name:string;Opaque:Boolean=True);
 end;
const Sizes:array[0..3]of Integer=(16,17,24,32);
 DPISizes:array[0..1]of Integer=(26,34);
 StateNames:array[0..3]of string=('normal','selected','blue','white');
var Transparent,Composed,Atlas,Detail,Old:TDIB;
 Images:array[0..8,0..3]of TPortableNetworkGraphic;
 SourceAlpha:array[0..8,0..3]of Int64;
 K,S,Z,N,X,Y,Size,B,I,Partial,AllPartial,BeforeGDI,AfterGDI,CacheGDI,CacheTargets,Count:Integer;
 Source:TLazIntfImage;P,Q:Cardinal;A,Expected:Integer;
 AlphaSum:Int64;Coverage:Double;Good:Boolean;Root,OutputDir:string;Back:TColor;
function GDIResources(Process:THandle;Flags:DWORD):DWORD;stdcall;external 'user32.dll' name 'GetGuiResources';
function Ink(State:Integer):TColor;
begin case State of 0:Result:=RGB($53,$61,$75);1:Result:=RGB($24,$5F,$C9);2:Result:=RGB($39,$75,$E9);else Result:=clWhite;end;end;
function Channel(Value:Cardinal;Index:Integer):Integer;inline;
begin Result:=(Value shr(Index*8))and 255;end;
procedure Check(OK:Boolean;const Name:string);
begin Inc(Count);if not OK then raise Exception.Create(Name);end;
constructor TDIB.Create(AW,AH:Integer);
var Info:TBitmapInfo;
begin
 inherited Create;W:=AW;H:=AH;FillChar(Info,SizeOf(Info),0);Info.bmiHeader.biSize:=SizeOf(Info.bmiHeader);
 Info.bmiHeader.biWidth:=W;Info.bmiHeader.biHeight:=-H;Info.bmiHeader.biPlanes:=1;Info.bmiHeader.biBitCount:=32;
 DC:=CreateCompatibleDC(0);Bitmap:=CreateDIBSection(DC,Info,DIB_RGB_COLORS,Bits,0,0);
 if(DC=0)or(Bitmap=0)then RaiseLastOSError;Previous:=SelectObject(DC,Bitmap);Canvas:=TCanvas.Create;Canvas.Handle:=DC;
end;
destructor TDIB.Destroy;
begin if Canvas<>nil then begin Canvas.Handle:=0;Canvas.Free;end;if Previous<>0 then SelectObject(DC,Previous);if Bitmap<>0 then DeleteObject(Bitmap);if DC<>0 then DeleteDC(DC);inherited Destroy;end;
procedure TDIB.Clear(Color:TColor;Alpha:Byte);
var I:Integer;Value:Cardinal;
begin Color:=ColorToRGB(Color);Value:=(Cardinal(Alpha)shl 24)or(Cardinal(GetRValue(Color))shl 16)or(Cardinal(GetGValue(Color))shl 8)or GetBValue(Color);for I:=0 to W*H-1 do PCardinal(PtrUInt(Bits)+I*4)^:=Value;end;
function TDIB.Pixel(X,Y:Integer):Cardinal;
begin Result:=PCardinal(PtrUInt(Bits)+(Y*W+X)*4)^;end;
procedure TDIB.SavePNG(const Name:string;Opaque:Boolean);
var Image:TFPMemoryImage;Writer:TFPWriterPNG;X,Y,C,A:Integer;V:Cardinal;Color:TFPColor;
begin
 Image:=TFPMemoryImage.Create(W,H);Writer:=TFPWriterPNG.Create;Writer.UseAlpha:=True;
 try for Y:=0 to H-1 do for X:=0 to W-1 do begin
  V:=Pixel(X,Y);A:=Channel(V,3);if Opaque then A:=255;Color.Alpha:=A*257;
  for C:=0 to 2 do begin
   if Opaque then N:=Channel(V,C)else if A=0 then N:=0 else N:=(Channel(V,C)*255+A div 2)div A;
   if N>255 then N:=255;case C of 0:Color.Blue:=N*257;1:Color.Green:=N*257;2:Color.Red:=N*257;end;
  end;Image.Colors[X,Y]:=Color;
 end;Image.SaveToFile(Name,Writer);finally Writer.Free;Image.Free;end;
end;
procedure DrawOld(Target:TDIB;const R:TRect;Kind,State:Integer);
var Mode:Integer;
begin Mode:=SetStretchBltMode(Target.DC,HALFTONE);try Target.Canvas.StretchDraw(R,Images[Kind,State]);finally SetStretchBltMode(Target.DC,Mode);end;end;
procedure RenderSamples;
var K,S,Z,X,Y,Size,J,Kind:Integer;R:TRect;
begin
 Atlas.Clear(clWhite);Atlas.Canvas.Brush.Style:=bsClear;Atlas.Canvas.Font.Name:='Segoe UI';Atlas.Canvas.Font.Height:=-12;Atlas.Canvas.Font.Color:=RGB(45,60,80);
 Atlas.Canvas.TextOut(12,10,'96px PNG: old stretch (top) / area-filtered 1:1 alpha blend (bottom)');
 Atlas.Canvas.Font.Height:=-10;
 for Z:=0 to 3 do Atlas.Canvas.TextOut(66+Z*220,34,IntToStr(Sizes[Z])+'px: gray / selected / blue / white');
 Atlas.Canvas.Font.Height:=-12;
 for K:=0 to 8 do begin Y:=62+K*104;Atlas.Canvas.TextOut(8,Y+30,'Icon '+IntToStr(K));
  for Z:=0 to 3 do begin Size:=Sizes[Z];for S:=0 to 3 do begin X:=66+Z*220+S*48;
   if S=3 then begin Atlas.Canvas.Brush.Style:=bsSolid;Atlas.Canvas.Brush.Color:=RGB(37,53,76);Atlas.Canvas.FillRect(Types.Rect(X-3,Y-3,X+43,Y+92));Atlas.Canvas.Brush.Style:=bsClear;end;
   R:=Types.Rect(X+3,Y+3,X+3+Size,Y+3+Size);DrawOld(Atlas,R,K,S);OffsetRect(R,0,46);Check(TryDrawV16Icon(Atlas.Canvas,R,K,Ink(S)),'sample renders');
  end;end;
 end;
 Atlas.SavePNG(OutputDir+'\icon-antialias-matrix.png');
 Detail.Clear(RGB(248,250,253));Detail.Canvas.Font.Name:='Segoe UI';Detail.Canvas.Font.Height:=-12;Detail.Canvas.Font.Color:=RGB(45,60,80);
 Detail.Canvas.TextOut(12,8,'17px icons at 8x nearest-neighbor zoom: old / new');
 for J:=0 to 3 do begin Kind:=J*2;X:=14+(J mod 2)*366;Y:=35+(J div 2)*180;
  Detail.Canvas.TextOut(X,Y,'Icon '+IntToStr(Kind)+' old');Detail.Canvas.TextOut(X+172,Y,'new');
  Old.Clear(clWhite);Transparent.Clear(clWhite);R:=Types.Rect(4,4,21,21);DrawOld(Old,R,Kind,0);TryDrawV16Icon(Transparent.Canvas,R,Kind,Ink(0));
  SetStretchBltMode(Detail.DC,COLORONCOLOR);StretchBlt(Detail.DC,X,Y+22,136,136,Old.DC,4,4,17,17,SRCCOPY);StretchBlt(Detail.DC,X+172,Y+22,136,136,Transparent.DC,4,4,17,17,SRCCOPY);
 end;
 Detail.SavePNG(OutputDir+'\icon-antialias-detail.png');
end;
begin
 try
  Application.Initialize;Application.ShowMainForm:=False;HideTestApplicationWindow;
  Root:=ToolsRoot;OutputDir:=Root+'\lib\icon-antialias';ForceDirectories(OutputDir);
  Transparent:=TDIB.Create(48,48);Composed:=TDIB.Create(48,48);Old:=TDIB.Create(48,48);Atlas:=TDIB.Create(950,1005);Detail:=TDIB.Create(750,400);
  try
   Atlas.Canvas.Font.Name:='Segoe UI';Atlas.Canvas.Font.Height:=-12;Atlas.Canvas.TextWidth('warm');
   Detail.Canvas.Font.Assign(Atlas.Canvas.Font);Detail.Canvas.TextWidth('warm');
   // Warm PNG decoding and release its target cache before the GDI baseline.
   Transparent.Clear(0,0);Check(TryDrawV16Icon(Transparent.Canvas,Types.Rect(4,4,20,20),0,Ink(0)),'warm source loads');ResetV16IconAssets;
   BeforeGDI:=GDIResources(GetCurrentProcess,0);
   for K:=0 to 8 do for S:=0 to 3 do begin
    Images[K,S]:=TPortableNetworkGraphic.Create;Images[K,S].LoadFromFile(Root+'\assets\ui\nav-'+IntToStr(K)+'-'+StateNames[S]+'.png');
    Source:=Images[K,S].CreateIntfImage;try for Y:=0 to Source.Height-1 do for X:=0 to Source.Width-1 do Inc(SourceAlpha[K,S],(Source.Colors[X,Y].Alpha+128)div 257);finally Source.Free;end;
    for Z:=0 to 3 do begin Size:=Sizes[Z];Transparent.Clear(0,0);Check(TryDrawV16Icon(Transparent.Canvas,Types.Rect(4,4,4+Size,4+Size),K,Ink(S)),'all kind/state/size icons draw');
     Partial:=0;AlphaSum:=0;Good:=True;
     for Y:=0 to Size-1 do for X:=0 to Size-1 do begin P:=Transparent.Pixel(X+4,Y+4);A:=Channel(P,3);Inc(AlphaSum,A);if(A>0)and(A<255)then Inc(Partial);if(Channel(P,0)>A)or(Channel(P,1)>A)or(Channel(P,2)>A)then Good:=False;end;
     Check(Good,'BGRA channels remain premultiplied');Check(Partial>0,'small icon retains antialiased edge coverage');Inc(AllPartial,Partial);
     Coverage:=SourceAlpha[K,S]*Size*Size/(Images[K,S].Width*Images[K,S].Height);Check(Abs(AlphaSum-Coverage)<=Size*Size/2+1,'area scaling conserves stroke coverage within byte rounding');
     Check((Transparent.Pixel(3,3)=0)and(Transparent.Pixel(4+Size,4+Size)=0),'icon leaves transparent padding untouched');
     Good:=True;
     for B:=0 to 2 do begin case B of 0:Back:=clWhite;1:Back:=RGB(25,35,51);else Back:=RGB(57,117,233);end;Composed.Clear(Back);TryDrawV16Icon(Composed.Canvas,Types.Rect(4,4,4+Size,4+Size),K,Ink(S));
      for Y:=0 to Size-1 do for X:=0 to Size-1 do begin P:=Transparent.Pixel(X+4,Y+4);Q:=Composed.Pixel(X+4,Y+4);A:=Channel(P,3);
       for I:=0 to 2 do begin case I of 0:N:=GetBValue(Back);1:N:=GetGValue(Back);else N:=GetRValue(Back);end;Expected:=Channel(P,I)+(N*(255-A)+127)div 255;if Abs(Channel(Q,I)-Expected)>1 then Good:=False;end;
      end;
     end;Check(Good,'edges blend correctly against white/dark/blue without halos');
    end;
   end;
   Check(V16IconCacheCount=144,'9 kinds x 4 states x 4 physical sizes are independently cached');
   AfterGDI:=GDIResources(GetCurrentProcess,0);
   for I:=1 to 200 do TryDrawV16Icon(Composed.Canvas,Types.Rect(4,4,21,21),I mod 9,Ink(I mod 4));
   Check((V16IconCacheCount=144)and(GDIResources(GetCurrentProcess,0)=AfterGDI),'repeated paint reuses cache without allocating GDI objects');
   for K:=0 to 8 do for Z:=0 to 1 do begin Size:=DPISizes[Z];Transparent.Clear(0,0);Check(TryDrawV16Icon(Transparent.Canvas,Types.Rect(4,4,Size+4,Size+4),K,Ink(0)),'17px logical icon supports physical 26/34px at high DPI');Partial:=0;
    for Y:=0 to Size-1 do for X:=0 to Size-1 do begin A:=Channel(Transparent.Pixel(X+4,Y+4),3);if(A>0)and(A<255)then Inc(Partial);end;Check(Partial>0,'high DPI variant keeps transparent edge coverage');
   end;
   Check(not TryDrawV16Icon(Composed.Canvas,Types.Rect(0,0,17,17),9,Ink(0)),'unknown kind preserves fallback');Check(not TryDrawV16Icon(Composed.Canvas,Types.Rect(0,0,0,17),0,Ink(0)),'empty target is rejected');Check(not TryDrawV16Icon(Composed.Canvas,Types.Rect(0,0,17,17),0,clRed),'unsupported ink preserves fallback');
   RenderSamples;Transparent.Clear(0,0);TryDrawV16Icon(Transparent.Canvas,Types.Rect(4,4,36,36),7,Ink(0));Transparent.SavePNG(OutputDir+'\icon-transparent.png',False);
   for K:=0 to 8 do for S:=0 to 3 do FreeAndNil(Images[K,S]);
   CacheGDI:=GDIResources(GetCurrentProcess,0);CacheTargets:=V16IconCacheCount;
   ResetV16IconAssets;Check(V16IconCacheCount=0,'finalization cleanup releases every scaled target');
   Check(GDIResources(GetCurrentProcess,0)=CacheGDI-CacheTargets*2,'cleanup releases exactly one bitmap and DC for every cached icon');
   // The comparison canvas lazily creates a brush/font when it labels the
   // samples. Release those fixture resources before comparing the baseline.
   FreeAndNil(Atlas);FreeAndNil(Detail);
   Check(GDIResources(GetCurrentProcess,0)<=BeforeGDI,'icon cleanup and sample fixtures leave no additional GDI objects');
   WriteLn('PASS ',Count,' native icon checks; partial edge pixels=',AllPartial,' cache GDI released=',CacheTargets*2,' baseline=',BeforeGDI,' final=',GDIResources(GetCurrentProcess,0));
  finally for K:=0 to 8 do for S:=0 to 3 do Images[K,S].Free;Detail.Free;Atlas.Free;Old.Free;Composed.Free;Transparent.Free;HideTestApplicationWindow;end;
 except on E:Exception do begin WriteLn('FAIL ',E.ClassName,': ',E.Message);DumpExceptionBackTrace(Output);Halt(1);end;end;
end.
