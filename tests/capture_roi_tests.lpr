program CaptureROITests;
{$mode objfpc}{$H+}{$codepage utf8}
uses Interfaces,Forms,Classes,SysUtils,Types,Windows,Graphics,Controls,StdCtrls,ExtCtrls,Buttons,Menus,
 FPImage,IntfGraphics,ScreenSelector,CaptureSelectionChrome,CaptureEditOverlay,ActionShortcuts,TestWindowIsolation;
type TReceiver=class
 public Image:TBitmap;Count:Integer;procedure Receive(Action:TCaptureAction;Bitmap:TBitmap);end;
var Desktop,Crop,Expected:TBitmap;Receiver:TReceiver;Editor,Tools,Mask:TForm;Picture:TPaintBox;Pen,Eraser:TSpeedButton;
 SourceOrigin,EdgePoint,MoveStart,MoveEnd,ClientPoint:TPoint;Initial,Changed,R:TRect;I,J,Checks,Before:Integer;Key:Word;Base,Previous:string;Settings:TActionShortcuts;MaskHandle:HWND;OriginalPixels:QWord;
procedure Check(OK:Boolean;const Msg:string);
begin Inc(Checks);if not OK then raise Exception.Create(Msg);WriteLn('PASS ',Msg);end;
procedure TReceiver.Receive(Action:TCaptureAction;Bitmap:TBitmap);
begin Inc(Count);Image.SetSize(Bitmap.Width,Bitmap.Height);Image.Canvas.Draw(0,0,Bitmap);end;
function PixelHash(Bitmap:TBitmap):QWord;
var Pixels:TLazIntfImage;X,Y:Integer;C:TFPColor;
begin
 Result:=QWord(14695981039346656037);Pixels:=Bitmap.CreateIntfImage;
 try for Y:=0 to Pixels.Height-1 do for X:=0 to Pixels.Width-1 do begin C:=Pixels.Colors[X,Y];Result:=(Result xor(C.Red shr 8))*QWord(1099511628211);Result:=(Result xor(C.Green shr 8))*QWord(1099511628211);Result:=(Result xor(C.Blue shr 8))*QWord(1099511628211);end;
 finally Pixels.Free;end;
end;
function Button(const Caption:string):TButton;
var K:Integer;
begin Result:=nil;for K:=0 to Editor.ComponentCount-1 do if(Editor.Components[K]is TButton)and(TButton(Editor.Components[K]).Caption=Caption)then Exit(TButton(Editor.Components[K]));end;
procedure SyncGeometry;
begin
 SetWindowPos(Editor.Handle,0,Editor.Left,Editor.Top,Editor.Width,Editor.Height,SWP_NOACTIVATE or SWP_NOZORDER or SWP_NOOWNERZORDER or SWP_NOSENDCHANGING);
 SetWindowPos(Tools.Handle,0,Tools.Left,Tools.Top,Tools.Width,Tools.Height,SWP_NOACTIVATE or SWP_NOZORDER or SWP_NOOWNERZORDER or SWP_NOSENDCHANGING);
 if Mask<>nil then SetWindowPos(Mask.Handle,0,Mask.Left,Mask.Top,Mask.Width,Mask.Height,SWP_NOACTIVATE or SWP_NOZORDER or SWP_NOOWNERZORDER or SWP_NOSENDCHANGING);
end;
procedure OpenEditor;
var K:Integer;
begin
 EditScreenshotAt(Crop,Types.Point(Initial.Left,Initial.Top),@Receiver.Receive,False,Desktop,SourceOrigin);Editor:=nil;Mask:=nil;
 for K:=0 to Screen.FormCount-1 do begin if Screen.Forms[K].Caption='截图编辑'then Editor:=Screen.Forms[K];if Screen.Forms[K].Name='CaptureEditOverlay'then Mask:=Screen.Forms[K];end;
 Check((Editor<>nil)and(Mask<>nil),'real temporary editor and frozen mask exist');Tools:=TForm(Button('贴到屏幕').Parent);Picture:=nil;Pen:=nil;Eraser:=nil;
 for K:=0 to Editor.ComponentCount-1 do begin
  if Editor.Components[K]is TPaintBox then Picture:=TPaintBox(Editor.Components[K]);
  if Editor.Components[K]is TSpeedButton then begin if TSpeedButton(Editor.Components[K]).Hint='画笔'then Pen:=TSpeedButton(Editor.Components[K]);if TSpeedButton(Editor.Components[K]).Hint='橡皮擦（恢复原图）'then Eraser:=TSpeedButton(Editor.Components[K]);end;
 end;
 SyncGeometry;Check((Picture<>nil)and not Editor.Visible and not Tools.Visible and not Mask.Visible,'ROI fixture remains fully hidden and reads only synthetic pixels');
end;
procedure DisposeEditor;
begin Editor.Free;Editor:=nil;Tools:=nil;Mask:=nil;Picture:=nil;Application.ProcessMessages;end;
procedure DragHandle(Index,DX,DY:Integer;Outer:Boolean=False);
var Start,Ending,P:TPoint;
begin
 Start:=CaptureHandlePoint(Editor.BoundsRect,Index);Ending:=Types.Point(Start.X+DX,Start.Y+DY);
 if Outer then begin
  Dec(Start.X,2);Dec(Start.Y,2);Ending:=Types.Point(Start.X+DX,Start.Y+DY);P:=Mask.ScreenToClient(Start);Mask.OnMouseDown(Mask,mbLeft,[],P.X,P.Y);
  Check(Editor.Caption='截图编辑','outer handle down must retain the active editor before mouse capture');
  P:=Mask.ScreenToClient(Ending);Mask.OnMouseMove(Mask,[ssLeft],P.X,P.Y);SyncGeometry;P:=Mask.ScreenToClient(Ending);Mask.OnMouseUp(Mask,mbLeft,[],P.X,P.Y);
 end else begin
  P:=Picture.ScreenToClient(Start);Picture.OnMouseDown(Picture,mbLeft,[],P.X,P.Y);
  P:=Picture.ScreenToClient(Ending);Picture.OnMouseMove(Picture,[ssLeft],P.X,P.Y);SyncGeometry;
  P:=Picture.ScreenToClient(Ending);Picture.OnMouseUp(Picture,mbLeft,[],P.X,P.Y);
 end;
 SyncGeometry;
end;
procedure CheckPixels(const Viewport:TRect);
var Source:TRect;
begin
 Button('提取文本').Click;Source:=Viewport;OffsetRect(Source,-SourceOrigin.X,-SourceOrigin.Y);Expected.SetSize(Viewport.Right-Viewport.Left,Viewport.Bottom-Viewport.Top);Expected.Canvas.CopyRect(Types.Rect(0,0,Expected.Width,Expected.Height),Desktop.Canvas,Source);
 Check((Receiver.Image.Width=Expected.Width)and(Receiver.Image.Height=Expected.Height),Format('resize changes callback bitmap dimensions rather than its zoom (actual %dx%d expected %dx%d)',[Receiver.Image.Width,Receiver.Image.Height,Expected.Width,Expected.Height]));
 Check(PixelHash(Receiver.Image)=PixelHash(Expected),'all exported pixels match the exact new frozen desktop ROI');
end;
begin
 try
  Application.Initialize;HideTestApplicationWindow;Previous:=SysUtils.GetEnvironmentVariable('LOCALAPPDATA');Base:=ExpandFileName('lib\capture-roi\profile-'+IntToStr(GetCurrentProcessId)+'-'+IntToStr(GetTickCount64));ForceDirectories(Base);SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(Base)));
  Settings:=TActionShortcuts.Create;Settings.ResetDefaults;Settings.Save;Settings.Free;ReloadEditorShortcuts;
  Desktop:=TBitmap.Create;Crop:=TBitmap.Create;Expected:=TBitmap.Create;Receiver:=TReceiver.Create;Receiver.Image:=TBitmap.Create;Editor:=nil;
  try
   Desktop.SetSize(800,600);for I:=0 to 599 do begin Desktop.Canvas.Pen.Color:=RGB(I mod 256,(I*3)mod 256,(I*7)mod 256);Desktop.Canvas.Line(0,I,800,I);end;
   Desktop.Canvas.Brush.Color:=clYellow;Desktop.Canvas.FillRect(170,140,210,175);SourceOrigin:=Types.Point(22000,22000);Initial:=Types.Rect(22150,22120,22350,22260);
   Crop.SetSize(200,140);Crop.Canvas.CopyRect(Types.Rect(0,0,200,140),Desktop.Canvas,Types.Rect(150,120,350,260));
   OpenEditor;OriginalPixels:=PixelHash(Crop);MoveStart:=Types.Point(Initial.Left+60,Initial.Top+80);MoveEnd:=Types.Point(MoveStart.X+40,MoveStart.Y+25);
   ClientPoint:=Picture.ScreenToClient(MoveStart);Picture.OnMouseDown(Picture,mbLeft,[],ClientPoint.X,ClientPoint.Y);ClientPoint:=Picture.ScreenToClient(MoveEnd);Picture.OnMouseMove(Picture,[ssLeft],ClientPoint.X,ClientPoint.Y);SyncGeometry;ClientPoint:=Picture.ScreenToClient(MoveEnd);Picture.OnMouseUp(Picture,mbLeft,[],ClientPoint.X,ClientPoint.Y);SyncGeometry;
   Changed:=Initial;OffsetRect(Changed,40,25);Check(EqualRect(Editor.BoundsRect,Changed),'dragging inside an unfinished capture moves the selection ROI');CheckPixels(Changed);
   Check(PixelHash(Receiver.Image)<>OriginalPixels,'temporary movement recrops new desktop pixels instead of carrying the old bitmap');
   Check((Editor.Caption='截图编辑')and IsWindow(Mask.Handle),'ROI translation keeps outside shading and editing active');Key:=Ord('Z');Editor.OnKeyDown(Editor,Key,[ssCtrl]);SyncGeometry;Check(EqualRect(Editor.BoundsRect,Initial),'undo restores the previous source viewport after ROI translation');CheckPixels(Initial);
   Key:=Ord('Y');Editor.OnKeyDown(Editor,Key,[ssCtrl]);SyncGeometry;Check(EqualRect(Editor.BoundsRect,Changed),'redo restores the translated source viewport');CheckPixels(Changed);DisposeEditor;
   for I:=1 to 8 do begin
    OpenEditor;case I of 1:begin J:=-30;Before:=-20;end;2:begin J:=0;Before:=-20;end;3:begin J:=30;Before:=-20;end;4:begin J:=30;Before:=0;end;5:begin J:=30;Before:=20;end;6:begin J:=0;Before:=20;end;7:begin J:=-30;Before:=20;end;8:begin J:=-30;Before:=0;end;end;
    Changed:=ResizeCaptureROI(Initial,Types.Rect(22000,22000,22800,22600),I,J,Before);DragHandle(I,J,Before);
    Check(EqualRect(Editor.BoundsRect,Changed),'handle '+IntToStr(I)+' changes native selection bounds around the fixed opposite edge');CheckPixels(Changed);
    Check((Editor.Caption='截图编辑')and IsWindow(Mask.Handle),'dragging a handle stays in editing and preserves the outside mask');
    Key:=Ord('Z');Editor.OnKeyDown(Editor,Key,[ssCtrl]);SyncGeometry;Check(EqualRect(Editor.BoundsRect,Initial),'undo restores exact ROI origin and dimensions');CheckPixels(Initial);
    Key:=Ord('Y');Editor.OnKeyDown(Editor,Key,[ssCtrl]);SyncGeometry;Check(EqualRect(Editor.BoundsRect,Changed),'redo restores exact ROI origin and dimensions');CheckPixels(Changed);DisposeEditor;
   end;
   OpenEditor;Pen.Click;Picture.OnMouseDown(Picture,mbLeft,[],40,50);Picture.OnMouseMove(Picture,[ssLeft],80,50);Picture.OnMouseUp(Picture,mbLeft,[],80,50);
   DragHandle(1,-20,-15);Button('提取文本').Click;Check(ColorToRGB(Receiver.Image.Canvas.Pixels[80,65])=ColorToRGB($00284DFF),'existing annotation retains its source-pixel position after ROI expansion');
   Eraser.Click;Picture.OnMouseDown(Picture,mbLeft,[],80,65);Picture.OnMouseMove(Picture,[ssLeft],80,65);Picture.OnMouseUp(Picture,mbLeft,[],80,65);Button('提取文本').Click;
   Check(ColorToRGB(Receiver.Image.Canvas.Pixels[80,65])=ColorToRGB(Desktop.Canvas.Pixels[210,170]),'eraser after resizing restores the real clean frozen source');
   Key:=Ord('Z');Editor.OnKeyDown(Editor,Key,[ssCtrl]);Key:=Ord('Z');Editor.OnKeyDown(Editor,Key,[ssCtrl]);SyncGeometry;Check(EqualRect(Editor.BoundsRect,Initial),'undo across annotation and resize histories restores original ROI');DisposeEditor;
   OpenEditor;for I:=0 to Editor.PopupMenu.Items.Count-1 do if Editor.PopupMenu.Items[I].Caption='图像处理'then for J:=0 to Editor.PopupMenu.Items[I].Count-1 do if Editor.PopupMenu.Items[I][J].Caption='灰度'then Editor.PopupMenu.Items[I][J].Click;
   DragHandle(5,20,15);Button('提取文本').Click;R:=Types.Rect(0,0,Receiver.Image.Width,Receiver.Image.Height);
   Check((GetRValue(ColorToRGB(Receiver.Image.Canvas.Pixels[80,80]))=GetGValue(ColorToRGB(Receiver.Image.Canvas.Pixels[80,80])))and(GetGValue(ColorToRGB(Receiver.Image.Canvas.Pixels[80,80]))=GetBValue(ColorToRGB(Receiver.Image.Canvas.Pixels[80,80]))),'expanding a processed capture preserves existing grayscale pixels');DisposeEditor;
   OpenEditor;DragHandle(1,-15,-10,True);Check((Editor.Caption='截图编辑')and IsWindow(Mask.Handle),'outer half of the corner handle takes priority over click-outside pin');CheckPixels(Types.Rect(22135,22110,22350,22260));DisposeEditor;
   OpenEditor;EdgePoint:=Mask.ScreenToClient(Types.Point(Initial.Left+40,Initial.Top-2));Mask.OnMouseDown(Mask,mbLeft,[],EdgePoint.X,EdgePoint.Y);
   EdgePoint:=Mask.ScreenToClient(Types.Point(Initial.Left+40,Initial.Top-17));Mask.OnMouseMove(Mask,[ssLeft],EdgePoint.X,EdgePoint.Y);SyncGeometry;EdgePoint:=Mask.ScreenToClient(Types.Point(Initial.Left+40,Initial.Top-17));Mask.OnMouseUp(Mask,mbLeft,[],EdgePoint.X,EdgePoint.Y);SyncGeometry;
   Check(Editor.Caption='截图编辑','a red edge between handles adjusts the ROI without pinning');CheckPixels(Types.Rect(Initial.Left,Initial.Top-15,Initial.Right,Initial.Bottom));DisposeEditor;
   OpenEditor;Before:=Receiver.Count;MaskHandle:=Mask.Handle;SendMessageW(MaskHandle,WM_LBUTTONDOWN,MK_LBUTTON,LPARAM(10 or(10 shl 16)));Check((Editor.Caption='截图 · 拖动图片移动')and not Tools.Visible,'native outside click commits a pin and folds the toolbar');
   Check(not IsWindowVisible(MaskHandle),'outside click immediately removes the dark mask');Application.ProcessMessages;Check(not IsWindow(MaskHandle),'outside click safely releases its own mouse-message sender after dispatch');Mask:=nil;
   Check(Receiver.Count=Before,'outside pin never copies or runs recognition');Check(Editor.ComponentCount>0,'pin keeps the actual image editor alive');Picture.OnDblClick(Picture);Check(Receiver.Count=Before+1,'double click on the committed pin keeps its independent copy gesture');DisposeEditor;
   OpenEditor;Button('贴到屏幕').Click;MoveStart:=Types.Point(Editor.Left+60,Editor.Top+80);MoveEnd:=Types.Point(MoveStart.X+40,MoveStart.Y+25);ClientPoint:=Picture.ScreenToClient(MoveStart);Picture.OnMouseDown(Picture,mbLeft,[],ClientPoint.X,ClientPoint.Y);ClientPoint:=Picture.ScreenToClient(MoveEnd);Picture.OnMouseMove(Picture,[ssLeft],ClientPoint.X,ClientPoint.Y);SyncGeometry;ClientPoint:=Picture.ScreenToClient(MoveEnd);Picture.OnMouseUp(Picture,mbLeft,[],ClientPoint.X,ClientPoint.Y);SyncGeometry;
   Changed:=Initial;OffsetRect(Changed,40,25);Check(EqualRect(Editor.BoundsRect,Changed),'a committed pin moves its floating window');Button('提取文本').Click;Check(PixelHash(Receiver.Image)=OriginalPixels,'moving a committed pin preserves its bitmap rather than recropping desktop content');DisposeEditor;
   R:=ResizeCaptureROI(Types.Rect(-800,-500,-600,-300),Types.Rect(-1920,-1080,0,0),1,-4000,-4000);Check((R.Left=-1920)and(R.Top=-1080)and(R.Right=-600)and(R.Bottom=-300),'negative-coordinate resizing is limited to frozen source bounds');
   Check(TestApplicationWindowIsolated,'test application proxy stays hidden and outside the taskbar');WriteLn('PASS ',Checks,' real frozen ROI, eight-handle, annotation and pin checks');
  finally if Editor<>nil then Editor.Free;Receiver.Image.Free;Receiver.Free;Expected.Free;Crop.Free;Desktop.Free;SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(Previous)));ReloadEditorShortcuts;end;
 except on E:Exception do begin WriteLn('FAIL ',E.Message);DumpExceptionBackTrace(Output);Halt(1);end;end;
end.
