Procedure TRegionPicker.BuildMenu;

Var Sub: TMenuItem;
  I: Integer;
Function Item(Parent:TMenuItem;Const CaptionText:String;CommandId:Integer): TMenuItem;
Begin
  Result := TMenuItem.Create(Self);
  Result.Caption := CaptionText;
  Result.Tag := CommandId;
  If CommandId>=0 Then Result.OnClick := @MenuClicked;
  Parent.Add(Result);
End;
Procedure Sizes(Root:TMenuItem);

Const W: array[0..10] Of Integer = (320,480,480,640,640,848,1024,1280,1920,608,720);
  H: array[0..10] Of Integer = (240,268,360,360,480,480,768,720,1080,1080,1280);

Var J: Integer;
  M: TMenuItem;
Begin
  M := Item(Root,'全屏幕',30);
  M.ShortCut := ShortCut(VK_RETURN,[ssCtrl]);
  Item(Root,'-',-1);
  For J:=0 To 10 Do
    Begin
      M := Item(Root,Format('%d × %d',[W[J],H[J]]),110+J);
      If J<9 Then M.ShortCut := ShortCut(Ord('1')+J,[ssCtrl]);
    End;
  M := Item(Root,'自定义尺寸…',103);
  M.ShortCut := ShortCut(Ord('U'),[ssCtrl]);
  Item(Root,'-',-1);
  Item(Root,'自由比例',130);
  Item(Root,'画面比例 4:3',131);
  Item(Root,'画面比例 16:9',132);
End;
Begin
  FMenu := TPopupMenu.Create(Self);
  FMenu.OnPopup := @PrepareMenu;
  FStartItem := Item(FMenu.Items,FStartCaption,0);
  FStopItem := Item(FMenu.Items,'停止',1);
  Item(FMenu.Items,'-',-1);
  FResizeItem := Item(FMenu.Items,'重新选择区域',10);
  FResizeItem.ShortCut := ShortCut(Ord('F'),[ssCtrl,ssShift]);
  Item(FMenu.Items,'截取当前区域',11);
  Item(FMenu.Items,'复制到剪贴板',32).ShortCut := ShortCut(Ord('C'),[ssCtrl]);
  Item(FMenu.Items,'绘制模式',31).ShortCut := ShortCut(Ord('D'),[ssCtrl,ssAlt]);
  Item(FMenu.Items,'-',-1);
  FShowItem := Item(FMenu.Items,'显示 / 隐藏工具条',34);
  FShowItem.ShortCut := ShortCut(Ord('H'),[ssCtrl,ssAlt]);
  FTopItem := Item(FMenu.Items,'置顶',12);
  FHideItem := Item(FMenu.Items,'录制时隐藏主窗口',33);
  FDelayItem := Item(FMenu.Items,'倒数计时',-1);
  Item(FDelayItem,'关闭',200);
  For I:=1 To 10 Do
    Item(FDelayItem,IntToStr(I)+' 秒',200+I);
  FSizeItem := Item(FMenu.Items,'尺寸',-1);
  Sizes(FSizeItem);
  Sub := Item(FMenu.Items,'工具条不透明度',-1);
  For I:=10 Downto 2 Do
    Item(Sub,IntToStr(I*10)+'%',500+I*10);
  FAdjustItem := Item(FMenu.Items,'调整',-1);
  Item(FAdjustItem,'左移 1 像素',400);
  Item(FAdjustItem,'右移 1 像素',401);
  Item(FAdjustItem,'上移 1 像素',402);
  Item(FAdjustItem,'下移 1 像素',403);
  Item(FAdjustItem,'-',-1);
  Item(FAdjustItem,'增加宽度',404);
  Item(FAdjustItem,'减少宽度',405);
  Item(FAdjustItem,'增加高度',406);
  Item(FAdjustItem,'减少高度',407);
  Item(FMenu.Items,'-',-1);
  If FIsLive Then Item(FMenu.Items,'复制观看地址',20)
  Else Item(FMenu.Items,'打开输出文件夹',21);
  Item(FMenu.Items,'录像文件列表',22);
  Item(FMenu.Items,'设置',23);
  Item(FMenu.Items,'-',-1);
  Item(FMenu.Items,'关闭选框',24);
  FSizeMenu := TPopupMenu.Create(Self);
  FSizeMenu.OnPopup := @PrepareMenu;
  Sizes(FSizeMenu.Items);
  FAlphaMenu := TPopupMenu.Create(Self);
  FAlphaMenu.OnPopup := @PrepareMenu;
  For I:=10 Downto 2 Do
    Item(FAlphaMenu.Items,IntToStr(I*10)+'%',500+I*10);
End;
Procedure TRegionPicker.PrepareMenu(Sender:TObject);

Var Editable: Boolean;
Procedure Checks(Root:TMenuItem);

Var I: Integer;
  M: TMenuItem;
Begin
  For I:=0 To Root.Count-1 Do
    Begin
      M := Root.Items[I];
      If M.Tag In[200..210]Then M.Checked := (M.Tag-200)=FDelay;
      If (M.Tag>=520)And(M.Tag<=600)Then M.Checked := (M.Tag-500)=FOpacity;
      If M.Tag In[130..132]Then Case M.Tag Of
                                  130: M.Checked := FRatio=0;
                                  131: M.Checked := Abs(FRatio-4/3)<0.001;
                                  132: M.Checked := Abs(FRatio-16/9)<0.001;
        End;
      If (M.Tag In[30,103,110..120,130..132,200..210])Or((M.Tag>=400)And(M.Tag<=407))Then M.Enabled := Editable;
      If M.Count>0 Then Checks(M);
    End;
End;
Begin
  Editable := Not FActive And Not FStartRequested And(FCountdown=0);
  FStartItem.Caption := FStartCaption;
  If FActive Then
    Begin
      If FIsLive Then FStartItem.Caption := '复制观看地址'
      Else If FPaused Then FStartItem.Caption := '继续'
      Else FStartItem.Caption := '暂停';
    End;
  FStartItem.Enabled := (Editable Or FActive)And(Not FActive Or FStopButton.Enabled);
  FStopItem.Enabled := FActive And FStartButton.Enabled;
  FResizeItem.Enabled := Editable;
  FSizeItem.Enabled := Editable;
  FAdjustItem.Enabled := Editable;
  FDelayItem.Enabled := Editable;
  FTopItem.Checked := FormStyle=fsStayOnTop;
  FShowItem.Checked := Not FHeaderHidden;
  FHideItem.Checked := FHideWorkspace;
  Checks(FMenu.Items);
  Checks(FSizeMenu.Items);
  Checks(FAlphaMenu.Items);
End;
Procedure TRegionPicker.OpenMenu(Sender:TObject);

Var P: TPoint;
  C: TControl;
Begin
  C := TControl(Sender);
  P := C.ClientToScreen(Types.Point(0,C.Height));
  If Sender=FPresetButton Then FSizeMenu.PopUp(P.X,P.Y)
  Else If Sender=FAlphaButton Then FAlphaMenu.PopUp(P.X,P.Y)
  Else FMenu.PopUp(P.X,P.Y);
End;
Procedure TRegionPicker.MenuClicked(Sender:TObject);

Const Widths: array[0..10] Of Integer = (320,480,480,640,640,848,1024,1280,1920,608,720);
  Heights: array[0..10] Of Integer = (240,268,360,360,480,480,768,720,1080,1080,1280);

Var CommandId,W,H,Split: Integer;
  R: TRect;
  ValueText: string;
  Editable: Boolean;
Begin
  CommandId := TComponent(Sender).Tag;
  Editable := Not FActive And Not FStartRequested And(FCountdown=0);
  If ((CommandId In[10,30,103,110..120,130..132,200..210])Or((CommandId>=400)And(CommandId<=407)))And Not Editable Then
    Exit;
  Case CommandId Of
    0: Start;
    1: Action(rcStop);
    10: Action(rcReselect);
    11: Action(rcSnapshot);
    12:
        Begin
          If FormStyle=fsStayOnTop Then
            Begin
              FormStyle := fsNormal;
              FHeader.FormStyle := fsNormal;
            End
          Else
            Begin
              FormStyle := fsStayOnTop;
              FHeader.FormStyle := fsStayOnTop;
            End;
          If FOverlay<>Nil Then
            Begin
              FOverlay.FormStyle := FormStyle;
              FOverlay.Tools.FormStyle := FormStyle;
            End;
          SetRegion(FRegion);
        End;
    20: Action(rcCopyURL);
    21: Action(rcOutputFolder);
    22: Action(rcFileList);
    23: Action(rcSettings);
    24: CancelClicked(Self);
    30:
        Begin
          R := Screen.MonitorFromRect(FRegion).BoundsRect;
          SetRegion(R);
        End;
    31: ToggleDraw;
    32: Action(rcCopyRegion);
    33: FHideWorkspace := Not FHideWorkspace;
    34:
        Begin
          FHeaderHidden := Not FHeaderHidden;
          If FHeaderHidden Then
            Begin
              FHeader.Hide;
              If FOverlay<>Nil Then FOverlay.HideTools;
            End
          Else
            Begin
              FHeader.Show;
              FHeader.BringToFront;
            End;
        End;
    103:
         Begin
           ValueText := Format('%dx%d',[FRegion.Right-FRegion.Left,FRegion.Bottom-FRegion.Top]);
           If Not InputQuery('区域尺寸','宽 × 高',ValueText)Then Exit;
           ValueText := StringReplace(LowerCase(ValueText),'×','x',[rfReplaceAll]);
           Split := Pos('x',ValueText);
           If (Split=0)Or Not TryStrToInt(Trim(Copy(ValueText,1,Split-1)),W)Or Not TryStrToInt(Trim(Copy(ValueText,Split
              +1,100)),H)Or(W<MinimumWidth)Or(H<MinimumHeight)Then
             Begin
               MessageDlg('请输入不小于 192x100 的尺寸。',mtError,[mbOK],0);
               Exit;
             End;
           SetRegion(Types.Rect(FRegion.Left,FRegion.Top,FRegion.Left+W,FRegion.Top+H));
         End;
    110..120:
              Begin
                W := Widths[CommandId-110];
                H := Heights[CommandId-110];
                SetRegion(Types.Rect(FRegion.Left,FRegion.Top,FRegion.Left+W,FRegion.Top+H));
              End;
    130: FRatio := 0;
    131,132:
             Begin
               If CommandId=131 Then FRatio := 4/3
               Else FRatio := 16/9;
               W := FRegion.Right-FRegion.Left;
               SetRegion(Types.Rect(FRegion.Left,FRegion.Top,FRegion.Right,FRegion.Top+Round(W/FRatio)));
             End;
    200..210: FDelay := CommandId-200;
    400..407:
              Begin
                R := FRegion;
                Case CommandId Of
                  400: OffsetRect(R,-1,0);
                  401: OffsetRect(R,1,0);
                  402: OffsetRect(R,0,-1);
                  403: OffsetRect(R,0,1);
                  404: Inc(R.Right);
                  405: Dec(R.Right);
                  406: Inc(R.Bottom);
                  407: Dec(R.Bottom);
                End;
                SetRegion(R);
              End;
    520..600:
              Begin
                FOpacity := CommandId-500;
                ApplyOpacity;
              End;
  End;
  SavePreferences;
End;
