unit RegionPicker;
{$mode objfpc}{$H+}{$codepage utf8}
interface
uses Classes, SysUtils, Types, Math, Windows, Forms, Controls, Graphics, StdCtrls, Menus, Dialogs;
type
  TRegionCommand=(rcPause,rcStop,rcReselect,rcSnapshot,rcCopyURL,rcOutputFolder,rcFileList,rcSettings);
  TRegionActionEvent=procedure(Sender:TObject; Command:TRegionCommand)of object;
  TRegionStartEvent=procedure(Sender:TObject; const Bounds:TRect)of object;
  TRegionPicker=class(TForm)
  private
    FRegion,FOriginal:TRect;
    FDown:TPoint;
    FHit:Integer;
    FDragging:Boolean;
    FHeader:TForm;
    FSize:TLabel;
    FStartButton,FCancelButton,FStopButton,FMenuButton:TButton;
    FMenu:TPopupMenu;
    FStartItem,FStopItem,FResizeItem,FTopItem,FSizeItem:TMenuItem;
    FActive,FIsLive:Boolean;
    FStartCaption,FStatus:string;
    FOnAction:TRegionActionEvent;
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
    procedure BuildMenu;
    procedure MenuClicked(Sender:TObject);
    procedure OpenMenu(Sender:TObject);
    procedure PrepareMenu(Sender:TObject);
  public
    constructor CreatePicker(const Bounds:TRect; const StartCaption:string);
    destructor Destroy; override;
    procedure SetRegion(const Bounds:TRect);
    procedure ShowPicker;
    procedure HidePicker;
    procedure Start;
    procedure UpdateSession(const StatusText,ActionCaption:string; ActionEnabled,StopEnabled:Boolean);
    property Active:Boolean read FActive;
    property OnAction:TRegionActionEvent read FOnAction write FOnAction;
    property Region:TRect read FRegion;
    property OnStart:TRegionStartEvent read FOnStart write FOnStart;
    property OnCancel:TNotifyEvent read FOnCancel write FOnCancel;
  end;
function AdjustRegion(const Original,Desktop:TRect; Grip,DX,DY:Integer):TRect;
implementation
uses DesktopHost;
const FrameMargin=3; MinimumWidth=192; MinimumHeight=100;
function SetCaptureAffinity(Wnd:HWND; Affinity:DWORD):BOOL; stdcall; external 'user32.dll' name 'SetWindowDisplayAffinity';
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
begin
  inherited CreateNew(nil); Caption:='区域框'; BorderStyle:=bsNone; FormStyle:=fsStayOnTop;
  FStartCaption:=StartCaption; FIsLive:=StartCaption='开始推流';
  ShowInTaskbar:=stNever; Position:=poDesigned; Scaled:=False; KeyPreview:=True;
  OnPaint:=@PaintFrame; OnMouseDown:=@PointerDown; OnMouseMove:=@PointerMove; OnMouseUp:=@PointerUp; OnKeyDown:=@KeyPressed;
  FHeader:=TForm.CreateNew(nil); FHeader.BorderStyle:=bsNone; FHeader.FormStyle:=fsStayOnTop;
  FHeader.ShowInTaskbar:=stNever; FHeader.Position:=poDesigned; FHeader.Scaled:=False;
  FHeader.PopupMode:=pmExplicit; FHeader.PopupParent:=Self; FHeader.Color:=$00251B11;
  FHeader.Font.Name:='Microsoft YaHei UI'; FHeader.Font.Color:=clWhite; FHeader.Font.Size:=9;
  FHeader.KeyPreview:=True; FHeader.OnKeyDown:=@KeyPressed; FHeader.OnMouseDown:=@PointerDown;
  FMenuButton:=TButton.Create(FHeader); FMenuButton.Parent:=FHeader; FMenuButton.Caption:='≡'; FMenuButton.OnClick:=@OpenMenu;
  FSize:=TLabel.Create(FHeader); FSize.Parent:=FHeader; FSize.AutoSize:=False; FSize.ShowHint:=True;
  FSize.OnMouseDown:=@PointerDown; FSize.Cursor:=crSizeAll;
  FStartButton:=TButton.Create(FHeader); FStartButton.Parent:=FHeader; FStartButton.Caption:=StartCaption;
  FStartButton.OnClick:=@StartClicked;
  FStopButton:=TButton.Create(FHeader); FStopButton.Parent:=FHeader; FStopButton.Caption:='停止'; FStopButton.Tag:=1; FStopButton.OnClick:=@MenuClicked;
  FCancelButton:=TButton.Create(FHeader); FCancelButton.Parent:=FHeader; FCancelButton.Caption:='×';
  FCancelButton.OnClick:=@CancelClicked;
  BuildMenu; PopupMenu:=FMenu; FHeader.PopupMenu:=FMenu;
  SetRegion(Bounds);
end;
destructor TRegionPicker.Destroy;
begin FHeader.Free; inherited Destroy; end;
procedure TRegionPicker.SetRegion(const Bounds:TRect);
var Outer,Inner:HRGN; D,Area:TRect; W,H,BarW,BarX,BarY:Integer;
begin
  D:=VirtualDesktop; FRegion:=Bounds;
  W:=EnsureRange(Bounds.Right-Bounds.Left,Min(MinimumWidth,D.Right-D.Left),D.Right-D.Left);
  H:=EnsureRange(Bounds.Bottom-Bounds.Top,Min(MinimumHeight,D.Bottom-D.Top),D.Bottom-D.Top);
  FRegion.Left:=EnsureRange(Bounds.Left,D.Left,D.Right-W); FRegion.Top:=EnsureRange(Bounds.Top,D.Top,D.Bottom-H);
  FRegion.Right:=FRegion.Left+W; FRegion.Bottom:=FRegion.Top+H;
  SetBounds(FRegion.Left-FrameMargin,FRegion.Top-FrameMargin,W+FrameMargin*2,H+FrameMargin*2);
  Outer:=CreateRectRgn(0,0,Width,Height); Inner:=CreateRectRgn(FrameMargin,FrameMargin,Width-FrameMargin,Height-FrameMargin);
  CombineRgn(Outer,Outer,Inner,RGN_DIFF); DeleteObject(Inner); SetWindowRgn(Handle,Outer,True);
  Area:=WorkAreaAt(Types.Point(FRegion.Left+W div 2,FRegion.Top+H div 2));
  BarW:=Min(W+FrameMargin*2,Area.Right-Area.Left-8); BarX:=EnsureRange(Left,Area.Left,Area.Right-BarW);
  BarY:=Top-34; if BarY<Area.Top then BarY:=FRegion.Bottom+FrameMargin;
  if BarY+34>Area.Bottom then BarY:=Max(Area.Top,FRegion.Top+4);
  FHeader.SetBounds(BarX,BarY,BarW,34);
  FMenuButton.SetBounds(4,4,27,26); FSize.SetBounds(40,9,Max(1,BarW-204),20); FSize.Visible:=BarW>=310;
  FSize.Caption:=Format('%d×%d',[W,H]); if FStatus<>'' then FSize.Caption:=FSize.Caption+' · '+FStatus; FSize.Hint:=FSize.Caption;
  FCancelButton.SetBounds(BarW-28,4,24,26); FStopButton.SetBounds(BarW-84,4,52,26); FStopButton.Visible:=FActive;
  FStartButton.SetBounds(BarW-160,4,72,26);
  if not FActive then FStartButton.SetBounds(BarW-140,4,108,26);
  SetCaptureAffinity(Handle,$11); SetCaptureAffinity(FHeader.Handle,$11);
  Invalidate;
end;
procedure TRegionPicker.ShowPicker;
begin
  FActive:=False; FStatus:=''; FStartButton.Caption:=FStartCaption; FStartButton.Enabled:=True;
  SetRegion(FRegion); Show; FHeader.Show; FHeader.BringToFront;
end;
procedure TRegionPicker.UpdateSession(const StatusText,ActionCaption:string; ActionEnabled,StopEnabled:Boolean);
var WasActive:Boolean;
begin
  WasActive:=FActive; FActive:=True; FStatus:=StatusText; FStartButton.Caption:=ActionCaption; FStartButton.Enabled:=ActionEnabled;
  FStopButton.Enabled:=StopEnabled;
  if not WasActive then SetRegion(FRegion);
  FSize.Caption:=Format('%d×%d · %s',[FRegion.Right-FRegion.Left,FRegion.Bottom-FRegion.Top,FStatus]); FSize.Hint:=FSize.Caption;
  if not Visible then begin Show; FHeader.Show; FHeader.BringToFront; end;
  Invalidate;
end;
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
  if FActive then begin if FIsLive then Canvas.Brush.Color:=$0098DCAF else Canvas.Brush.Color:=$005451EF; end
  else Canvas.Brush.Color:=$009B6E42;
  Canvas.FillRect(ClientRect); if FActive then Exit;
  Canvas.Brush.Color:=clWhite; Canvas.Pen.Color:=$009B6E42;
  for X:=0 to 2 do for Y:=0 to 2 do
    if not((X=1)and(Y=1)) then Canvas.Rectangle(X*(Width-6)div 2,Y*(Height-6)div 2,X*(Width-6)div 2+6,Y*(Height-6)div 2+6);
end;
procedure TRegionPicker.PointerDown(Sender:TObject; Button:TMouseButton; Shift:TShiftState; X,Y:Integer);
begin
  if (Button<>mbLeft)or FActive then Exit;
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
begin
  if FActive then
  begin if Assigned(FOnAction) then if FIsLive then FOnAction(Self,rcCopyURL) else FOnAction(Self,rcPause); end
  else if Assigned(FOnStart) then FOnStart(Self,FRegion);
end;
procedure TRegionPicker.StartClicked(Sender:TObject);
begin Start; end;
procedure TRegionPicker.CancelClicked(Sender:TObject);
begin
  if FActive then begin if Assigned(FOnAction) then FOnAction(Self,rcStop); end
  else if Assigned(FOnCancel) then FOnCancel(Self) else HidePicker;
end;
procedure TRegionPicker.KeyPressed(Sender:TObject; var Key:Word; Shift:TShiftState);
begin if Key=VK_ESCAPE then begin CancelClicked(Self); Key:=0; end; end;
{$I regionmenu.inc}
end.
