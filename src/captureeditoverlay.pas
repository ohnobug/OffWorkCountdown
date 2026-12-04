unit CaptureEditOverlay;
{$mode objfpc}{$H+}
interface
uses Classes,SysUtils,Types,Windows,Forms,Controls,Graphics,LMessages;
type
  TCaptureEditOverlay=class(TForm)
  private
    FBackdrop:TBitmap;
    FHasRegion:Boolean;FPreviousImage,FPreviousTools:TRect;FPreviousToolsVisible:Boolean;
    FSelectionChrome:Boolean;FSelectionWidth,FSelectionHeight,FDPI:Integer;
    procedure PaintBackdrop(Sender:TObject);
    procedure DrawBackdrop(DC:HDC);
    procedure FocusEditor(Sender:TObject;Button:TMouseButton;Shift:TShiftState;X,Y:Integer);
  protected
    procedure WndProc(var M:TLMessage);override;
  public
    constructor CreateOverlay(Editor:TForm;Source:TBitmap;const Area:TRect);
    destructor Destroy;override;
    procedure UpdateExclusions(const ImageArea,ToolsArea:TRect;ToolsVisible:Boolean);
    procedure SetSelectionChrome(ShowChrome:Boolean;PixelWidth,PixelHeight,DPI:Integer);
  end;
function DimScreenshotBackdrop(Source:TBitmap):TBitmap;
implementation
uses CaptureSelectionChrome;
function BlendBackdrop(DC:HDC;X,Y,W,H:Integer;Src:HDC;SX,SY,SW,SH:Integer;Blend:BLENDFUNCTION):BOOL;
  stdcall;external 'msimg32.dll' name 'AlphaBlend';
function DimScreenshotBackdrop(Source:TBitmap):TBitmap;
var Black:TBitmap;Blend:BLENDFUNCTION;
begin
  Result:=TBitmap.Create;
  try
    Result.SetSize(Source.Width,Source.Height);Result.Canvas.Draw(0,0,Source);Black:=TBitmap.Create;
    try
      Black.SetSize(1,1);Black.Canvas.Pixels[0,0]:=clBlack;
      Blend.BlendOp:=AC_SRC_OVER;Blend.BlendFlags:=0;Blend.SourceConstantAlpha:=115;Blend.AlphaFormat:=0;
      BlendBackdrop(Result.Canvas.Handle,0,0,Result.Width,Result.Height,Black.Canvas.Handle,0,0,1,1,Blend);
    finally Black.Free;end;
  except Result.Free;raise;end;
end;
constructor TCaptureEditOverlay.CreateOverlay(Editor:TForm;Source:TBitmap;const Area:TRect);
begin
  inherited CreateNew(Editor);Name:='CaptureEditOverlay';
  BorderStyle:=bsNone;ShowInTaskbar:=stNever;FormStyle:=fsStayOnTop;
  Scaled:=False;Position:=poDesigned;PopupMode:=pmExplicit;PopupParent:=Editor;
  Color:=clBlack;DoubleBuffered:=False;OnPaint:=@PaintBackdrop;OnMouseDown:=@FocusEditor;
  if Source<>nil then FBackdrop:=DimScreenshotBackdrop(Source);
  SetBounds(Area.Left,Area.Top,Area.Right-Area.Left,Area.Bottom-Area.Top);
  HandleNeeded;SetPropW(Handle,'OffWorkCountdown.CaptureEditOverlay',1);
  SetWindowLongPtrW(Handle,GWL_EXSTYLE,GetWindowLongPtrW(Handle,GWL_EXSTYLE)or WS_EX_NOACTIVATE or WS_EX_TOOLWINDOW);
  if Source=nil then begin
    SetWindowLongPtrW(Handle,GWL_EXSTYLE,GetWindowLongPtrW(Handle,GWL_EXSTYLE)or WS_EX_LAYERED);
    SetLayeredWindowAttributes(Handle,0,115,LWA_ALPHA);
  end;
end;
destructor TCaptureEditOverlay.Destroy;
begin
  if HandleAllocated then RemovePropW(Handle,'OffWorkCountdown.CaptureEditOverlay');
  FreeAndNil(FBackdrop);inherited;
end;
procedure TCaptureEditOverlay.UpdateExclusions(const ImageArea,ToolsArea:TRect;ToolsVisible:Boolean);
var Region,Hole,PreviousRegion,CurrentRegion,ChangedRegion:HRGN;R:TRect;
  function LocalRegion(const Area:TRect):HRGN;
  begin
    R:=Area;OffsetRect(R,-Left,-Top);Result:=CreateRectRgn(R.Left,R.Top,R.Right,R.Bottom);
  end;
begin
  if FHasRegion and EqualRect(ImageArea,FPreviousImage)and EqualRect(ToolsArea,FPreviousTools)and(ToolsVisible=FPreviousToolsVisible)then Exit;
  CurrentRegion:=LocalRegion(ImageArea);
  try
    if ToolsVisible then begin Hole:=LocalRegion(ToolsArea);try CombineRgn(CurrentRegion,CurrentRegion,Hole,RGN_OR);finally DeleteObject(Hole);end;end;
    Region:=CreateRectRgn(0,0,Width,Height);CombineRgn(Region,Region,CurrentRegion,RGN_DIFF);
    if SetWindowRgn(Handle,Region,False)=0 then begin DeleteObject(Region);RaiseLastOSError;end;
    if not FHasRegion then Invalidate else begin
      PreviousRegion:=LocalRegion(FPreviousImage);ChangedRegion:=CreateRectRgn(0,0,0,0);
      try
        if FPreviousToolsVisible then begin Hole:=LocalRegion(FPreviousTools);try CombineRgn(PreviousRegion,PreviousRegion,Hole,RGN_OR);finally DeleteObject(Hole);end;end;
        // Only areas that have just become shaded need a new frozen backdrop.
        CombineRgn(ChangedRegion,PreviousRegion,CurrentRegion,RGN_DIFF);InvalidateRgn(Handle,ChangedRegion,False);
        if FSelectionChrome then begin
          R:=FPreviousImage;OffsetRect(R,-Left,-Top);InflateRect(R,MulDiv(16,FDPI,96),MulDiv(48,FDPI,96));InvalidateRect(Handle,@R,False);
          R:=ImageArea;OffsetRect(R,-Left,-Top);InflateRect(R,MulDiv(16,FDPI,96),MulDiv(48,FDPI,96));InvalidateRect(Handle,@R,False);
        end;
      finally DeleteObject(PreviousRegion);DeleteObject(ChangedRegion);end;
    end;
    FHasRegion:=True;FPreviousImage:=ImageArea;FPreviousTools:=ToolsArea;FPreviousToolsVisible:=ToolsVisible;
    // A region change exposes pixels that were previously a window hole.
    // Complete only those invalid bands now, rather than presenting an empty
    // backing surface until the next queued WM_PAINT.
    if IsWindowVisible(Handle)then RedrawWindow(Handle,nil,0,RDW_UPDATENOW or RDW_NOERASE or RDW_NOCHILDREN);
  finally DeleteObject(CurrentRegion);end;
end;
procedure TCaptureEditOverlay.SetSelectionChrome(ShowChrome:Boolean;PixelWidth,PixelHeight,DPI:Integer);
begin
 FSelectionChrome:=ShowChrome;FSelectionWidth:=PixelWidth;FSelectionHeight:=PixelHeight;FDPI:=DPI;
end;
procedure TCaptureEditOverlay.PaintBackdrop(Sender:TObject);
begin DrawBackdrop(Canvas.Handle);end;
procedure TCaptureEditOverlay.DrawBackdrop(DC:HDC);
var R:TRect;C:TCanvas;
begin
 C:=TCanvas.Create;
 try
  C.Handle:=DC;
  if FBackdrop<>nil then BitBlt(DC,0,0,Width,Height,FBackdrop.Canvas.Handle,0,0,SRCCOPY)
  else begin C.Brush.Color:=clBlack;C.FillRect(ClientRect);end;
  if FSelectionChrome and FHasRegion then begin R:=FPreviousImage;OffsetRect(R,-Left,-Top);DrawCaptureSelection(C,R,FDPI);DrawCaptureSize(C,R,ClientRect,FSelectionWidth,FSelectionHeight,FDPI);end;
 finally C.Handle:=0;C.Free;end;
end;
procedure TCaptureEditOverlay.FocusEditor(Sender:TObject;Button:TMouseButton;Shift:TShiftState;X,Y:Integer);
begin if PopupParent<>nil then PopupParent.BringToFront;end;
procedure TCaptureEditOverlay.WndProc(var M:TLMessage);
var DC:HDC;PS:Windows.TPaintStruct;
begin
  if M.Msg=WM_MOUSEACTIVATE then begin M.Result:=MA_NOACTIVATE;Exit;end;
  if(M.Msg=WM_ERASEBKGND)or(M.Msg=LM_ERASEBKGND)then begin DrawBackdrop(HDC(M.WParam));M.Result:=1;Exit;end;
  if(M.Msg=WM_PRINTCLIENT)or(M.Msg=WM_PRINT)then begin DrawBackdrop(HDC(M.WParam));M.Result:=1;Exit;end;
  if(M.Msg=WM_PAINT)or(M.Msg=LM_PAINT)then begin
    if M.WParam<>0 then DrawBackdrop(HDC(M.WParam))else begin DC:=BeginPaint(Handle,PS);try DrawBackdrop(DC);finally EndPaint(Handle,PS);end;end;
    M.Result:=0;Exit;
  end;
  inherited WndProc(M);
end;
end.
