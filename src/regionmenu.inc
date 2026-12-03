procedure TRegionPicker.BuildMenu;
var Sub:TMenuItem;
  function Item(Parent:TMenuItem; const CaptionText:string; CommandId:Integer):TMenuItem;
  begin Result:=TMenuItem.Create(Self); Result.Caption:=CaptionText; Result.Tag:=CommandId; Result.OnClick:=@MenuClicked; Parent.Add(Result); end;
begin
  FMenu:=TPopupMenu.Create(Self); FMenu.OnPopup:=@PrepareMenu;
  FStartItem:=Item(FMenu.Items,FStartCaption,0); FStopItem:=Item(FMenu.Items,'停止',1); Item(FMenu.Items,'-',-1);
  FResizeItem:=Item(FMenu.Items,'重新选择区域',10); Item(FMenu.Items,'截取当前区域',11); FTopItem:=Item(FMenu.Items,'置顶',12);
  FSizeItem:=Item(FMenu.Items,'尺寸',-1);
  Item(FSizeItem,'640 × 360',100); Item(FSizeItem,'1280 × 720',101); Item(FSizeItem,'1920 × 1080',102); Item(FSizeItem,'自定义…',103);
  Sub:=Item(FMenu.Items,'不透明度',-1); Item(Sub,'100%',600); Item(Sub,'90%',590); Item(Sub,'75%',575); Item(Sub,'50%',550);
  Item(FMenu.Items,'-',-1);
  if FIsLive then Item(FMenu.Items,'复制观看地址',20) else Item(FMenu.Items,'打开输出文件夹',21);
  Item(FMenu.Items,'录像文件列表',22); Item(FMenu.Items,'设置',23); Item(FMenu.Items,'-',-1); Item(FMenu.Items,'关闭选框',24);
end;
procedure TRegionPicker.PrepareMenu(Sender:TObject);
begin
  FStartItem.Caption:=FStartButton.Caption; FStartItem.Enabled:=FStartButton.Enabled; FStopItem.Enabled:=FActive and FStopButton.Enabled;
  FResizeItem.Enabled:=not FActive; FSizeItem.Enabled:=not FActive; FTopItem.Checked:=FormStyle=fsStayOnTop;
end;
procedure TRegionPicker.OpenMenu(Sender:TObject);
var P:TPoint;
begin P:=FHeader.ClientToScreen(Types.Point(0,FHeader.Height)); FMenu.PopUp(P.X,P.Y); end;
procedure TRegionPicker.MenuClicked(Sender:TObject);
var CommandId,W,H,Split:Integer; R:TRect; ValueText:string;
  procedure Action(Command:TRegionCommand);
  begin if Assigned(FOnAction) then FOnAction(Self,Command); end;
begin
  CommandId:=TComponent(Sender).Tag;
  case CommandId of
    0:Start; 1:Action(rcStop); 10:if not FActive then Action(rcReselect); 11:Action(rcSnapshot);
    12:begin
      if FormStyle=fsStayOnTop then begin FormStyle:=fsNormal; FHeader.FormStyle:=fsNormal; end
      else begin FormStyle:=fsStayOnTop; FHeader.FormStyle:=fsStayOnTop; end;
      SetRegion(FRegion);
    end;
    20:Action(rcCopyURL); 21:Action(rcOutputFolder); 22:Action(rcFileList); 23:Action(rcSettings); 24:CancelClicked(Self);
    100..103:if not FActive then
    begin
      case CommandId of
        100:begin W:=640; H:=360; end;
        101:begin W:=1280; H:=720; end;
        102:begin W:=1920; H:=1080; end;
        else begin
          ValueText:=Format('%dx%d',[FRegion.Right-FRegion.Left,FRegion.Bottom-FRegion.Top]);
          if not InputQuery('区域尺寸','宽 × 高',ValueText) then Exit;
          ValueText:=StringReplace(LowerCase(ValueText),'×','x',[rfReplaceAll]); Split:=Pos('x',ValueText);
          if (Split=0)or not TryStrToInt(Trim(Copy(ValueText,1,Split-1)),W)or not TryStrToInt(Trim(Copy(ValueText,Split+1,100)),H)or(W<192)or(H<100) then
          begin MessageDlg('请输入不小于 192x100 的尺寸。',mtError,[mbOK],0); Exit; end;
        end;
      end;
      R:=Types.Rect(FRegion.Left,FRegion.Top,FRegion.Left+W,FRegion.Top+H); SetRegion(R);
    end;
    550..600:begin
      SetWindowLongPtr(Handle,GWL_EXSTYLE,GetWindowLongPtr(Handle,GWL_EXSTYLE)or WS_EX_LAYERED);
      SetWindowLongPtr(FHeader.Handle,GWL_EXSTYLE,GetWindowLongPtr(FHeader.Handle,GWL_EXSTYLE)or WS_EX_LAYERED);
      SetLayeredWindowAttributes(Handle,0,Round((CommandId-500)*255/100),LWA_ALPHA);
      SetLayeredWindowAttributes(FHeader.Handle,0,Round((CommandId-500)*255/100),LWA_ALPHA);
    end;
  end;
end;
