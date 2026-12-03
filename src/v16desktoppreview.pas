unit V16DesktopPreview;
{$mode objfpc}{$H+}{$codepage utf8}
interface
uses Classes,SysUtils,Types,Math,Windows,Forms,Controls,Graphics,ExtCtrls,StdCtrls,WidgetModel,WidgetRenderer,V16Style,AlphaWidgetRaster;
procedure ShowClockDesktopPreview(Owner:TComponent;Collection:TClockCollection);
implementation
type TClockPreviewForm=class(TForm)
private FModels:TClockCollection;FWall:TPaintBox;FTick:TTimer;FDragging:TClockInstance;FDelta:TPoint;FMonitor:TComboBox;
  procedure DrawWall(Sender:TObject);procedure Tick(Sender:TObject);procedure Done(Sender:TObject);
  procedure Down(Sender:TObject;Button:TMouseButton;Shift:TShiftState;X,Y:Integer);
  procedure Move(Sender:TObject;Shift:TShiftState;X,Y:Integer);
  procedure Up(Sender:TObject;Button:TMouseButton;Shift:TShiftState;X,Y:Integer);
  function WidgetRect(M:TClockInstance):TRect;
public constructor CreatePreview(AOwner:TComponent;Collection:TClockCollection);
end;
constructor TClockPreviewForm.CreatePreview(AOwner:TComponent;Collection:TClockCollection);
var L:TLabel;B:TV16Button;I:Integer;
begin
 inherited CreateNew(AOwner);FModels:=Collection;BorderStyle:=bsNone;Position:=poOwnerFormCenter;ClientWidth:=700;ClientHeight:=480;Color:=clWhite;Font.Name:='Microsoft YaHei UI';Font.Height:=-13;
 L:=TLabel.Create(Self);L.Parent:=Self;L.Caption:='桌面布局预览';L.SetBounds(10,16,160,20);
 FMonitor:=TV16Combo.Create(Self);FMonitor.Parent:=Self;FMonitor.SetBounds(360,9,200,28);for I:=0 to Screen.MonitorCount-1 do FMonitor.Items.Add('显示器 '+IntToStr(I+1));FMonitor.ItemIndex:=0;FMonitor.OnChange:=@Tick;
 B:=TV16Button.Create(Self);B.Parent:=Self;B.Caption:='关闭';B.SetBounds(630,9,60,28);B.OnClick:=@Done;B.Cancel:=True;
 FWall:=TPaintBox.Create(Self);FWall.Parent:=Self;FWall.SetBounds(10,46,680,424);FWall.OnPaint:=@DrawWall;FWall.OnMouseDown:=@Down;FWall.OnMouseMove:=@Move;FWall.OnMouseUp:=@Up;
 FTick:=TTimer.Create(Self);FTick.Interval:=200;FTick.OnTimer:=@Tick;AutoAdjustLayout(lapAutoAdjustForDPI,96,Screen.PixelsPerInch,1,1);
end;
function TClockPreviewForm.WidgetRect(M:TClockInstance):TRect;
var Mon:TMonitor;W,H,X,Y:Integer;
begin
 Mon:=Screen.Monitors[EnsureRange(FMonitor.ItemIndex,0,Screen.MonitorCount-1)];W:=MulDiv(125*M.Scale,PixelsPerInch,9600);H:=MulDiv(70*M.Scale,PixelsPerInch,9600);if M.TemplateIndex>=24 then H:=MulDiv(112*M.Scale,PixelsPerInch,9600);
 X:=Round((M.X-Mon.WorkareaRect.Left)/Math.Max(1,Mon.WorkareaRect.Right-Mon.WorkareaRect.Left)*FWall.Width);Y:=Round((M.Y-Mon.WorkareaRect.Top)/Math.Max(1,Mon.WorkareaRect.Bottom-Mon.WorkareaRect.Top)*FWall.Height);
 X:=EnsureRange(X,0,Math.Max(0,FWall.Width-W));Y:=EnsureRange(Y,0,Math.Max(0,FWall.Height-H));Result:=Types.Rect(X,Y,X+W,Y+H);
end;
procedure TClockPreviewForm.DrawWall(Sender:TObject);
var I,Y,R,G,B,VisibleCount:Integer;M:TClockInstance;Bounds:TRect;Raster:TAlphaWidgetRaster;
begin
 for Y:=0 to FWall.Height-1 do begin R:=20+Round(49*Y/Math.Max(1,FWall.Height));G:=35+Round(68*Y/Math.Max(1,FWall.Height));B:=51+Round(75*Y/Math.Max(1,FWall.Height));FWall.Canvas.Pen.Color:=RGB(R,G,B);FWall.Canvas.Line(0,Y,FWall.Width,Y);end;
 VisibleCount:=0;for I:=0 to FModels.Count-1 do begin M:=FModels.Item(I);if not M.Enabled or(M.Monitor<>FMonitor.ItemIndex)then Continue;Inc(VisibleCount);Bounds:=WidgetRect(M);Raster:=TAlphaWidgetRaster.Create(Bounds.Right-Bounds.Left,Bounds.Bottom-Bounds.Top);try Raster.Render(M,FModels.Template(M.TemplateIndex),UTCNow);Raster.PaintTo(FWall.Canvas,Bounds,M.Opacity);finally Raster.Free;end;end;
 if VisibleCount=0 then begin FWall.Canvas.Font.Assign(Font);FWall.Canvas.Font.Color:=clWhite;FWall.Canvas.TextOut(15,15,'请先勾选时钟');end;
end;
procedure TClockPreviewForm.Tick(Sender:TObject);begin FWall.Invalidate;end;
procedure TClockPreviewForm.Done(Sender:TObject);begin ModalResult:=mrOK;end;
procedure TClockPreviewForm.Down(Sender:TObject;Button:TMouseButton;Shift:TShiftState;X,Y:Integer);
var I:Integer;M:TClockInstance;R:TRect;
begin if Button<>mbLeft then Exit;for I:=FModels.Count-1 downto 0 do begin M:=FModels.Item(I);if not M.Enabled or M.Locked or M.ClickThrough or(M.Monitor<>FMonitor.ItemIndex)then Continue;R:=WidgetRect(M);if PtInRect(R,Types.Point(X,Y))then begin FDragging:=M;FDelta:=Types.Point(X-R.Left,Y-R.Top);SetCaptureControl(FWall);Break;end;end;end;
procedure TClockPreviewForm.Move(Sender:TObject;Shift:TShiftState;X,Y:Integer);
var Mon:TMonitor;R:TRect;
begin if FDragging=nil then Exit;Mon:=Screen.Monitors[FMonitor.ItemIndex];R:=WidgetRect(FDragging);X:=EnsureRange(X-FDelta.X,0,Math.Max(0,FWall.Width-(R.Right-R.Left)));Y:=EnsureRange(Y-FDelta.Y,0,Math.Max(0,FWall.Height-(R.Bottom-R.Top)));FDragging.X:=Mon.WorkareaRect.Left+Round(X/FWall.Width*(Mon.WorkareaRect.Right-Mon.WorkareaRect.Left));FDragging.Y:=Mon.WorkareaRect.Top+Round(Y/FWall.Height*(Mon.WorkareaRect.Bottom-Mon.WorkareaRect.Top));FWall.Invalidate;end;
procedure TClockPreviewForm.Up(Sender:TObject;Button:TMouseButton;Shift:TShiftState;X,Y:Integer);begin FDragging:=nil;SetCaptureControl(nil);end;
procedure ShowClockDesktopPreview(Owner:TComponent;Collection:TClockCollection);
var F:TClockPreviewForm;
begin F:=TClockPreviewForm.CreatePreview(Owner,Collection);try F.ShowModal;finally F.Free;end;end;
end.
