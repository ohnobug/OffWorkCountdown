unit AlphaD2D;
{$mode objfpc}{$H+}{$packrecords c}
interface
uses Windows,SysUtils,Types;
procedure UploadAlphaSurface(Surface:IUnknown;Pixels:Pointer;Width,Height,Pitch:UINT;const Offset:TPoint);
implementation
type
  TSizeU=record W,H:UINT;end;
  TRectF=record L,T,R,B:Single;end;
  TColorF=record R,G,B,A:Single;end;
  TPixelFormat=record Format,AlphaMode:UINT;end;
  TBitmapProps=record PixelFormat:TPixelFormat;DPIX,DPIY:Single;end;
  TTargetProps=record Kind:UINT;PixelFormat:TPixelFormat;DPIX,DPIY:Single;Usage,MinLevel:UINT;end;
  IAlphaTarget=interface(IUnknown)
    ['{2CD90694-12E2-11DC-9FED-001143A055F9}']
    procedure GetFactory;stdcall;
    function CreateBitmap(Size:TSizeU;Data:Pointer;Pitch:UINT;Props:Pointer;out Bitmap:IUnknown):HRESULT;stdcall;
    // Unused ABI entries preserve ID2D1RenderTarget's SDK vtable order.
    procedure Slot5;stdcall;procedure Slot6;stdcall;procedure Slot7;stdcall;procedure Slot8;stdcall;
    procedure Slot9;stdcall;procedure Slot10;stdcall;procedure Slot11;stdcall;procedure Slot12;stdcall;
    procedure Slot13;stdcall;procedure Slot14;stdcall;procedure Slot15;stdcall;procedure Slot16;stdcall;
    procedure Slot17;stdcall;procedure Slot18;stdcall;procedure Slot19;stdcall;procedure Slot20;stdcall;
    procedure Slot21;stdcall;procedure Slot22;stdcall;procedure Slot23;stdcall;procedure Slot24;stdcall;
    procedure Slot25;stdcall;
    procedure DrawBitmap(Bitmap:IUnknown;Dest:Pointer;Opacity:Single;Interpolation:UINT;Source:Pointer);stdcall;
    procedure Slot27;stdcall;procedure Slot28;stdcall;procedure Slot29;stdcall;procedure Slot30;stdcall;
    procedure Slot31;stdcall;procedure Slot32;stdcall;procedure Slot33;stdcall;procedure Slot34;stdcall;
    procedure Slot35;stdcall;procedure Slot36;stdcall;procedure Slot37;stdcall;procedure Slot38;stdcall;
    procedure Slot39;stdcall;procedure Slot40;stdcall;procedure Slot41;stdcall;procedure Slot42;stdcall;
    procedure Slot43;stdcall;procedure Slot44;stdcall;
    procedure PushClip(Rect:Pointer;Antialias:UINT);stdcall;
    procedure PopClip;stdcall;
    procedure Clear(Color:Pointer);stdcall;
    procedure BeginDraw;stdcall;
    function EndDraw(Tag1,Tag2:Pointer):HRESULT;stdcall;
  end;
  IAlphaFactory=interface(IUnknown)
    ['{06152247-6F50-465A-9245-118BFD3B6007}']
    procedure Slot3;stdcall;procedure Slot4;stdcall;procedure Slot5;stdcall;procedure Slot6;stdcall;
    procedure Slot7;stdcall;procedure Slot8;stdcall;procedure Slot9;stdcall;procedure Slot10;stdcall;
    procedure Slot11;stdcall;procedure Slot12;stdcall;procedure Slot13;stdcall;procedure Slot14;stdcall;
    function CreateSurfaceTarget(Surface:IUnknown;Props:Pointer;out Target:IAlphaTarget):HRESULT;stdcall;
  end;
function CreateFactory(Kind:UINT;const IID:TGUID;Options:Pointer;out Factory:IAlphaFactory):HRESULT;stdcall;external 'd2d1.dll' name 'D2D1CreateFactory';
var Factory:IAlphaFactory;
const IID_Factory:TGUID='{06152247-6F50-465A-9245-118BFD3B6007}';
procedure Require(HR:HRESULT;const S:string);
begin if HR<0 then raise Exception.CreateFmt('%s (0x%s)',[S,IntToHex(DWORD(HR),8)]);end;
procedure UploadAlphaSurface(Surface:IUnknown;Pixels:Pointer;Width,Height,Pitch:UINT;const Offset:TPoint);
var Props:TTargetProps;BP:TBitmapProps;Target:IAlphaTarget;Bitmap:IUnknown;Size:TSizeU;Dest:TRectF;Transparent:TColorF;
begin
  if Factory=nil then Require(CreateFactory(0,IID_Factory,nil,Factory),'Create alpha drawing factory');
  FillChar(Props,SizeOf(Props),0);Props.PixelFormat.Format:=87;Props.PixelFormat.AlphaMode:=1;Props.DPIX:=96;Props.DPIY:=96;
  Require(Factory.CreateSurfaceTarget(Surface,@Props,Target),'Create alpha surface target');
  BP.PixelFormat:=Props.PixelFormat;BP.DPIX:=96;BP.DPIY:=96;Size.W:=Width;Size.H:=Height;
  Require(Target.CreateBitmap(Size,Pixels,Pitch,@BP,Bitmap),'Upload alpha bitmap');
  Dest.L:=Offset.X;Dest.T:=Offset.Y;Dest.R:=Offset.X+Width;Dest.B:=Offset.Y+Height;FillChar(Transparent,SizeOf(Transparent),0);
  Target.BeginDraw;
  Target.PushClip(@Dest,1);
  Target.Clear(@Transparent);
  Target.DrawBitmap(Bitmap,@Dest,1,0,nil);
  Target.PopClip;
  Require(Target.EndDraw(nil,nil),'Commit alpha pixels');
end;
end.
