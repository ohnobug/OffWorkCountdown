unit ScreenSelector;
{$mode objfpc}{$H+}{$codepage utf8}
interface
uses Classes, SysUtils, Math, Types, Windows, Forms, Controls, Graphics,
  StdCtrls, ExtCtrls, LCLType, LCLIntf, Clipbrd, FPImage, IntfGraphics, PopupPlacement, DesktopHost;
type
  TCaptureAction = (caNone, caCopy, caSave, caOcr, caPin, caRegion);
  TScreenshotCommand = procedure(Action:TCaptureAction; Image:TBitmap) of object;
  TSelectMode = (smScreenshot, smRecording, smLive);
  TScreenSelector = class(TForm)
  private
    FDesktop, FDimmed: TBitmap;
    FBounds, FSelection, FOriginal: TRect;
    FDown, FAnchor: TPoint;
    FDragging, FSelected, FMoving: Boolean;
    FCorner: Integer;
    FMode: TSelectMode;
    FAction: TCaptureAction;
    FToolbar: TPanel;
    FStartLive: TButton;
    procedure PaintScreen(Sender: TObject);
    procedure PointerDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X,Y: Integer);
    procedure PointerMove(Sender: TObject; Shift: TShiftState; X,Y: Integer);
    procedure PointerUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X,Y: Integer);
    procedure KeyPressed(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure ChooseAction(Sender: TObject);
    procedure PositionTools;
    function CornerAt(X,Y: Integer): Integer;
  public
    constructor CreateSelector(Mode: TSelectMode);
    destructor Destroy; override;
    function Execute(out Bounds: TRect; out Image: TBitmap): TCaptureAction;
  end;
  TRegionFrame = class(TForm)
  private
    FColor: TColor;
    procedure PaintFrame(Sender: TObject);
  public
    constructor CreateFrame(const Bounds: TRect; FrameColor: TColor);
  end;
function DesktopBounds: TRect;
function CaptureRectangle(const Bounds: TRect): TBitmap;
procedure PinImage(Image: TBitmap);
procedure ShowScreenshot(Image:TBitmap; Handler:TScreenshotCommand);
procedure ShowScreenshotAt(Image:TBitmap; const Origin:TPoint; Handler:TScreenshotCommand);
implementation
uses LMessages;
type
  TPinForm = class(TForm)
  private
    FImage: TBitmap;
    FPicture:TPaintBox;
    FToolbar:TForm;
    FHandler:TScreenshotCommand;
    procedure DrawImage(Sender: TObject);
    procedure MoveImage(Sender: TObject; Button: TMouseButton; Shift:TShiftState; X,Y:Integer);
    procedure ClosePin(Sender:TObject; var Key:Word; Shift:TShiftState);
    procedure ReleasePin(Sender:TObject; var AAction:TCloseAction);
    procedure Command(Sender:TObject);
    procedure PositionToolbar(Sender:TObject);
    procedure CloseToolbar(Sender:TObject; var AAction:TCloseAction);
  public
    constructor CreatePin(Image:TBitmap; const Origin:TPoint; Handler:TScreenshotCommand);
    destructor Destroy; override;
  end;
function NativeAlphaBlend(DC:HDC; X,Y,W,H:Integer; SrcDC:HDC; SX,SY,SW,SH:Integer;
  Blend:BLENDFUNCTION):BOOL; stdcall; external 'msimg32.dll' name 'AlphaBlend';
function DesktopBounds: TRect;
begin
  Result.Left := GetSystemMetrics(SM_XVIRTUALSCREEN);
  Result.Top := GetSystemMetrics(SM_YVIRTUALSCREEN);
  Result.Right := Result.Left + GetSystemMetrics(SM_CXVIRTUALSCREEN);
  Result.Bottom := Result.Top + GetSystemMetrics(SM_CYVIRTUALSCREEN);
end;
function CaptureRectangle(const Bounds: TRect): TBitmap;
var DC: HDC;
begin
  Result := TBitmap.Create;
  try
    Result.PixelFormat := pf32bit;
    Result.SetSize(Bounds.Right-Bounds.Left, Bounds.Bottom-Bounds.Top);
    DC := GetDC(0);
    try
      if not BitBlt(Result.Canvas.Handle,0,0,Result.Width,Result.Height,DC,
        Bounds.Left,Bounds.Top,SRCCOPY or $40000000) then RaiseLastOSError;
    finally ReleaseDC(0,DC); end;
  except Result.Free; raise; end;
end;
constructor TScreenSelector.CreateSelector(Mode:TSelectMode);
var Black:TBitmap; Blend:BLENDFUNCTION; B:TButton; I:Integer;
const Captions:array[0..4] of string=('复制','保存','识别文字','贴图','取消');
begin
  inherited CreateNew(nil);
  FMode := Mode; FAction := caNone; FBounds := DesktopBounds;
  FDesktop := CaptureRectangle(FBounds);
  FDimmed := TBitmap.Create; FDimmed.Assign(FDesktop);
  Black := TBitmap.Create;
  try
    Black.SetSize(1,1); Black.Canvas.Pixels[0,0] := clBlack;
    Blend.BlendOp := AC_SRC_OVER; Blend.BlendFlags := 0; Blend.SourceConstantAlpha := 115; Blend.AlphaFormat := 0;
    NativeAlphaBlend(FDimmed.Canvas.Handle,0,0,FDimmed.Width,FDimmed.Height,
      Black.Canvas.Handle,0,0,1,1,Blend);
  finally Black.Free; end;
  BorderStyle := bsNone; ShowInTaskbar := stNever; FormStyle := fsStayOnTop;
  Scaled := False; Position := poDesigned; KeyPreview := True; DoubleBuffered := True;
  SetBounds(FBounds.Left,FBounds.Top,FDesktop.Width,FDesktop.Height);
  Cursor := crCross; Font.Name := 'Microsoft YaHei UI'; Font.Size := 10;
  OnPaint := @PaintScreen; OnMouseDown := @PointerDown; OnMouseMove := @PointerMove;
  OnMouseUp := @PointerUp; OnKeyDown := @KeyPressed;
  FToolbar := TPanel.Create(Self); FToolbar.Parent := Self;
  FToolbar.Color := $00251B11; FToolbar.BevelOuter := bvNone;
  FToolbar.SetBounds(0,0,430,44); FToolbar.Visible := False;
  for I := 0 to 4 do
  begin
    B := TButton.Create(Self); B.Parent := FToolbar; B.Caption := Captions[I];
    B.SetBounds(8+I*84,6,78,32); B.Tag := I; B.OnClick := @ChooseAction;
  end;
  FStartLive := TButton.Create(Self); FStartLive.Parent := Self;
  FStartLive.Caption := '开始推流'; FStartLive.Tag := 5;
  FStartLive.OnClick := @ChooseAction; FStartLive.Visible := False;
end;
destructor TScreenSelector.Destroy;
begin FDesktop.Free; FDimmed.Free; inherited Destroy; end;
function TScreenSelector.CornerAt(X,Y:Integer):Integer;
begin
  Result := 0;
  if not FSelected then Exit;
  if (Abs(X-FSelection.Left)<=8) and (Abs(Y-FSelection.Top)<=8) then Result:=1
  else if (Abs(X-FSelection.Right)<=8) and (Abs(Y-FSelection.Top)<=8) then Result:=2
  else if (Abs(X-FSelection.Right)<=8) and (Abs(Y-FSelection.Bottom)<=8) then Result:=3
  else if (Abs(X-FSelection.Left)<=8) and (Abs(Y-FSelection.Bottom)<=8) then Result:=4;
end;
procedure TScreenSelector.PointerDown(Sender:TObject; Button:TMouseButton; Shift:TShiftState; X,Y:Integer);
begin
  if Button=mbRight then
  begin
    if FSelected then begin FSelected:=False; FToolbar.Hide; FStartLive.Hide; Invalidate; end
    else ModalResult:=mrCancel;
    Exit;
  end;
  if Button<>mbLeft then Exit;
  FCorner:=CornerAt(X,Y);
  FMoving:=FSelected and (FCorner=0) and Types.PtInRect(FSelection,Types.Point(X,Y));
  FOriginal:=FSelection; FDown:=Types.Point(X,Y); FAnchor:=FDown;
  case FCorner of
    1:FAnchor:=Types.Point(FSelection.Right,FSelection.Bottom);
    2:FAnchor:=Types.Point(FSelection.Left,FSelection.Bottom);
    3:FAnchor:=Types.Point(FSelection.Left,FSelection.Top);
    4:FAnchor:=Types.Point(FSelection.Right,FSelection.Top);
  end;
  FDragging:=True; FToolbar.Hide; FStartLive.Hide; MouseCapture:=True;
  if not FMoving and (FCorner=0) then begin FSelected:=False; FSelection:=Types.Rect(X,Y,X,Y); end;
end;
procedure TScreenSelector.PointerMove(Sender:TObject; Shift:TShiftState; X,Y:Integer);
var DX,DY:Integer;
begin
  if not FDragging then
  begin
    if CornerAt(X,Y) in [1,3] then Cursor:=crSizeNWSE
    else if CornerAt(X,Y) in [2,4] then Cursor:=crSizeNESW
    else if FSelected and PtInRect(FSelection,Types.Point(X,Y)) then Cursor:=crSizeAll
    else Cursor:=crCross;
    Exit;
  end;
  X:=EnsureRange(X,0,ClientWidth); Y:=EnsureRange(Y,0,ClientHeight);
  if FMoving then
  begin
    DX:=EnsureRange(X-FDown.X,-FOriginal.Left,ClientWidth-FOriginal.Right);
    DY:=EnsureRange(Y-FDown.Y,-FOriginal.Top,ClientHeight-FOriginal.Bottom);
    FSelection:=Types.Rect(FOriginal.Left+DX,FOriginal.Top+DY,FOriginal.Right+DX,FOriginal.Bottom+DY);
  end
  else FSelection:=Types.Rect(Min(FAnchor.X,X),Min(FAnchor.Y,Y),Max(FAnchor.X,X),Max(FAnchor.Y,Y));
  Invalidate;
end;
procedure TScreenSelector.PointerUp(Sender:TObject; Button:TMouseButton; Shift:TShiftState; X,Y:Integer);
begin
  if (Button<>mbLeft) or not FDragging then Exit;
  PointerMove(Sender,Shift,X,Y); FDragging:=False; MouseCapture:=False;
  FSelected:=(FSelection.Right-FSelection.Left>=2) and (FSelection.Bottom-FSelection.Top>=2);
  if FSelected and (FMode=smRecording) then begin FAction:=caRegion; ModalResult:=mrOK; Exit; end;
  if FSelected and (FMode=smScreenshot) then begin FAction:=caPin; ModalResult:=mrOK; Exit; end;
  PositionTools; Invalidate;
end;
procedure TScreenSelector.PositionTools;
var R,Area:TRect; P:TPoint; W,H:Integer;
begin
  FToolbar.Hide; FStartLive.Hide;
  if not FSelected then Exit;
  if FMode=smLive then
  begin
    W:=FSelection.Right-FSelection.Left; H:=FSelection.Bottom-FSelection.Top;
    if (W>=100) and (H>=44) then
    begin
      FStartLive.SetBounds(FSelection.Left+(W-96) div 2,FSelection.Top+(H-32) div 2,96,32);
      FStartLive.Show;
    end;
    Exit;
  end;
  P:=Types.Point(FBounds.Left+FSelection.Right,FBounds.Top+FSelection.Bottom);
  Area:=WorkAreaAt(P); OffsetRect(Area,-FBounds.Left,-FBounds.Top);
  R:=PopupBounds(Types.Point(FSelection.Right,FSelection.Bottom),430,44,Area);
  FToolbar.SetBounds(R.Left,R.Top,430,44); FToolbar.Show;
end;
procedure TScreenSelector.PaintScreen(Sender:TObject);
var R,HintRect:TRect; S:string; P:TPoint;
begin
  Canvas.Draw(0,0,FDimmed);
  if FSelected or FDragging then
  begin
    Canvas.CopyRect(FSelection,FDesktop.Canvas,FSelection);
    Canvas.Brush.Style:=bsClear; Canvas.Pen.Color:=$00C4E89C; Canvas.Pen.Width:=2;
    Canvas.Rectangle(FSelection);
    Canvas.Brush.Style:=bsSolid; Canvas.Brush.Color:=clWhite;
    R:=FSelection;
    Canvas.Rectangle(R.Left-3,R.Top-3,R.Left+4,R.Top+4);
    Canvas.Rectangle(R.Right-3,R.Top-3,R.Right+4,R.Top+4);
    Canvas.Rectangle(R.Left-3,R.Bottom-3,R.Left+4,R.Bottom+4);
    Canvas.Rectangle(R.Right-3,R.Bottom-3,R.Right+4,R.Bottom+4);
    S:=Format('%d × %d',[R.Right-R.Left,R.Bottom-R.Top]);
    Canvas.Brush.Color:=$00251B11; Canvas.Font.Color:=clWhite;
    Canvas.TextOut(R.Left,Max(0,R.Top-25),S);
  end;
  GetCursorPos(P); HintRect:=WorkAreaAt(P);
  OffsetRect(HintRect,-FBounds.Left,-FBounds.Top);
  case FMode of
    smScreenshot:S:='拖动框选 · 松开后显示可拖拽截图窗口 · 点击“提取文本”才识字 · Esc 取消';
    smRecording:S:='拖动框选录屏区域，松开后开始录制 · 红框持续显示 · Esc 取消';
    smLive:S:='拖动框选直播区域，点击选框内部的“开始推流” · 四角调整 · Esc 取消';
  end;
  if (FMode=smLive) and FSelected and not FStartLive.Visible then S:='请框选至少 100 × 44 的区域，再点击选框内的“开始推流”';
  Canvas.Brush.Color:=$00251B11; Canvas.Font.Color:=clWhite;
  Canvas.TextOut(HintRect.Left+20,HintRect.Top+18,S);
end;
procedure TScreenSelector.KeyPressed(Sender:TObject; var Key:Word; Shift:TShiftState);
begin
  if Key=VK_ESCAPE then begin ModalResult:=mrCancel; Exit; end;
  if not FSelected then Exit;
  if FMode=smLive then Exit;
  if (Key=VK_RETURN) or ((Key=Ord('C')) and (ssCtrl in Shift)) then FAction:=caCopy
  else if (Key=Ord('S')) and (ssCtrl in Shift) then FAction:=caSave
  else if Key=Ord('O') then FAction:=caOcr
  else if Key=Ord('T') then FAction:=caPin
  else Exit;
  ModalResult:=mrOK; Key:=0;
end;
procedure TScreenSelector.ChooseAction(Sender:TObject);
begin
  case TControl(Sender).Tag of
    0:FAction:=caCopy; 1:FAction:=caSave; 2:FAction:=caOcr; 3:FAction:=caPin;
    4:begin ModalResult:=mrCancel; Exit; end;
    5:FAction:=caRegion;
  end;
  ModalResult:=mrOK;
end;
function TScreenSelector.Execute(out Bounds:TRect; out Image:TBitmap):TCaptureAction;
begin
  Image:=nil; Result:=caNone;
  if ShowModal<>mrOK then Exit;
  Hide;
  Bounds:=FSelection; OffsetRect(Bounds,FBounds.Left,FBounds.Top);
  Result:=FAction;
  if FMode=smScreenshot then
  begin
    Image:=TBitmap.Create; Image.SetSize(FSelection.Right-FSelection.Left,FSelection.Bottom-FSelection.Top);
    Image.Canvas.CopyRect(Types.Rect(0,0,Image.Width,Image.Height),FDesktop.Canvas,FSelection);
  end;
end;
constructor TRegionFrame.CreateFrame(const Bounds:TRect; FrameColor:TColor);
var Outer,Inner:HRGN;
begin
  inherited CreateNew(nil); FColor:=FrameColor;
  BorderStyle:=bsNone; FormStyle:=fsStayOnTop; ShowInTaskbar:=stNever;
  Position:=poDesigned; Scaled:=False; OnPaint:=@PaintFrame;
  SetBounds(Bounds.Left-3,Bounds.Top-3,Bounds.Right-Bounds.Left+6,Bounds.Bottom-Bounds.Top+6);
  Outer:=CreateRectRgn(0,0,Width,Height); Inner:=CreateRectRgn(3,3,Width-3,Height-3);
  CombineRgn(Outer,Outer,Inner,RGN_DIFF); DeleteObject(Inner); SetWindowRgn(Handle,Outer,False);
  SetWindowLongPtr(Handle,GWL_EXSTYLE,GetWindowLongPtr(Handle,GWL_EXSTYLE) or WS_EX_TRANSPARENT or WS_EX_NOACTIVATE or WS_EX_TOOLWINDOW);
  ShowWindow(Handle,SW_SHOWNOACTIVATE);
end;
procedure TRegionFrame.PaintFrame(Sender:TObject);
begin Canvas.Brush.Color:=FColor; Canvas.FillRect(ClientRect); end;
constructor TPinForm.CreatePin(Image:TBitmap; const Origin:TPoint; Handler:TScreenshotCommand);
var I:Integer; B:TButton;
const Names:array[0..3]of string=('复制','保存','提取文本','关闭');
begin
  inherited CreateNew(nil); FImage:=TBitmap.Create; FImage.Assign(Image); FHandler:=Handler;
  BorderStyle:=bsNone; FormStyle:=fsStayOnTop; ShowInTaskbar:=stNever; Scaled:=False;
  Caption:='截图 · 拖动图片移动'; Color:=$00251B11; Font.Name:='Microsoft YaHei UI';
  Position:=poDesigned; SetBounds(Origin.X,Origin.Y,Image.Width,Image.Height);
  OnChangeBounds:=@PositionToolbar;
  FToolbar:=TForm.CreateNew(nil); FToolbar.Caption:='截图工具';
  FToolbar.BorderStyle:=bsNone; FToolbar.FormStyle:=fsStayOnTop; FToolbar.ShowInTaskbar:=stNever;
  FToolbar.Position:=poDesigned; FToolbar.Scaled:=False; FToolbar.Color:=Color;
  FToolbar.Font.Assign(Font); FToolbar.PopupMode:=pmExplicit; FToolbar.PopupParent:=Self;
  FToolbar.SetBounds(0,0,340,44); FToolbar.OnMouseDown:=@MoveImage;
  FToolbar.OnClose:=@CloseToolbar; FToolbar.KeyPreview:=True; FToolbar.OnKeyDown:=@ClosePin;
  for I:=0 to 3 do
  begin
    B:=TButton.Create(Self); B.Parent:=FToolbar; B.Caption:=Names[I]; B.Tag:=I;
    B.SetBounds(8+I*82,6,76,32); B.OnClick:=@Command;
  end;
  FPicture:=TPaintBox.Create(Self); FPicture.Parent:=Self; FPicture.Align:=alClient;
  FPicture.OnPaint:=@DrawImage; FPicture.OnMouseDown:=@MoveImage;
  OnKeyDown:=@ClosePin; OnClose:=@ReleasePin; KeyPreview:=True; Show;
  PositionToolbar(nil); FToolbar.Show;
end;
destructor TPinForm.Destroy;
begin FreeAndNil(FToolbar); FImage.Free; inherited Destroy; end;
procedure TPinForm.PositionToolbar(Sender:TObject);
var Work,R:TRect; X,Y,W:Integer;
begin
  if FToolbar=nil then Exit;
  Work:=WorkAreaAt(Types.Point(Left+Width div 2,Top+Height div 2));
  W:=Min(340,Work.Right-Work.Left);
  X:=Left; Y:=Top-52;
  if Y<Work.Top+8 then Y:=Top+Height+8;
  if Y+44>Work.Bottom-8 then Y:=Work.Top+8;
  R:=PopupBounds(Types.Point(X-12,Y-12),W,44,Work);
  FToolbar.SetBounds(R.Left,R.Top,R.Right-R.Left,R.Bottom-R.Top);
end;
procedure TPinForm.CloseToolbar(Sender:TObject; var AAction:TCloseAction);
begin AAction:=Forms.caNone; Close; end;
procedure TPinForm.DrawImage(Sender:TObject);
var Ratio:Double; W,H:Integer;
begin
  Ratio:=Math.Min(1,Math.Min(FPicture.Width/FImage.Width,FPicture.Height/FImage.Height));
  W:=Round(FImage.Width*Ratio); H:=Round(FImage.Height*Ratio);
  FPicture.Canvas.StretchDraw(Types.Rect((FPicture.Width-W)div 2,(FPicture.Height-H)div 2,
    (FPicture.Width+W)div 2,(FPicture.Height+H)div 2),FImage);
end;
procedure TPinForm.Command(Sender:TObject);
var CaptureAction:TCaptureAction;
begin
  case TControl(Sender).Tag of
    0:CaptureAction:=caCopy; 1:CaptureAction:=caSave; 2:CaptureAction:=caOcr;
    else begin Close; Exit; end;
  end;
  if Assigned(FHandler) then FHandler(CaptureAction,FImage)
  else if CaptureAction=caCopy then Clipboard.Assign(FImage);
end;
procedure TPinForm.MoveImage(Sender:TObject; Button:TMouseButton; Shift:TShiftState; X,Y:Integer);
begin
  if Button=mbRight then begin Close; Exit; end;
  if Button=mbLeft then begin SetCaptureControl(nil); Windows.ReleaseCapture; SendMessage(Handle,WM_NCLBUTTONDOWN,HTCAPTION,0); end;
end;
procedure TPinForm.ClosePin(Sender:TObject; var Key:Word; Shift:TShiftState);
begin if Key=VK_ESCAPE then Close; end;
procedure TPinForm.ReleasePin(Sender:TObject; var AAction:TCloseAction);
begin AAction:=caFree; end;
procedure PinImage(Image:TBitmap);
var P:TPoint;
begin GetCursorPos(P); TPinForm.CreatePin(Image,P,nil); end;
procedure ShowScreenshot(Image:TBitmap; Handler:TScreenshotCommand);
var P:TPoint;
begin GetCursorPos(P); TPinForm.CreatePin(Image,P,Handler); end;
procedure ShowScreenshotAt(Image:TBitmap; const Origin:TPoint; Handler:TScreenshotCommand);
begin TPinForm.CreatePin(Image,Origin,Handler); end;
end.
