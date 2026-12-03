
Unit V16Pages;
{$mode objfpc}{$H+}{$codepage utf8}

Interface

Uses Classes,SysUtils,Math,Types,Windows,Forms,Controls,Graphics,StdCtrls,ExtCtrls,Spin,Dialogs,Clipbrd,
WidgetModel,WidgetRenderer,WidgetManager,CursorThemes,NativeShare,DesktopServices,WorkClock;

Type
  TNativePage = Class(TPanel)
    Protected
      Function L(Const S:String;X,Y:Integer;P:TWinControl=Nil): TLabel;
      Function E(Const S:String;X,Y,W:Integer;P:TWinControl=Nil): TEdit;
      Function B(Const S:String;X,Y,W:Integer;Handler:TNotifyEvent;P:TWinControl=Nil): TButton;
      Function N(V,Min,Max,X,Y,W:Integer;P:TWinControl=Nil): TSpinEdit;
      Function CB(Const S:String;X,Y:Integer;P:TWinControl=Nil): TCheckBox;
      Function Combo(Const Items:String;X,Y,W:Integer;P:TWinControl=Nil): TComboBox;
    Public constructor Create(AOwner:TComponent);
      override;
  End;
  TSharePage = Class(TNativePage)
    Private FRoot,FURL: TEdit;
      FAddress: TComboBox;
      FPort: TSpinEdit;
      FUpload: TCheckBox;
      FStatus: TLabel;
      FStart: TButton;
      Procedure Browse(Sender:TObject);
      Procedure Toggle(Sender:TObject);
      Procedure CopyURL(Sender:TObject);
    Public constructor Create(AOwner:TComponent);
      override;
      Procedure Save;
  End;
  TCursorPage = Class(TNativePage)
    Private FGrid: TScrollBox;
      FRoleGrid: TPanel;
      FRoleImages: array[0..16] Of TImage;
      FPreview: TPaintBox;
      FTheme,FRole: TComboBox;
      FScale,FX,FY: TSpinEdit;
      FEnabled,FAnimated,FDark: TCheckBox;
      FLoading: Boolean;
      FPreviewHandle: HCURSOR;
      Procedure ThemeClick(Sender:TObject);
      Procedure Selection(Sender:TObject);
      Procedure PaintPreview(Sender:TObject);
      Procedure Restore(Sender:TObject);
      Procedure Filter(Sender:TObject);
      Procedure RoleClick(Sender:TObject);
    Public constructor Create(AOwner:TComponent);
      override;
      destructor Destroy;
      override;
      Procedure Save;
  End;
  TClockPage = Class(TNativePage)
    Private
      FGrid,FConfig: TScrollBox;
      FFilter,FInstances,FMonitor,FTheme,FZone,FFont,FPosition: TComboBox;
      FCities: array[0..3] Of TComboBox;
      FCityCount,FScale,FOpacity,FDuration,FLunch: TSpinEdit;
      FDays: TCheckGroup;
      FName,FStart,FEnd,FLunchAt,FPay,FStartLabel,FEndLabel,FIncome,FCurrency,FTitle: TEdit;
      FEnabled,FLocked,FThrough,FSeconds,FTicks,F24: TCheckBox;
      FPreview: TPaintBox;
      FWork,FWorld,FTimerPanel: TPanel;
      FTimerButton,FTimerReset,FAdjust,FAddButton,FRemoveButton: TButton;
      FSelected: TClockInstance;
      FLoading: Boolean;
      FAccent: TColor;
      FHandColor: string;
      FUpdate: TTimer;
      Procedure TilePaint(Sender:TObject);
      Procedure TileClick(Sender:TObject);
      Procedure ToggleTile(Sender:TObject);
      Procedure Filter(Sender:TObject);
      Procedure InstanceChanged(Sender:TObject);
      Procedure PreviewPaint(Sender:TObject);
      Procedure Duplicate(Sender:TObject);
      Procedure Remove(Sender:TObject);
      Procedure Changed(Sender:TObject);
      Procedure ChooseColor(Sender:TObject);
      Procedure TimerAction(Sender:TObject);
      Procedure Tick(Sender:TObject);
      Procedure Adjust(Sender:TObject);
      Procedure BuildGrid;
      Procedure Fill;
      Procedure PopulateInstances;
      Procedure ReadControls(Target:TClockInstance=Nil);
    Public constructor Create(AOwner:TComponent);
      override;
      Procedure Save;
      Procedure SelectInstance(C:TClockInstance);
  End;

Implementation

Uses ShellAPI,ToolsConfig,fpjson,V16Storage;
Procedure ScaleNew(C:TControl);

Var F: TCustomForm;
Begin
  F := GetParentForm(C);
  If (F<>Nil)And(F.PixelsPerInch<>96)Then C.AutoAdjustLayout(lapAutoAdjustForDPI,96,F.PixelsPerInch,1,1);
End;
constructor TNativePage.Create(AOwner:TComponent);
Begin
  inherited Create(AOwner);
  BevelOuter := bvNone;
  Color := $f8f6f3;
  Font.Name := 'Microsoft YaHei UI';
  Font.Size := 9;
End;
Function TNativePage.L(Const S:String;X,Y:Integer;P:TWinControl): TLabel;
Begin
  If P=Nil Then P := Self;
  Result := TLabel.Create(Self);
  Result.Parent := P;
  Result.Caption := S;
  Result.SetBounds(X,Y,180,20);
  Result.Font.Color := $6f5b48;
End;
Function TNativePage.E(Const S:String;X,Y,W:Integer;P:TWinControl): TEdit;
Begin
  If P=Nil Then P := Self;
  Result := TEdit.Create(Self);
  Result.Parent := P;
  Result.Text := S;
  Result.SetBounds(X,Y,W,26);
End;
Function TNativePage.B(Const S:String;X,Y,W:Integer;Handler:TNotifyEvent;P:TWinControl): TButton;
Begin
  If P=Nil Then P := Self;
  Result := TButton.Create(Self);
  Result.Parent := P;
  Result.Caption := S;
  Result.SetBounds(X,Y,W,28);
  Result.OnClick := Handler;
End;
Function TNativePage.N(V,Min,Max,X,Y,W:Integer;P:TWinControl): TSpinEdit;
Begin
  If P=Nil Then P := Self;
  Result := TSpinEdit.Create(Self);
  Result.Parent := P;
  Result.SetBounds(X,Y,W,26);
  Result.MinValue := Min;
  Result.MaxValue := Max;
  Result.Value := V;
End;
Function TNativePage.CB(Const S:String;X,Y:Integer;P:TWinControl): TCheckBox;
Begin
  If P=Nil Then P := Self;
  Result := TCheckBox.Create(Self);
  Result.Parent := P;
  Result.Caption := S;
  Result.SetBounds(X,Y,160,24);
End;
Function TNativePage.Combo(Const Items:String;X,Y,W:Integer;P:TWinControl): TComboBox;
Begin
  If P=Nil Then P := Self;
  Result := TComboBox.Create(Self);
  Result.Parent := P;
  Result.Style := csDropDownList;
  Result.SetBounds(X,Y,W,26);
  Result.Items.Delimiter := '|';
  Result.Items.StrictDelimiter := True;
  Result.Items.DelimitedText := Items;
  Result.ItemIndex := 0;
End;
constructor TSharePage.Create(AOwner:TComponent);

Var C: TShareConfig;
Begin
  inherited;
  C := Services.Share.Config;
  L('共享文件夹',12,12);
  FRoot := E(C.Root,12,36,450);
  B('浏览',470,35,76,@Browse);
  L('监听 IPv4 地址',12,84);
  FAddress := Combo('',12,108,240);
  FAddress.Style := csDropDown;
  ShareAddresses(FAddress.Items);
  FAddress.Text := C.Address;
  L('端口',294,84);
  FPort := N(C.Port,1024,65535,294,108,140);
  FUpload := CB('允许网页拖放上传',12,158);
  FUpload.Width := 300;
  FUpload.Checked := C.Upload;
  FStatus := L('未启动',12,210);
  If Services.Share.Running Then FStatus.Caption := '共享中';
  L('访问地址',12,248);
  FURL := E('',12,273,450);
  FURL.ReadOnly := True;
  B('复制',470,272,76,@CopyURL);
  L('接收的文件保存在共享文件夹；同名文件不会覆盖。',12,318);
  FStart := B('启动共享',430,368,116,@Toggle);
  If Services.Share.Running Then
    Begin
      FStart.Caption := '停止共享';
      FURL.Text := Services.Share.URL;
    End;
End;
Procedure TSharePage.Browse(Sender:TObject);

Var P: string;
Begin
  P := FRoot.Text;
  If SelectDirectory('共享文件夹','',P)Then FRoot.Text := P;
End;
Procedure TSharePage.Save;

Var C: TShareConfig;
Begin
  C.Root := Trim(FRoot.Text);
  C.Address := Trim(FAddress.Text);
  C.Port := FPort.Value;
  C.Upload := FUpload.Checked;
  C.Enabled := Services.Share.Running;
  Services.Share.Configure(C);
  If C.Enabled Then FURL.Text := Services.Share.URL;
End;
Procedure TSharePage.Toggle(Sender:TObject);

Var C: TShareConfig;
Begin
  Try
    If Services.Share.Running Then
      Begin
        Services.Share.Stop;
        Save;
        FStart.Caption := '启动共享';
        FStatus.Caption := '已停止';
        FURL.Text := '';
      End
    Else
      Begin
        C.Root := Trim(FRoot.Text);
        C.Address := Trim(FAddress.Text);
        C.Port := FPort.Value;
        C.Upload := FUpload.Checked;
        C.Enabled := True;
        Services.Share.Start(C);
        FURL.Text := Services.Share.URL;
        FStart.Caption := '停止共享';
        FStatus.Caption := '共享中';
      End;
  Except
    on E: Exception Do MessageDlg(E.Message,mtError,[mbOK],0);
End;
End;
Procedure TSharePage.CopyURL(Sender:TObject);
Begin
  If Services.Share.Running Then Clipboard.AsText := FURL.Text;
End;
constructor TCursorPage.Create(AOwner:TComponent);

Var I: Integer;
  Scroll: TScrollBox;
  P: TPaintBox;
Begin
  inherited;
  FTheme := Combo('全部|萌宠|自然|像素与个性',0,0,170);
  FTheme.OnChange := @Filter;
  FGrid := TScrollBox.Create(Self);
  FGrid.Parent := Self;
  FGrid.SetBounds(0,36,354,365);
  FGrid.BorderStyle := bsNone;
  FGrid.Color := $f8f6f3;
  FGrid.HorzScrollBar.Visible := False;
  Scroll := TScrollBox.Create(Self);
  Scroll.Parent := Self;
  Scroll.SetBounds(366,0,198,401);
  Scroll.BorderStyle := bsNone;
  Scroll.Color := clWhite;
  Scroll.HorzScrollBar.Visible := False;
  FPreview := TPaintBox.Create(Self);
  FPreview.Parent := Scroll;
  FPreview.SetBounds(12,12,158,110);
  FPreview.OnPaint := @PaintPreview;
  FDark := CB('深色预览',12,128,Scroll);
  FDark.OnChange := @Selection;
  FRole := Combo(
'正常选择|帮助选择|后台运行|忙碌等待|精确选择|文本选择|手写|不可用|垂直调整|水平调整|对角调整Ⅰ|对角调整Ⅱ|移动|候选选择|链接选择|位置选择|人员选择'
           ,12,160,158,Scroll);
  FRole.OnChange := @Selection;
  FRoleGrid := TPanel.Create(Self);
  FRoleGrid.Parent := Scroll;
  FRoleGrid.SetBounds(10,198,164,204);
  FRoleGrid.BevelOuter := bvNone;
  FRoleGrid.Color := clWhite;
  For I:=0 To 16 Do
    Begin
      FRoleImages[I] := TImage.Create(Self);
      With FRoleImages[I] Do
        Begin
          Parent := FRoleGrid;
          SetBounds((I Mod 4)*41,(I Div 4)*40,36,36);
          Stretch := True;
          Proportional := True;
          Tag := I;
          Hint := FRole.Items[I];
          ShowHint := True;
          OnClick := @RoleClick;
          Picture.LoadFromFile(Services.Cursors.ImagePath(Services.Cursors.Selected,I));
        End;
    End;
  L('热点 X / Y（40 × 40）',12,426,Scroll);
  FX := N(2,0,39,12,448,72,Scroll);
  FY := N(2,0,39,96,448,72,Scroll);
  FX.OnChange := @Selection;
  FY.OnChange := @Selection;
  L('大小 %',12,492,Scroll);
  FScale := N(Services.Cursors.Scale,75,150,92,488,76,Scroll);
  FScale.OnChange := @Selection;
  FAnimated := CB('等待动画',12,528,Scroll);
  FAnimated.Checked := Services.Cursors.Animated;
  FAnimated.OnChange:=@Selection;
  FEnabled := CB('应用到系统',12,560,Scroll);
  FEnabled.Checked := Services.Cursors.Enabled;
  B('恢复原方案',12,598,158,@Restore,Scroll);
  Filter(Nil);
End;
Procedure TCursorPage.Filter(Sender:TObject);

Var I,J: Integer;
  Tile: TPanel;
  Img: TImage;
  Category: Integer;
Begin
  While FGrid.ControlCount>0 Do
    FGrid.Controls[0].Free;
  J := 0;
  For I:=0 To Services.Cursors.Count-1 Do
    Begin
      Category := 3;
      If Services.Cursors.Theme(I).ID<10 Then Category := 1
      Else If Services.Cursors.Theme(I).ID<18 Then Category := 2;
      If (FTheme.ItemIndex>0)And(FTheme.ItemIndex<>Category)Then Continue;
      Tile := TPanel.Create(Self);
      Tile.Parent := FGrid;
      Tile.SetBounds((J Mod 3)*110,(J Div 3)*106,102,98);
      Tile.BevelOuter := bvNone;
      Tile.Color := clWhite;
      Tile.Tag := I;
      Tile.OnClick := @ThemeClick;
      Img := TImage.Create(Self);
      Img.Parent := Tile;
      Img.SetBounds(28,10,48,48);
      Img.Stretch := True;
      Img.Proportional := True;
      Img.Picture.LoadFromFile(Services.Cursors.ImagePath(I,0));
      Img.Tag := I;
      Img.OnClick := @ThemeClick;
      With L(Services.Cursors.Theme(I).Name,8,70,Tile) Do
        Begin
          Tag := I;
          OnClick := @ThemeClick;
        End;
      ScaleNew(Tile);
      Inc(J);
    End;
  Selection(FRole);
End;
Procedure TCursorPage.ThemeClick(Sender:TObject);

Var I: Integer;
Begin
  Services.Cursors.SelectTheme(TControl(Sender).Tag);
  For I:=0 To 16 Do
    FRoleImages[I].Picture.LoadFromFile(Services.Cursors.ImagePath(Services.Cursors.Selected,I));
  Selection(FRole);
  FPreview.Invalidate;
End;
Procedure TCursorPage.RoleClick(Sender:TObject);
Begin
  FRole.ItemIndex := TControl(Sender).Tag;
  Selection(FRole);
End;
destructor TCursorPage.Destroy;
Begin
  FPreview.Cursor := crDefault;
  Screen.Cursors[1001] := 0;
  If FPreviewHandle<>0 Then DestroyCursor(FPreviewHandle);
  inherited;
End;
Procedure TCursorPage.Selection(Sender:TObject);

Var X,Y: Integer;
  Old: HCURSOR;
Begin
  If FLoading Then Exit;
  FLoading := True;
  Try
    If Sender=FRole Then
      Begin
        Services.Cursors.GetHotspot(FRole.ItemIndex,X,Y);
        FX.Value := X;
        FY.Value := Y;
      End
    Else If (Sender=FX)Or(Sender=FY)Then Services.Cursors.SetHotspot(FRole.ItemIndex,FX.Value,FY.Value);
    Services.Cursors.Scale := FScale.Value;
    Services.Cursors.Animated:=FAnimated.Checked;
    Old := FPreviewHandle;
    FPreviewHandle := Services.Cursors.PreviewCursor(FRole.ItemIndex);
    Screen.Cursors[1001] := FPreviewHandle;
    FPreview.Cursor := 1001;
    If Old<>0 Then DestroyCursor(Old);
  Finally
    FLoading := False;
End;
FPreview.Invalidate;
End;
Procedure TCursorPage.PaintPreview(Sender:TObject);

Var P: TPortableNetworkGraphic;
  C: TCanvas;
  R: TRect;
  X,Y: Integer;
Begin
  C := FPreview.Canvas;
  C.Brush.Color := $f7f1ed;
  If FDark.Checked Then C.Brush.Color := $473225;
  C.FillRect(FPreview.ClientRect);
  P := TPortableNetworkGraphic.Create;
  Try
    P.LoadFromFile(Services.Cursors.ImagePath(Services.Cursors.Selected,FRole.ItemIndex));
    R := Types.Rect(MulDiv(42,FPreview.Width,158),MulDiv(15,FPreview.Height,110),MulDiv(110,FPreview.Width,158),MulDiv(83,FPreview.Height,110));
    C.StretchDraw(R,P);
    X := R.Left+Round(FX.Value*(R.Right-R.Left)/40);
    Y := R.Top+Round(FY.Value*(R.Bottom-R.Top)/40);
    C.Pen.Color := clRed;
    C.Line(X-4,Y,X+5,Y);
    C.Line(X,Y-4,X,Y+5);
  Finally
    P.Free;
End;
C.Font.Color := $a38a70;
C.TextOut(MulDiv(8,FPreview.Width,158),MulDiv(92,FPreview.Height,110),Services.Cursors.Theme(Services.Cursors.Selected).Name);
End;
Procedure TCursorPage.Restore(Sender:TObject);
Begin
  Services.Cursors.Restore;
  FEnabled.Checked := False;
End;
Procedure TCursorPage.Save;
Begin
  Services.Cursors.Scale := FScale.Value;
  Services.Cursors.Animated := FAnimated.Checked;
  If FEnabled.Checked Then Services.Cursors.Apply
  Else
    Begin
      Services.Cursors.Restore;
      Services.Cursors.Save;
    End;
End;
constructor TClockPage.Create(AOwner:TComponent);

Var I: Integer;
  S: string;
  P: TPanel;
Begin
  inherited;
  FLoading := True;
  FFilter := Combo(
             '已启用|全部样式|圆盘时钟|普通时钟|工作与收入|计时工具|世界时钟',0,0,
             558);
  FFilter.ItemIndex := 1;
  FFilter.OnChange := @Filter;
  FGrid := TScrollBox.Create(Self);
  FGrid.Parent := Self;
  FGrid.SetBounds(0,36,354,365);
  FGrid.BorderStyle := bsNone;
  FGrid.HorzScrollBar.Visible := False;
  FConfig := TScrollBox.Create(Self);
  FConfig.Parent := Self;
  FConfig.SetBounds(366,36,198,365);
  FConfig.BorderStyle := bsNone;
  FConfig.Color := clWhite;
  FConfig.HorzScrollBar.Visible := False;
  FInstances := Combo('',10,8,168,FConfig);
  FInstances.OnChange := @InstanceChanged;
  FPreview := TPaintBox.Create(Self);
  FPreview.Parent := FConfig;
  FPreview.SetBounds(10,46,168,112);
  FPreview.OnPaint := @PreviewPaint;
  FTimerButton := B('开始 / 暂停',10,164,104,@TimerAction,FConfig);
  FTimerReset := B('复位',120,164,58,@TimerAction,FConfig);
  FTimerReset.Tag := 1;
  FAdjust := B('调整位置',10,164,168,@Adjust,FConfig);
  FName := E('',10,204,168,FConfig);
  FName.TextHint := '实例名称';
  FEnabled := CB('桌面显示',10,240,FConfig);
  FLocked := CB('锁定位置',10,268,FConfig);
  FThrough := CB('鼠标穿透',10,296,FConfig);
  L('显示器',10,330,FConfig);
  S := '';
  For I:=0 To Screen.MonitorCount-1 Do
    Begin
      If I>0 Then S := S+'|';
      S := S+'显示器 '+IntToStr(I+1);
    End;
  FMonitor := Combo(S,10,352,168,FConfig);
  FPosition := Combo('自由拖动|左上角|右上角|左下角|右下角',10,388,168,FConfig);
  FTheme := Combo('样式默认|浅色|深色',10,424,168,FConfig);
  FFont := Combo('Segoe UI|Microsoft YaHei UI|Consolas|Arial',10,460,168,FConfig);
  L('不透明度 %',10,498,FConfig);
  FOpacity := N(100,20,100,108,494,70,FConfig);
  L('缩放 %',10,534,FConfig);
  FScale := N(100,60,200,108,530,70,FConfig);
  B('主题颜色',10,566,80,@ChooseColor,FConfig);
  B('指针颜色',98,566,80,@ChooseColor,FConfig).Tag:=1;
  FSeconds := CB('显示秒针 / 秒数',10,602,FConfig);
  FTicks := CB('显示刻度',10,630,FConfig);
  F24 := CB('24 小时制',10,658,FConfig);
  S := '';
  For I:=0 To High(ZoneNames) Do
    Begin
      If I>0 Then S := S+'|';
      S := S+ZoneNames[I];
    End;
  L('时区',10,694,FConfig);
  FZone := Combo(S,10,716,168,FConfig);
  FTimerPanel := TPanel.Create(Self);
  FTimerPanel.Parent := FConfig;
  FTimerPanel.SetBounds(0,754,185,76);
  FTimerPanel.BevelOuter := bvNone;
  FTimerPanel.Color := clWhite;
  L('倒计时 / 专注（分钟）',10,0,FTimerPanel);
  FDuration := N(25,1,10080,10,24,168,FTimerPanel);
  FWorld := TPanel.Create(Self);
  FWorld.Parent := FConfig;
  FWorld.SetBounds(0,842,185,200);
  FWorld.BevelOuter := bvNone;
  FWorld.Color := clWhite;
  L('城市数量',10,0,FWorld);
  FCityCount := N(2,2,4,108,0,70,FWorld);
  For I:=0 To 3 Do
    FCities[I] := Combo(S,10,36+I*36,168,FWorld);
  FWork := TPanel.Create(Self);
  FWork.Parent := FConfig;
  FWork.SetBounds(0,1050,185,638);
  FWork.BevelOuter := bvNone;
  FWork.Color := clWhite;
  L('开始 / 结束时间',10,0,FWork);
  FStart := E('09:00',10,24,78,FWork);
  FEnd := E('18:00',98,24,78,FWork);
  L('午休开始',10,60,FWork);
  FLunchAt := E('12:00',10,84,168,FWork);
  L('午休分钟',10,120,FWork);
  FLunch := N(60,0,1439,108,116,70,FWork);
  L('每日工资',10,160,FWork);
  FPay := E('0.00',10,184,168,FWork);
  FDays := TCheckGroup.Create(Self);
  FDays.Parent := FWork;
  FDays.SetBounds(10,220,168,100);
  FDays.Caption := '工作日';
  FDays.Columns := 3;
  FDays.Items.Delimiter := '|';
  FDays.Items.StrictDelimiter := True;
  FDays.Items.DelimitedText := '周一|周二|周三|周四|周五|周六|周日';
  L('开始标签 / 结束标签',10,332,FWork);
  FStartLabel := E('',10,356,78,FWork);
  FEndLabel := E('',98,356,78,FWork);
  L('收入标签',10,396,FWork);
  FIncome := E('',10,420,168,FWork);
  L('金额前缀',10,460,FWork);
  FCurrency := E('',10,484,168,FWork);
  L('标题',10,524,FWork);
  FTitle := E('',10,548,168,FWork);
  FAddButton:=B('增加同款实例',10,1710,168,@Duplicate,FConfig);
  FRemoveButton:=B('删除当前实例',10,1748,168,@Remove,FConfig);
  If Services.Clocks.Collection.Count=0 Then Services.Clocks.Collection.Add(0);
  FSelected := Nil;
  PopulateInstances;
  FLoading := False;
  BuildGrid;
  Fill;
  FUpdate := TTimer.Create(Self);
  FUpdate.Interval := 200;
  FUpdate.OnTimer := @Tick;
End;
Procedure TClockPage.PopulateInstances;

Var I: Integer;
  M: TClockInstance;
  S: string;
Begin
  FInstances.Items.Clear;
  For I:=0 To Services.Clocks.Collection.Count-1 Do
    Begin
      M := Services.Clocks.Collection.Item(I);
      S := M.Name;
      If S=''Then S := Services.Clocks.Collection.Template(M.TemplateIndex).Name;
      FInstances.Items.AddObject(S+' · '+Copy(M.ID,1,4),M);
    End;
  If (FSelected=Nil)And(FInstances.Items.Count>0)Then FSelected := TClockInstance(FInstances.Items.Objects[0])
  ;
  FInstances.ItemIndex := FInstances.Items.IndexOfObject(FSelected);
End;
Procedure TClockPage.BuildGrid;

Var I,J,Category: Integer;
  P: TPaintBox;
  Check: TCheckBox;
  M: TClockInstance;
Begin
  While FGrid.ControlCount>0 Do
    FGrid.Controls[0].Free;
  J := 0;
  For I:=0 To 35 Do
    Begin
      M := Services.Clocks.Collection.FirstOf(I);
      Category := 3;
      If I>=24 Then Category := 2
      Else If I In[8..13]Then Category := 4
      Else If I In[14..19]Then Category := 5
      Else If I In[20..23]Then Category := 6;
      If (FFilter.ItemIndex=0)And((M=Nil)Or Not M.Enabled)Then Continue;
      If (FFilter.ItemIndex>=2)And(FFilter.ItemIndex<>Category)Then Continue;
      P := TPaintBox.Create(Self);
      P.Parent := FGrid;
      P.SetBounds((J Mod 3)*110,(J Div 3)*112,102,78);
      P.Tag := I;
      P.OnPaint := @TilePaint;
      P.OnMouseDown := Nil;
      P.OnClick := @TileClick;
      Check := CB(Services.Clocks.Collection.Template(I).Name,(J Mod 3)*110,(J Div 3)*112+80,FGrid);
      Check.Width := 104;
      Check.Font.Size := 8;
      Check.Tag := I;
      Check.Checked := (M<>Nil)And M.Enabled;
      Check.OnChange := @ToggleTile;
      ScaleNew(P);
      ScaleNew(Check);
      Inc(J);
    End;
End;
Procedure TClockPage.TilePaint(Sender:TObject);

Var P: TPaintBox;
  M: TClockInstance;
  Temp: Boolean;
Begin
  P := TPaintBox(Sender);
  M := Services.Clocks.Collection.FirstOf(P.Tag);
  Temp := M=Nil;
  If Temp Then M := TClockInstance.Create(P.Tag);
  Try
    RenderWidget(P.Canvas,P.ClientRect,M,Services.Clocks.Collection.Template(P.Tag),UTCNow);
  Finally
    If Temp Then M.Free;
End;
End;
Procedure TClockPage.TileClick(Sender:TObject);

Var M: TClockInstance;
Begin
  M := Services.Clocks.Collection.FirstOf(TControl(Sender).Tag);
  If M=Nil Then M := Services.Clocks.Collection.Add(TControl(Sender).Tag);
  SelectInstance(M);
End;
Procedure TClockPage.ToggleTile(Sender:TObject);

Var M: TClockInstance;
  C: TCheckBox;
  I:Integer;
Begin
  C := TCheckBox(Sender);
  M := Services.Clocks.Collection.FirstOf(C.Tag);
  If M=Nil Then M := Services.Clocks.Collection.Add(C.Tag);
  M.Enabled := C.Checked;
  if not C.Checked then for I:=0 to Services.Clocks.Collection.Count-1 do if Services.Clocks.Collection.Item(I).TemplateIndex=C.Tag then Services.Clocks.Collection.Item(I).Enabled:=False;
  Services.Clocks.Save;
  Services.Clocks.Refresh;
  SelectInstance(M);
End;
Procedure TClockPage.Filter(Sender:TObject);
Begin
  BuildGrid;
End;
Procedure TClockPage.SelectInstance(C:TClockInstance);
Begin
  FSelected := C;
  PopulateInstances;
  Fill;
End;
Procedure TClockPage.InstanceChanged(Sender:TObject);
Begin
  If FLoading Then Exit;
  If FInstances.ItemIndex>=0 Then FSelected := TClockInstance(FInstances.Items.Objects[FInstances.ItemIndex]);
  Fill;
End;
Procedure TClockPage.Fill;

Var I,K,Y: Integer;
  M: TClockInstance;
  F: TCustomForm;
Function D(V:Integer): Integer;
Begin
  F := GetParentForm(Self);
  If F=Nil Then Result := V
  Else Result := MulDiv(V,F.PixelsPerInch,96);
End;
Procedure SetZone(C:TComboBox;Const Key:String);

Var J: Integer;
Begin
  C.ItemIndex := 0;
  For J:=0 To High(ZoneKeys) Do
    If Key=ZoneKeys[J]Then C.ItemIndex := J;
End;
Begin
  FConfig.VertScrollBar.Position := 0;
  FLoading := True;
  M := FSelected;
  FConfig.Enabled := M<>Nil;
  If M=Nil Then
    Begin
      FLoading := False;
      Exit;
    End;
  Try
    FName.Text := M.Name;
    FEnabled.Checked := M.Enabled;
    FLocked.Checked := M.Locked;
    FThrough.Checked := M.ClickThrough;
    FSeconds.Checked := M.Seconds;
    FTicks.Checked := M.Ticks;
    F24.Checked := M.Format24;
    FMonitor.ItemIndex := Min(M.Monitor,FMonitor.Items.Count-1);
    FPosition.ItemIndex := 0;
    FTheme.ItemIndex := M.Theme;
    FFont.ItemIndex := Max(0,FFont.Items.IndexOf(M.Font));
    FOpacity.Value := M.Opacity;
    FScale.Value := M.Scale;
    FAccent := M.Accent;
    FHandColor:=M.HandColor;
    SetZone(FZone,M.Zone);
    FDuration.Value := M.DurationMS Div 60000;
    FCityCount.Value := M.CityCount;
    For I:=0 To 3 Do
      SetZone(FCities[I],M.Zones[I]);
    FStart.Text := MinuteText(M.Schedule.StartMinute);
    FEnd.Text := MinuteText(M.Schedule.EndMinute);
    FLunchAt.Text := MinuteText((M.Schedule.StartMinute+M.Schedule.MorningMinutes)Mod 1440);
    FLunch.Value := (M.Schedule.EndMinute-M.Schedule.StartMinute+1440)Mod 1440-M.Schedule.MorningMinutes-M.
                    Schedule.AfternoonMinutes;
    FPay.Text := MoneyText(M.Schedule.DailyPayCents);
    For I:=0 To 6 Do
      FDays.Checked[I] := (M.Schedule.WorkDaysMask And(1 shl I))<>0;
    FStartLabel.Text := M.StartLabel;
    FEndLabel.Text := M.EndLabel;
    FIncome.Text := M.IncomeLabel;
    FCurrency.Text := M.Currency;
    FTitle.Text := M.Title;
    FWork.Visible := M.TemplateIndex In[8..13];
    FWorld.Visible := M.TemplateIndex In[20..23];
    FTimerPanel.Visible := M.TemplateIndex In[17..19];
    FTimerButton.Visible := M.TemplateIndex In[14..19];
    FTimerReset.Visible := FTimerButton.Visible;
    FAdjust.Visible := True;
    Y := 754;
    If FTimerButton.Visible Then begin FAdjust.Top:=D(Y);Inc(Y,36);end else FAdjust.Top:=D(164);
    If FTimerPanel.Visible Then
      Begin
        FTimerPanel.Top := D(Y);
        Inc(Y,76);
      End;
    If FWorld.Visible Then
      Begin
        FWorld.Top := D(Y);
        Inc(Y,200);
      End;
    If FWork.Visible Then
      Begin
        FWork.Top := D(Y);
        Inc(Y,600);
      End;
    FAddButton.Top:=D(Y);
    FRemoveButton.Top:=D(Y+36);
    FConfig.VertScrollBar.Range := D(Y+80);
  Finally
    FLoading := False;
End;
FPreview.Invalidate;
End;
Function ParseMinute(Const S:String): Integer;

Var H,M: Integer;
  P: Integer;
Begin
  P := Pos(':',S);
  If (P=0)Or Not TryStrToInt(Copy(S,1,P-1),H)Or Not TryStrToInt(Copy(S,P+1,MaxInt),M)Or(H<0)Or(H>23)Or(M<0)Or(
     M>59)Then raise Exception.Create('时间格式应为 09:00');
  Result := H*60+M;
End;
Procedure TClockPage.ReadControls(Target:TClockInstance);

Var M: TClockInstance;
  I,Span: Integer;
  Pay: Double;
  S: TWorkSchedule;
  Err: string;
Begin
  If FLoading Or(FSelected=Nil)Then Exit;
  M := Target;
  If M=Nil Then M := FSelected;
  S := M.Schedule;
  If M.TemplateIndex In[8..13]Then
    Begin
      S.StartMinute := ParseMinute(FStart.Text);
      S.EndMinute := ParseMinute(FEnd.Text);
      Span := (S.EndMinute-S.StartMinute+1440)Mod 1440;
      S.MorningMinutes := (ParseMinute(FLunchAt.Text)-S.StartMinute+1440)Mod 1440;
      S.AfternoonMinutes := Span-S.MorningMinutes-FLunch.Value;
      S.WorkDaysMask := 0;
      For I:=0 To 6 Do
        If FDays.Checked[I]Then S.WorkDaysMask := S.WorkDaysMask Or(1 shl I);
      If Not TryStrToFloat(FPay.Text,Pay)Then raise Exception.Create('请输入有效的每日工资');
      S.DailyPayCents := Round(Pay*100);
      If Not ValidateSchedule(S,Err)Then raise Exception.Create(Err);
    End;
  M.Schedule := S;
  M.Name := FName.Text;
  M.Enabled := FEnabled.Checked;
  M.Locked := FLocked.Checked;
  M.ClickThrough := FThrough.Checked;
  M.Seconds := FSeconds.Checked;
  M.Ticks := FTicks.Checked;
  M.Format24 := F24.Checked;
  M.Theme := FTheme.ItemIndex;
  M.Font := FFont.Text;
  M.Opacity := FOpacity.Value;
  M.Scale := FScale.Value;
  M.Accent := FAccent;
  M.HandColor:=FHandColor;
  M.Zone := ZoneKeys[FZone.ItemIndex];
  M.CityCount := FCityCount.Value;
  For I:=0 To 3 Do
    M.Zones[I] := ZoneKeys[FCities[I].ItemIndex];
  M.DurationMS := Int64(FDuration.Value)*60000;
  M.StartLabel := FStartLabel.Text;
  M.EndLabel := FEndLabel.Text;
  M.IncomeLabel := FIncome.Text;
  M.Currency := FCurrency.Text;
  M.Title := FTitle.Text;
  If (M.Monitor<>FMonitor.ItemIndex)Or(FPosition.ItemIndex>0)Then Services.Clocks.MoveToMonitor(M,FMonitor.
                                                                                                ItemIndex,
                                                                                                FPosition.
                                                                                                ItemIndex-1);
End;
Procedure TClockPage.Save;
Begin
  ReadControls;
  Services.Clocks.Save;
  Services.Clocks.Refresh;
  BuildGrid;
  PopulateInstances;
End;
Procedure TClockPage.PreviewPaint(Sender:TObject);

Var Draft: TClockInstance;
  O: TJSONObject;
Begin
  If FSelected=Nil Then Exit;
  Draft := TClockInstance.Create(FSelected.TemplateIndex);
  O := FSelected.JSON;
  Try
    Draft.Load(O);
    Try
      ReadControls(Draft);
    Except
      on Exception Do ;
End;
RenderWidget(FPreview.Canvas,FPreview.ClientRect,Draft,Services.Clocks.Collection.Template(Draft.TemplateIndex
),UTCNow);
Finally
  O.Free;
  Draft.Free;
End;
End;
Procedure TClockPage.Duplicate(Sender:TObject);

Var M: TClockInstance;
  O: fpjson.TJSONObject;
  ID: string;
Begin
  If FSelected=Nil Then Exit;
  ReadControls;
  M := Services.Clocks.Collection.Add(FSelected.TemplateIndex);
  ID := M.ID;
  O := FSelected.JSON;
  Try
    M.Load(O);
    M.ID := ID;
    M.X := M.X+30;
    M.Y := M.Y+30;
    M.Enabled := True;
    M.Name := FSelected.Name+' 副本';
  Finally
    O.Free;
End;
SelectInstance(M);
Services.Clocks.Save;
Services.Clocks.Refresh;
BuildGrid;
End;
Procedure TClockPage.Remove(Sender:TObject);

Var M: TClockInstance;
Begin
  M := FSelected;
  If M=Nil Then Exit;
  FSelected := Nil;
  Services.Clocks.Collection.Remove(M);
  Services.Clocks.Refresh;
  Services.Clocks.Save;
  PopulateInstances;
  Fill;
  BuildGrid;
End;
Procedure TClockPage.Changed(Sender:TObject);
Begin
  If Not FLoading Then FPreview.Invalidate;
End;
Procedure TClockPage.ChooseColor(Sender:TObject);

Var D: TColorDialog;HandValue:Integer;
Begin
  D := TColorDialog.Create(Self);
  Try
    D.Color := FAccent;
    if(TControl(Sender).Tag=1)and TryStrToInt(FHandColor,HandValue)then D.Color:=HandValue;
    If D.Execute Then if TControl(Sender).Tag=1 then FHandColor:=IntToStr(D.Color)else FAccent := D.Color;
  Finally
    D.Free;
End;
End;
Procedure TClockPage.TimerAction(Sender:TObject);
Begin
  If FSelected=Nil Then Exit;
  ReadControls;
  If TControl(Sender).Tag=1 Then FSelected.ResetTimer
  Else FSelected.ToggleTimer;
  Services.Clocks.Save;
End;
Procedure TClockPage.Adjust(Sender:TObject);
Begin
  ReadControls;
  Services.Clocks.Adjust(FSelected);
  GetParentForm(Self).Hide;
End;
Procedure TClockPage.Tick(Sender:TObject);
Begin
  If Visible Then
    Begin
      FPreview.Invalidate;
      FGrid.Invalidate;
    End;
End;
End.
