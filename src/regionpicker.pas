unit RegionPicker;
{$mode objfpc}{$H+}{$codepage utf8}
interface
uses Classes, SysUtils, Types, Math, Windows, Forms, Controls, Graphics, StdCtrls;
type
  TRegionStartEvent=procedure(Sender:TObject; const Bounds:TRect)of object;
  TRegionPicker=class(TForm)
  private
    FRegion,FOriginal:TRect;
    FDown:TPoint;
    FHit:Integer;
    FDragging:Boolean;
    FHeader:TForm;
    FSize:TLabel;
    FStartButton,FCancelButton:TButton;
    FOnStart:TRegionStartEvent;
    FOnCancel:TNotifyEvent;
    procedure PaintFrame(Sender:TObject);
    procedure PointerDown(Sender:TObject; Button:TMouseButton; Shift:TShiftState; X,Y:Integer);
    procedure PointerMove(Sender:TObject; Shift:TShiftState; X,Y:Integer);
    procedure PointerUp(Sender:TObject; Button:TMouseButton; Shift:TShiftState; X,Y:Integer);
    procedure StartClicked(Sender:TObject);
    procedure CancelClicked(Sender:TObject);
    procedure KeyPressed(Sender:TObject; var Key:Word; Shift:TShiftState);
    function GripAt(X,Y:Integer):Integer;
  public
    constructor CreatePicker(const Bounds:TRect; const StartCaption:string);
    destructor Destroy; override;
    procedure SetRegion(const Bounds:TRect);
    procedure ShowPicker;
    procedure HidePicker;
    procedure Start;
    property Region:TRect read FRegion;
    property OnStart:TRegionStartEvent read FOnStart write FOnStart;
    property OnCancel:TNotifyEvent read FOnCancel write FOnCancel;
  end;
function AdjustRegion(const Original,Desktop:TRect; Grip,DX,DY:Integer):TRect;
implementation
const FrameMargin=6; MinimumWidth=192; MinimumHeight=100;
function VirtualDesktop:TRect;
begin
  Result:=Types.Rect(GetSystemMetrics(SM_XVIRTUALSCREEN),GetSystemMetrics(SM_YVIRTUALSCREEN),0,0);
  Result.Right:=Result.Left+GetSystemMetrics(SM_CXVIRTUALSCREEN);
  Result.Bottom:=Result.Top+GetSystemMetrics(SM_CYVIRTUALSCREEN);
end;
function AdjustRegion(const Original,Desktop:TRect; Grip,DX,DY:Integer):TRect;
var W,H:Integer;
begin
  Result:=Original; W:=Min(MinimumWidth,Desktop.Right-Desktop.Left); H:=Min(MinimumHeight,Desktop.Bottom-Desktop.Top);
  if Grip=9 then
  begin
    DX:=EnsureRange(DX,Desktop.Left-Result.Left,Desktop.Right-Result.Right);
    DY:=EnsureRange(DY,Desktop.Top-Result.Top,Desktop.Bottom-Result.Bottom);
    Types.OffsetRect(Result,DX,DY); Exit;
  end;
  if Grip in [1,4,8] then Result.Left:=EnsureRange(Original.Left+DX,Desktop.Left,Original.Right-W);
  if Grip in [2,3,6] then Result.Right:=EnsureRange(Original.Right+DX,Original.Left+W,Desktop.Right);
  if Grip in [1,2,5] then Result.Top:=EnsureRange(Original.Top+DY,Desktop.Top,Original.Bottom-H);
  if Grip in [3,4,7] then Result.Bottom:=EnsureRange(Original.Bottom+DY,Original.Top+H,Desktop.Bottom);
end;
constructor TRegionPicker.CreatePicker(const Bounds:TRect; const StartCaption:string);
var GripLabel:TLabel;
begin
  inherited CreateNew(nil); Caption:='区域框'; BorderStyle:=bsNone; FormStyle:=fsStayOnTop;
  ShowInTaskbar:=stNever; Position:=poDesigned; Scaled:=False; KeyPreview:=True;
  OnPaint:=@PaintFrame; OnMouseDown:=@PointerDown; OnMouseMove:=@PointerMove; OnMouseUp:=@PointerUp; OnKeyDown:=@KeyPressed;
  FHeader:=TForm.CreateNew(nil); FHeader.BorderStyle:=bsNone; FHeader.FormStyle:=fsStayOnTop;
  FHeader.ShowInTaskbar:=stNever; FHeader.Position:=poDesigned; FHeader.Scaled:=False;
  FHeader.PopupMode:=pmExplicit; FHeader.PopupParent:=Self; FHeader.Color:=$00251B11;
  FHeader.Font.Name:='Microsoft YaHei UI'; FHeader.Font.Color:=clWhite;
  FHeader.KeyPreview:=True; FHeader.OnKeyDown:=@KeyPressed; FHeader.OnMouseDown:=@PointerDown;
  GripLabel:=TLabel.Create(FHeader); GripLabel.Parent:=FHeader; GripLabel.Caption:='⠿';
  GripLabel.SetBounds(5,9,16,20); GripLabel.Cursor:=crSizeAll; GripLabel.OnMouseDown:=@PointerDown;
  FSize:=TLabel.Create(FHeader); FSize.Parent:=FHeader; FSize.SetBounds(24,10,108,20);
  FSize.OnMouseDown:=@PointerDown; FSize.Cursor:=crSizeAll;
  FStartButton:=TButton.Create(FHeader); FStartButton.Parent:=FHeader; FStartButton.Caption:=StartCaption;
  FStartButton.OnClick:=@StartClicked;
  FCancelButton:=TButton.Create(FHeader); FCancelButton.Parent:=FHeader; FCancelButton.Caption:='×';
  FCancelButton.OnClick:=@CancelClicked;
  SetRegion(Bounds);
end;
destructor TRegionPicker.Destroy;
begin FHeader.Free; inherited Destroy; end;
procedure TRegionPicker.SetRegion(const Bounds:TRect);
var Outer,Inner:HRGN; D:TRect; W,H:Integer;
begin
  D:=VirtualDesktop; FRegion:=Bounds;
  W:=EnsureRange(Bounds.Right-Bounds.Left,Min(MinimumWidth,D.Right-D.Left),D.Right-D.Left);
  H:=EnsureRange(Bounds.Bottom-Bounds.Top,Min(MinimumHeight,D.Bottom-D.Top),D.Bottom-D.Top);
  FRegion.Left:=EnsureRange(Bounds.Left,D.Left,D.Right-W); FRegion.Top:=EnsureRange(Bounds.Top,D.Top,D.Bottom-H);
  FRegion.Right:=FRegion.Left+W; FRegion.Bottom:=FRegion.Top+H;
  SetBounds(FRegion.Left-FrameMargin,FRegion.Top-FrameMargin,W+FrameMargin*2,H+FrameMargin*2);
  Outer:=CreateRectRgn(0,0,Width,Height); Inner:=CreateRectRgn(FrameMargin,FrameMargin,Width-FrameMargin,Height-FrameMargin);
  CombineRgn(Outer,Outer,Inner,RGN_DIFF); DeleteObject(Inner); SetWindowRgn(Handle,Outer,True);
  FHeader.SetBounds(FRegion.Left+8,FRegion.Top+8,Min(280,W-16),38);
  FSize.Caption:=Format('%d × %d',[W,H]); FSize.Visible:=W>=296;
  FCancelButton.SetBounds(FHeader.Width-32,5,27,28); FStartButton.SetBounds(FHeader.Width-145,5,108,28);
  Invalidate;
end;
procedure TRegionPicker.ShowPicker;
begin Show; FHeader.Show; FHeader.BringToFront; end;
procedure TRegionPicker.HidePicker;
begin FHeader.Hide; Hide; end;
function TRegionPicker.GripAt(X,Y:Integer):Integer;
begin
  if (X<16)and(Y<16) then Exit(1);
  if (X>Width-16)and(Y<16) then Exit(2);
  if (X>Width-16)and(Y>Height-16) then Exit(3);
  if (X<16)and(Y>Height-16) then Exit(4);
  if Y<FrameMargin then Exit(5); if X>Width-FrameMargin then Exit(6);
  if Y>Height-FrameMargin then Exit(7); if X<FrameMargin then Exit(8);
  Result:=9;
end;
procedure TRegionPicker.PaintFrame(Sender:TObject);
var X,Y:Integer;
begin
  Canvas.Brush.Color:=$00C4E89C; Canvas.FillRect(ClientRect); Canvas.Brush.Color:=clWhite; Canvas.Pen.Color:=$005C8C55;
  for X:=0 to 2 do for Y:=0 to 2 do
    if not((X=1)and(Y=1)) then Canvas.Rectangle(X*(Width-6)div 2,Y*(Height-6)div 2,X*(Width-6)div 2+6,Y*(Height-6)div 2+6);
end;
procedure TRegionPicker.PointerDown(Sender:TObject; Button:TMouseButton; Shift:TShiftState; X,Y:Integer);
begin
  if Button<>mbLeft then Exit;
  FOriginal:=FRegion; FDown:=TControl(Sender).ClientToScreen(Types.Point(X,Y));
  if Sender=Self then FHit:=GripAt(X,Y) else FHit:=9;
  FDragging:=True; MouseCapture:=True;
end;
procedure TRegionPicker.PointerMove(Sender:TObject; Shift:TShiftState; X,Y:Integer);
var P:TPoint;
begin
  if not FDragging then
  begin
    case GripAt(X,Y) of
      1,3:Cursor:=crSizeNWSE; 2,4:Cursor:=crSizeNESW; 5,7:Cursor:=crSizeNS; 6,8:Cursor:=crSizeWE;
      else Cursor:=crSizeAll;
    end;
    Exit;
  end;
  P:=ClientToScreen(Types.Point(X,Y)); SetRegion(AdjustRegion(FOriginal,VirtualDesktop,FHit,P.X-FDown.X,P.Y-FDown.Y));
end;
procedure TRegionPicker.PointerUp(Sender:TObject; Button:TMouseButton; Shift:TShiftState; X,Y:Integer);
begin if (Button=mbLeft)and FDragging then begin PointerMove(Sender,Shift,X,Y); FDragging:=False; MouseCapture:=False; end; end;
procedure TRegionPicker.Start;
begin if Assigned(FOnStart) then FOnStart(Self,FRegion); end;
procedure TRegionPicker.StartClicked(Sender:TObject);
begin Start; end;
procedure TRegionPicker.CancelClicked(Sender:TObject);
begin if Assigned(FOnCancel) then FOnCancel(Self) else HidePicker; end;
procedure TRegionPicker.KeyPressed(Sender:TObject; var Key:Word; Shift:TShiftState);
begin if Key=VK_ESCAPE then begin CancelClicked(Self); Key:=0; end; end;
end.
