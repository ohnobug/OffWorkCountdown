constructor TPinForm.CreatePin(Image:TBitmap; const Origin:TPoint; Handler:TScreenshotCommand;Editing:Boolean;ShowNow:Boolean);
var I:Integer; B:TButton; S:TSpeedButton; C:TComboBox;
const Names:array[0..4]of string=('收起工具栏','提取文本','保存','复制','关闭');
      Tags:array[0..4]of Integer=(4,2,1,0,3);
      Hints:array[0..11]of string=('移动图片','矩形','椭圆','箭头','画笔','荧光笔','马赛克','文字','橡皮擦（恢复原图）','撤销 Ctrl+Z','重做 Ctrl+Y','标注颜色');
      Glyphs:array[0..11]of string=('↔','□','○','↗','╱','▰','▦','T','◇','↶','↷','●');
begin
  inherited CreateNew(nil); FEditor:=TImageEditor.Create(Image); FHandler:=Handler;
  FZoom:=100; FShowTools:=True; FTool:=atMove;FEditing:=Editing;FInteractive:=ShowNow;
  BorderStyle:=bsNone; FormStyle:=fsStayOnTop; ShowInTaskbar:=stNever; Scaled:=False;
  Caption:='截图 · 拖动图片移动'; Color:=$00251B11; Font.Name:='Microsoft YaHei UI';
  if FEditing then Caption:='截图编辑';
  Position:=poDesigned; SetBounds(Origin.X,Origin.Y,Image.Width,Image.Height);
  OnChangeBounds:=@PositionToolbar;
  FToolbar:=TForm.CreateNew(nil); FToolbar.Caption:='截图工具';
  FToolbar.BorderStyle:=bsNone; FToolbar.FormStyle:=fsStayOnTop; FToolbar.ShowInTaskbar:=stNever;
  FToolbar.Position:=poDesigned; FToolbar.Scaled:=False; FToolbar.Color:=Color;
  FToolbar.Font.Assign(Font); FToolbar.Font.PixelsPerInch:=96; FToolbar.PopupMode:=pmExplicit; FToolbar.PopupParent:=Self;
  FToolbar.SetBounds(0,0,456,82); FToolbar.OnMouseDown:=@MoveImage;
  FToolbar.OnClose:=@CloseToolbar; FToolbar.KeyPreview:=True; FToolbar.OnKeyDown:=@ClosePin;
  for I:=0 to 11 do
  begin
    S:=TCaptureIconButton.Create(Self); S.Parent:=FToolbar; TCaptureIconButton(S).Kind:=I;
    S.Hint:=Hints[I]; S.ShowHint:=True;
    S.Font.Name:='Segoe UI Symbol'; S.Font.Size:=15; S.Font.Color:=$00E8DED2;
    S.SetBounds(8+I*32,5,30,32); S.Flat:=True;
    if I<=8 then begin S.GroupIndex:=1; S.Tag:=I; S.Down:=I=0; S.OnClick:=@SelectTool; end
    else begin S.Tag:=I+1; S.OnClick:=@Command; end;
    if I=9 then FUndoButton:=S; if I=10 then FRedoButton:=S;
  end;
  C:=TComboBox.Create(Self); C.Parent:=FToolbar; C.Style:=csDropDownList;
  C.SetBounds(397,9,51,26); C.Items.Add('2 px'); C.Items.Add('3 px'); C.Items.Add('6 px'); C.Items.Add('10 px');
  C.ItemIndex:=1; C.OnChange:=@WidthChanged; C.Hint:='线宽'; C.ShowHint:=True;
  for I:=0 to 4 do
  begin
    B:=TButton.Create(Self); B.Parent:=FToolbar; B.Caption:=Names[I]; B.Tag:=Tags[I];
    if(I=0)and FEditing then begin B.Caption:='贴到屏幕';B.Tag:=8;B.Hint:='贴到屏幕 Ctrl+T';B.ShowHint:=True;end;
    B.SetBounds(8+I*88,44,80,30); B.OnClick:=@Command;
  end;
  FPicture:=TPaintBox.Create(Self); FPicture.Parent:=Self; FPicture.Align:=alClient;
  FPicture.OnPaint:=@DrawImage; FPicture.OnMouseDown:=@MoveImage;
  FPicture.OnMouseMove:=@PaintMove; FPicture.OnMouseUp:=@PaintUp; FPicture.Cursor:=crSizeAll;
  FPicture.OnDblClick:=@CopyDoubleClick;
  BuildMenu; FPicture.PopupMenu:=FMenu; PopupMenu:=FMenu;
  OnKeyDown:=@ClosePin; OnClose:=@ReleasePin; KeyPreview:=True;if ShowNow then Show;
  FShadow:=TImageShadow.Create(Handle);if not ShowNow then FShadow.SetVisible(False);
  RefreshImage;PositionToolbar(nil);if ShowNow then FToolbar.Show;
end;

destructor TPinForm.Destroy;
begin FreeAndNil(FShadow); FreeAndNil(FToolbar); FEditor.Free; inherited Destroy; end;
procedure TPinForm.PositionToolbar(Sender:TObject);
var Work,R:TRect; X,Y,W,H,DPI:Integer;
begin
  if Assigned(FShadow) then FShadow.Update(BoundsRect);
  if FToolbar=nil then Exit;
  DPI:=Screen.MonitorFromPoint(Types.Point(Left+Width div 2,Top+Height div 2)).PixelsPerInch;
  FToolbar.AutoAdjustLayout(lapAutoAdjustForDPI,FToolbar.PixelsPerInch,DPI,1,1);
  Work:=WorkAreaAt(Types.Point(Left+Width div 2,Top+Height div 2));
  W:=Min(MulDiv(456,DPI,96),Work.Right-Work.Left); H:=MulDiv(82,DPI,96); X:=Left; Y:=Top-H-8;
  if Y<Work.Top+8 then Y:=Top+Height+8;
  if Y+H>Work.Bottom-8 then Y:=Work.Top+8;
  R:=PopupBounds(Types.Point(X-12,Y-12),W,H,Work);
  FToolbar.SetBounds(R.Left,R.Top,R.Right-R.Left,R.Bottom-R.Top);
end;
procedure TPinForm.CloseToolbar(Sender:TObject; var AAction:TCloseAction);
begin AAction:=Forms.caNone; FShowTools:=False; FToolbar.Hide; end;
procedure TPinForm.DrawImage(Sender:TObject);
begin FPicture.Canvas.StretchDraw(FPicture.ClientRect,FEditor.Bitmap); end;
procedure TPinForm.RefreshImage;
begin
  SetBounds(Left,Top,Max(1,Round(FEditor.Bitmap.Width*FZoom/100)),Max(1,Round(FEditor.Bitmap.Height*FZoom/100)));
  FUndoButton.Enabled:=FEditor.CanUndo; FRedoButton.Enabled:=FEditor.CanRedo;
  FPicture.Invalidate;
end;
function TPinForm.SourcePoint(X,Y:Integer):TPoint;
begin
  Result:=Types.Point(EnsureRange(Round(X*100/FZoom),0,FEditor.Bitmap.Width-1),
    EnsureRange(Round(Y*100/FZoom),0,FEditor.Bitmap.Height-1));
end;
procedure TPinForm.WidthChanged(Sender:TObject);
const Widths:array[0..3]of Integer=(2,3,6,10);
begin FEditor.LineWidth:=Widths[TComboBox(Sender).ItemIndex]; end;
procedure TPinForm.SelectTool(Sender:TObject);
begin
  FTool:=TAnnotationTool(TComponent(Sender).Tag);
  if FTool=atMove then FPicture.Cursor:=crSizeAll else FPicture.Cursor:=crCross;
end;
procedure TPinForm.BuildMenu;
var Sub:TMenuItem; I:Integer;
const Zooms:array[0..6]of Integer=(25,50,75,100,150,200,400);
      Opacities:array[0..4]of Integer=(100,90,75,50,25);
  function Item(Parent:TMenuItem; const Text:string; Tag:Integer):TMenuItem;
  begin Result:=TMenuItem.Create(Self); Result.Caption:=Text; Result.Tag:=Tag; Result.OnClick:=@Command; Parent.Add(Result); end;
begin
  FMenu:=TPopupMenu.Create(Self); FMenu.OnPopup:=@PrepareMenu;
  FPinMenu:=Item(FMenu.Items,'贴到屏幕',8);FPinMenu.ShortCut:=ShortCut(Ord('T'),[ssCtrl]);FPinMenu.Visible:=FEditing;
  Item(FMenu.Items,'复制图像',0); Item(FMenu.Items,'图像另存为…',1); Item(FMenu.Items,'提取文本',2);
  Item(FMenu.Items,'-',-1);
  FToolbarMenu:=Item(FMenu.Items,'显示工具栏',4); FShadowMenu:=Item(FMenu.Items,'窗口阴影',5);
  Sub:=Item(FMenu.Items,'缩放',-1);
  for I:=0 to High(Zooms) do Item(Sub,IntToStr(Zooms[I])+'%',500+Zooms[I]);
  Sub:=Item(FMenu.Items,'不透明度',-1);
  for I:=0 to High(Opacities) do Item(Sub,IntToStr(Opacities[I])+'%',1000+Opacities[I]);
  Sub:=Item(FMenu.Items,'图像处理',-1);
  Item(Sub,'顺时针旋转 90°',100); Item(Sub,'水平翻转',101); Item(Sub,'垂直翻转',102); Item(Sub,'灰度',103);
  Item(FMenu.Items,'粘贴图像替换',7); Item(FMenu.Items,'-',-1);
  FLockMenu:=Item(FMenu.Items,'锁定位置',6); Item(FMenu.Items,'关闭',3);
  FSizeMenu:=Item(FMenu.Items,'',-1); FSizeMenu.Enabled:=False;
end;
procedure TPinForm.PrepareMenu(Sender:TObject);
begin
  FPinMenu.Visible:=FEditing;
  FToolbarMenu.Checked:=FShowTools; FShadowMenu.Checked:=IsWindowVisible(FShadow.Handle); FLockMenu.Checked:=FLocked;
  FSizeMenu.Caption:=Format('%d × %d · %d%%',[FEditor.Bitmap.Width,FEditor.Bitmap.Height,FZoom]);
end;
procedure TPinForm.Command(Sender:TObject);
var CaptureAction:TCaptureAction; CommandId,I:Integer; D:TColorDialog; B:TBitmap;
begin
  CommandId:=TComponent(Sender).Tag;
  case CommandId of
    0:begin CopyImage;Exit;end;1:CaptureAction:=caSave;2:CaptureAction:=caOcr;
    3:begin Close; Exit; end;
    4:begin
      FShowTools:=not FShowTools; FToolbar.Visible:=FShowTools and FInteractive;
      if not FShowTools then
      begin
        FTool:=atMove; FPicture.Cursor:=crSizeAll;
        for I:=0 to ComponentCount-1 do
          if (Components[I] is TSpeedButton)and(TSpeedButton(Components[I]).Tag=0) then TSpeedButton(Components[I]).Down:=True;
      end;
      PositionToolbar(nil); Exit;
    end;
    5:begin if FInteractive then FShadow.SetVisible(not IsWindowVisible(FShadow.Handle));Exit;end;
    6:begin FLocked:=not FLocked; Exit; end;
    7:begin
      if Clipboard.HasFormat(CF_BITMAP) then
      begin B:=TBitmap.Create; try B.Assign(Clipboard); FEditor.Replace(B); RefreshImage; finally B.Free; end; end;
      Exit;
    end;
    8:begin CommitPin;Exit;end;
    10:begin FEditor.Undo; RefreshImage; Exit; end;
    11:begin FEditor.Redo; RefreshImage; Exit; end;
    12:begin
      D:=TColorDialog.Create(Self); try D.Color:=FEditor.Color; if D.Execute then FEditor.Color:=D.Color; finally D.Free; end; Exit;
    end;
    100..103:begin FEditor.Transform(CommandId-100); RefreshImage; Exit; end;
    525..900:begin FZoom:=CommandId-500; RefreshImage; Exit; end;
    1025..1100:begin
      SetWindowLongPtr(Handle,GWL_EXSTYLE,GetWindowLongPtr(Handle,GWL_EXSTYLE)or WS_EX_LAYERED);
      SetLayeredWindowAttributes(Handle,0,Round((CommandId-1000)*255/100),LWA_ALPHA); Exit;
    end;
    else Exit;
  end;
  if Assigned(FHandler) then FHandler(CaptureAction,FEditor.Bitmap)
  else if CaptureAction=caCopy then Clipboard.Assign(FEditor.Bitmap);
end;
procedure TPinForm.MoveImage(Sender:TObject; Button:TMouseButton; Shift:TShiftState; X,Y:Integer);
var AnnotationText:string;
begin
  if Button<>mbLeft then Exit;
  if Sender=FToolbar then
  begin
    if FLocked then Exit;
    SetCaptureControl(nil); Windows.ReleaseCapture; SendMessage(Handle,WM_NCLBUTTONDOWN,HTCAPTION,0); Exit;
  end;
  if FTool=atMove then
  begin
    if FLocked then Exit;
    FMoveDown:=FPicture.ClientToScreen(Types.Point(X,Y)); FMoveOrigin:=Types.Point(Left,Top);
    FMovePending:=True;if Visible then SetCaptureControl(FPicture);Exit;
  end;
  if FTool=atText then
  begin
    AnnotationText:=''; if InputQuery('文字标注','输入文字',AnnotationText) then FEditor.AddText(SourcePoint(X,Y),AnnotationText);
    RefreshImage; Exit;
  end;
  FDrawing:=True;if Visible then SetCaptureControl(FPicture);FEditor.BeginStroke(FTool,SourcePoint(X,Y));
end;
procedure TPinForm.PaintMove(Sender:TObject; Shift:TShiftState; X,Y:Integer);
var P:TPoint; DX,DY:Integer;
begin
  if FMovePending then
  begin
    P:=FPicture.ClientToScreen(Types.Point(X,Y)); DX:=P.X-FMoveDown.X; DY:=P.Y-FMoveDown.Y;
    if (Abs(DX)>=GetSystemMetrics(SM_CXDRAG))or(Abs(DY)>=GetSystemMetrics(SM_CYDRAG)) then SetBounds(FMoveOrigin.X+DX,FMoveOrigin.Y+DY,Width,Height);
  end
  else if FDrawing then begin FEditor.MoveStroke(SourcePoint(X,Y)); FPicture.Invalidate; end;
end;
procedure TPinForm.PaintUp(Sender:TObject; Button:TMouseButton; Shift:TShiftState; X,Y:Integer);
begin
  if (Button=mbLeft)and FMovePending then begin FMovePending:=False;if GetCaptureControl=FPicture then SetCaptureControl(nil);Exit;end;
  if (Button<>mbLeft)or not FDrawing then Exit;
  FDrawing:=False;if GetCaptureControl=FPicture then SetCaptureControl(nil);FEditor.EndStroke(SourcePoint(X,Y));RefreshImage;
end;
procedure TPinForm.CopyDoubleClick(Sender:TObject);
begin
  CopyImage;
end;
procedure TPinForm.CopyImage;
begin
  FMovePending:=False;if GetCaptureControl=FPicture then SetCaptureControl(nil);
  if Assigned(FHandler) then FHandler(caCopy,FEditor.Bitmap) else Clipboard.Assign(FEditor.Bitmap);
  if FEditing then Close;
end;
procedure TPinForm.CommitPin;
var I:Integer;
begin
  if not FEditing then Exit;
  FEditing:=False;Caption:='截图 · 拖动图片移动';FTool:=atMove;FPicture.Cursor:=crSizeAll;
  FMovePending:=False;FDrawing:=False;if GetCaptureControl=FPicture then SetCaptureControl(nil);
  FShowTools:=False;FToolbar.Hide;FPinMenu.Visible:=False;
  for I:=0 to ComponentCount-1 do
    if(Components[I]is TButton)and(TButton(Components[I]).Tag=8)then begin TButton(Components[I]).Tag:=4;TButton(Components[I]).Caption:='收起工具栏';TButton(Components[I]).Hint:='';end;
end;
procedure TPinForm.ClosePin(Sender:TObject; var Key:Word; Shift:TShiftState);
begin
  if Key=VK_ESCAPE then begin Close; Key:=0; end
  else if(Key=VK_RETURN)and FEditing then begin CopyImage;Key:=0;end
  else if ssCtrl in Shift then
  begin
    case Key of
      Ord('Z'):FEditor.Undo; Ord('Y'):FEditor.Redo;
      Ord('C'):begin CopyImage;Key:=0;Exit;end;
      Ord('T'):begin CommitPin;Key:=0;Exit;end;
      Ord('S'):if Assigned(FHandler) then FHandler(caSave,FEditor.Bitmap);
      else Exit;
    end;
    RefreshImage; Key:=0;
  end;
end;
procedure TPinForm.ReleasePin(Sender:TObject; var AAction:TCloseAction);
begin
  if FToolbar<>nil then FToolbar.Hide;if FShadow<>nil then FShadow.SetVisible(False);
  AAction:=caFree;
end;
