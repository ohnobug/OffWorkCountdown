program TrayIconLCLTests;
{$mode objfpc}{$H+}
{$ifdef OWC_TRAY_TEST_RESOURCE}
{$R ../lib/tray-icon-aa/tray-test.res}
{$else}
{$R ../app.res}
{$endif}
uses Interfaces,Forms,SysUtils,Classes,Types,Windows,Graphics,IntfGraphics,FPImage,TestWindowIsolation;
const Sizes:array[0..8]of Integer=(16,20,24,32,40,48,64,128,256);
{$ifdef OWC_TRAY_TEST_RESOURCE}
 ResourceName='TRAYTEST';
{$else}
 ResourceName='MAINICON';
{$endif}
var Icon:TIcon;Image:TPortableNetworkGraphic;Raw:TLazIntfImage;Mode,Index,Size,Checks,X,Y,C,Background,A,N,Expected,Worst,Kind:Integer;
 Format:TPixelFormat;IconW,IconH:Word;Info:TIconInfo;Meta:Windows.BITMAP;
 DC:HDC;Bitmap:HBITMAP;Previous:HGDIOBJ;Bits:Pointer;Header:TBitmapInfo;Pixel:Cardinal;Color:TFPColor;Base,Path:string;
procedure Check(OK:Boolean;const S:string);
begin Inc(Checks);if not OK then raise Exception.Create(S);end;
function Component(Color:TFPColor;Channel:Integer):Integer;
begin case Channel of 0:Result:=(Color.Blue+128)div 257;1:Result:=(Color.Green+128)div 257;else Result:=(Color.Red+128)div 257;end;end;
procedure BlendCheck;
var J,K,Back:Integer;Value:Cardinal;
begin
 Image:=nil;Raw:=nil;DC:=0;Bitmap:=0;Previous:=0;
 try
  Image:=TPortableNetworkGraphic(Icon.ExportImage(Icon.Current,TPortableNetworkGraphic));Raw:=Image.CreateIntfImage;
  FillChar(Header,SizeOf(Header),0);Header.bmiHeader.biSize:=SizeOf(Header.bmiHeader);Header.bmiHeader.biWidth:=Size;Header.bmiHeader.biHeight:=-Size;Header.bmiHeader.biPlanes:=1;Header.bmiHeader.biBitCount:=32;
  DC:=CreateCompatibleDC(0);Bitmap:=CreateDIBSection(DC,Header,DIB_RGB_COLORS,Bits,0,0);Check((DC<>0)and(Bitmap<>0),'synthetic DIB created');Previous:=SelectObject(DC,Bitmap);
  for Background:=0 to 1 do begin
   if Background=0 then Value:=$FFFFFFFF else Value:=$FF192333;
   for J:=0 to Size*Size-1 do PCardinal(PtrUInt(Bits)+J*4)^:=Value;
   Check(DrawIconEx(DC,0,0,Icon.Handle,Size,Size,0,0,DI_NORMAL),'resource icon draws to synthetic DIB');Worst:=0;
   for Y:=0 to Size-1 do for X:=0 to Size-1 do begin
    Color:=Raw.Colors[X,Y];A:=(Color.Alpha+128)div 257;Pixel:=PCardinal(PtrUInt(Bits)+(Y*Size+X)*4)^;
    for K:=0 to 2 do begin Back:=(Value shr(K*8))and 255;N:=Component(Color,K);Expected:=(N*A+127)div 255+(Back*(255-A)+127)div 255;if Expected>255 then Expected:=255;
     C:=Abs(Integer((Pixel shr(K*8))and 255)-Expected);if C>Worst then Worst:=C;
    end;
   end;
   WriteLn('load=',Mode,' size=',Size,' background=',Background,' maxChannelError=',Worst);
   Check(Worst<=2,'LCL HICON preserves native alpha edges');
  end;
 finally if Previous<>0 then SelectObject(DC,Previous);if Bitmap<>0 then DeleteObject(Bitmap);if DC<>0 then DeleteDC(DC);Raw.Free;Image.Free;end;
end;
begin
 try
  Application.Initialize;Application.ShowMainForm:=False;HideTestApplicationWindow;Base:=ExpandFileName('lib\tray-icon-aa');
  for Mode:=0 to 1 do begin
    for Index:=0 to High(Sizes)do begin
     Icon:=TIcon.Create;
     try
     Size:=Sizes[Index];Icon.SetSize(Size,Size);
     if Mode=0 then Icon.LoadFromFile(ExpandFileName('assets\clock.ico'))else Icon.LoadFromResourceName(HInstance,ResourceName);
     Check(Icon.Count=9,'all nine frames survive LCL file/resource loading');
     Kind:=Icon.GetBestIndexForSize(Types.Size(Size,Size));Check(Kind>=0,'best frame found');Check(Icon.Current=Kind,'requested size is selected before native HICON creation');Icon.GetDescription(Icon.Current,Format,IconH,IconW);
     Check((IconW=Size)and(IconH=Size)and(Format=pf32bit),'LCL Current selects exact physical size and 32-bit depth');
     FillChar(Info,SizeOf(Info),0);Check(GetIconInfo(Icon.Handle,Info),'native HICON info available');
     try Check((GetObject(Info.hbmColor,SizeOf(Meta),@Meta)<>0)and(Meta.bmWidth=Size)and(Meta.bmHeight=Size),'native HICON bitmap matches selected frame');
     finally if Info.hbmColor<>0 then DeleteObject(Info.hbmColor);if Info.hbmMask<>0 then DeleteObject(Info.hbmMask);end;
     if Size<=32 then BlendCheck;
     finally Icon.Free;end;
    end;
  end;
  WriteLn('PASS ',Checks,' LCL resource/file frame selection and alpha checks; no tray created');
 except on E:Exception do begin WriteLn('FAIL ',E.ClassName,': ',E.Message);Halt(1);end;end;
end.
