
Unit SettingsDialog;
{$mode objfpc}{$H+}{$codepage utf8}

Interface

Uses Classes,SysUtils,Math,Types,Windows,Forms,Controls,Graphics,StdCtrls,ComCtrls,ExtCtrls,Spin,Dialogs,
ShellAPI,LCLType,
AppConfig,ToolsConfig,RecordingListForm,RecordingLibrary,V16Pages,DesktopServices,WidgetModel;

Type
  TClockSettingsForm = Class(TForm)
    Private
      FValue: TClockConfig;
      FTools: TDesktopToolsConfig;
      FNavigation: TListBox;
      FPages: TPageControl;
      FMediaPage: TTabSheet;
      FMedia: TRecordingListForm;
      FTitle,FError: TLabel;
      FSave,FCancel: TButton;
      FShotKey,FRecordKey,FLiveKey,FShotDir,FRecordDir: TEdit;
      FAllShotKey,FAllRecordKey,FAllLiveKey: TEdit;
      FSync: Boolean;
      FRecordFPS,FLiveFPS,FLivePort,FLiveQuality,FLiveMaxViewers: TSpinEdit;
      FRecordCursor,FHistory: TCheckBox;
      FShare: TSharePage;
      FCursors: TCursorPage;
      FClocks: TClockPage;
      FOnApply,FOnAdjust,FOnCancel,FOnPageChanged: TNotifyEvent;
      Function LabelAt(P:TWinControl;Const S:String;X,Y:Integer): TLabel;
      Function EditAt(P:TWinControl;Const S:String;X,Y,W:Integer): TEdit;
      Function SpinAt(P:TWinControl;V,Min,Max,X,Y:Integer): TSpinEdit;
      Function ButtonAt(P:TWinControl;Const S:String;X,Y,W:Integer;Handler:TNotifyEvent;ATag:Integer=0):
                                                                                                       TButton
      ;
      Procedure NavigationChanged(Sender:TObject;User:Boolean);
      Procedure DrawNavigation(Control:TWinControl;Index:Integer;R:TRect;State:TOwnerDrawState);
      Procedure Accept(Sender:TObject);
      Procedure Cancel(Sender:TObject);
      Procedure HotkeyChanged(Sender:TObject);
      Procedure Browse(Sender:TObject);
      Procedure Install(Sender:TObject);
      Procedure OpenLink(Sender:TObject);
      Procedure MoveTitle(Sender:TObject;Button:TMouseButton;Shift:TShiftState;X,Y:Integer);
      Procedure Minimize(Sender:TObject);
    Public
      constructor CreateSettings(AOwner:TComponent;Const Config:TClockConfig);
      Function Value: TClockConfig;
      Function ToolsValue: TDesktopToolsConfig;
      Function MediaList: TRecordingListForm;
      Function IsFileView: Boolean;
      Procedure ShowFiles(Kind:TMediaKind;Const Folder,Excluded,SelectedPath:String);
      Procedure SelectSettings;
      Procedure SelectClock(C:TClockInstance=Nil);
      Procedure SelectToolPage(Index:Integer);
      property OnApply: TNotifyEvent read FOnApply write FOnApply;
      property OnAdjust: TNotifyEvent read FOnAdjust write FOnAdjust;
      property OnCancel: TNotifyEvent read FOnCancel write FOnCancel;
      property OnPageChanged: TNotifyEvent read FOnPageChanged write FOnPageChanged;
  End;

Implementation

Uses CaptureIcons;
Function TClockSettingsForm.LabelAt(P:TWinControl;Const S:String;X,Y:Integer): TLabel;
Begin
  Result := TLabel.Create(Self);
  Result.Parent := P;
  Result.Caption := S;
  Result.SetBounds(X,Y,300,20);
  Result.Font.Color := $6f5b48;
End;
Function TClockSettingsForm.EditAt(P:TWinControl;Const S:String;X,Y,W:Integer): TEdit;
Begin
  Result := TEdit.Create(Self);
  Result.Parent := P;
  Result.Text := S;
  Result.SetBounds(X,Y,W,26);
End;
Function TClockSettingsForm.SpinAt(P:TWinControl;V,Min,Max,X,Y:Integer): TSpinEdit;
Begin
  Result := TSpinEdit.Create(Self);
  Result.Parent := P;
  Result.SetBounds(X,Y,130,26);
  Result.MinValue := Min;
  Result.MaxValue := Max;
  Result.Value := V;
End;
Function TClockSettingsForm.ButtonAt(P:TWinControl;Const S:String;X,Y,W:Integer;Handler:TNotifyEvent;ATag:
                                     Integer): TButton;
Begin
  Result := TButton.Create(Self);
  Result.Parent := P;
  Result.Caption := S;
  Result.SetBounds(X,Y,W,28);
  Result.Tag := ATag;
  Result.OnClick := Handler;
End;
constructor TClockSettingsForm.CreateSettings(AOwner:TComponent;Const Config:TClockConfig);

Const Navs: array[0..9] Of string = ('录像列表','截屏列表','截屏设置','录屏设置',
                                     '桌面直播','文件共享','鼠标样式','桌面时钟','快捷键',
                                     '帮助与关于');

Var Side,Titlebar: TPanel;
  Shot,Rec,Live,Share,Cur,Clock,Keys,About: TTabSheet;
  I: Integer;
  Fixed: TListView;
  Item: TListItem;
  Col: TListColumn;
Function Page(Const S:String): TTabSheet;
Begin
  Result := TTabSheet.Create(Self);
  Result.PageControl := FPages;
  Result.Caption := S;
  Result.Color := $f8f6f3;
End;
Procedure Key(Const K,S:String);
Begin
  Item := Fixed.Items.Add;
  Item.Caption := K;
  Item.SubItems.Add(S);
End;
Begin
  inherited CreateNew(AOwner);
  FValue := Config;
  FTools := LoadToolsConfig;
  Caption := '桌面工具';
  BorderStyle := bsNone;
  ShowInTaskbar := stAlways;
  Position := poScreenCenter;
  Font.Name := 'Microsoft YaHei UI';
  Font.Size := 9;
  Font.Color := $4b3726;
  Color := $f8f6f3;
  ClientWidth := 720;
  ClientHeight := 540;
  DoubleBuffered := True;
  Titlebar := TPanel.Create(Self);
  Titlebar.Parent := Self;
  Titlebar.SetBounds(0,0,720,30);
  Titlebar.BevelOuter := bvNone;
  Titlebar.Color := $f4f0eb;
  Titlebar.OnMouseDown := @MoveTitle;
  With LabelAt(Titlebar,'桌面工具',12,6) Do
    OnMouseDown := @MoveTitle;
  ButtonAt(Titlebar,'—',646,1,36,@Minimize);
  ButtonAt(Titlebar,'×',684,1,35,@Cancel);
  Side := TPanel.Create(Self);
  Side.Parent := Self;
  Side.SetBounds(0,30,126,510);
  Side.BevelOuter := bvNone;
  Side.Color := $f0ede8;
  With LabelAt(Side,'桌面工具',12,16) Do
    Begin
      Font.Size := 11;
      Font.Style := [fsBold];
    End;
  FNavigation := TListBox.Create(Self);
  FNavigation.Parent := Side;
  FNavigation.SetBounds(5,58,116,365);
  FNavigation.BorderStyle := bsNone;
  FNavigation.Color := Side.Color;
  FNavigation.Style := lbOwnerDrawFixed;
  FNavigation.ItemHeight := 34;
  FNavigation.OnDrawItem := @DrawNavigation;
  FNavigation.OnSelectionChange := @NavigationChanged;
  For I:=0 To 9 Do
    FNavigation.Items.Add(Navs[I]);
  With LabelAt(Side,'ohnobug',12,476) Do
    Font.Color := $a38a70;
  FTitle := LabelAt(Self,'录像列表',138,43);
  FTitle.Font.Size := 15;
  FTitle.Font.Style := [fsBold];
  FPages := TPageControl.Create(Self);
  FPages.Parent := Self;
  FPages.SetBounds(136,82,574,410);
  FPages.ShowTabs := False;
  FPages.Style := tsFlatButtons;
  FMediaPage := Page('文件');
  Shot := Page('截屏');
  Rec := Page('录屏');
  Live := Page('直播');
  Share := Page('共享');
  Cur := Page('鼠标');
  Clock := Page('时钟');
  Keys := Page('快捷键');
  About := Page('关于');
  LabelAt(Shot,'快捷键',12,12);
  FShotKey := EditAt(Shot,FTools.ScreenshotKey,12,36,190);
  LabelAt(Shot,'保存目录',12,88);
  FShotDir := EditAt(Shot,FTools.ScreenshotDir,12,112,450);
  ButtonAt(Shot,'浏览',470,111,76,@Browse);
  FHistory := TCheckBox.Create(Self);
  FHistory.Parent := Shot;
  FHistory.Caption := '自动保存截图到列表';
  FHistory.SetBounds(12,172,300,26);
  FHistory.Checked := FTools.SaveScreenshotHistory;
  LabelAt(Shot,'文字识别组件',12,246);
  If OcrComponentsReady Then LabelAt(Shot,'已就绪',160,246)
  Else LabelAt(Shot,'未安装',160,246);
  ButtonAt(Shot,'安装 / 修复',12,278,120,@Install);
  LabelAt(Rec,'快捷键',12,12);
  FRecordKey := EditAt(Rec,FTools.RecordKey,12,36,190);
  LabelAt(Rec,'保存目录',12,88);
  FRecordDir := EditAt(Rec,FTools.RecordDir,12,112,450);
  ButtonAt(Rec,'浏览',470,111,76,@Browse,1);
  LabelAt(Rec,'帧率',12,174);
  FRecordFPS := SpinAt(Rec,FTools.RecordFPS,1,60,12,198);
  FRecordCursor := TCheckBox.Create(Self);
  FRecordCursor.Parent := Rec;
  FRecordCursor.Caption := '录制鼠标光标';
  FRecordCursor.SetBounds(250,200,220,26);
  FRecordCursor.Checked := FTools.RecordCursor;
  ButtonAt(Rec,'安装 / 修复',12,278,120,@Install,1);
  LabelAt(Live,'快捷键',12,12);
  FLiveKey := EditAt(Live,FTools.LiveKey,12,36,190);
  LabelAt(Live,'端口',12,96);
  FLivePort := SpinAt(Live,FTools.LivePort,1024,65535,12,120);
  LabelAt(Live,'观看人数上限',294,96);
  FLiveMaxViewers := SpinAt(Live,FTools.LiveMaxViewers,1,100,294,120);
  LabelAt(Live,'帧率',12,180);
  FLiveFPS := SpinAt(Live,FTools.LiveFPS,1,30,12,204);
  LabelAt(Live,'画质',294,180);
  FLiveQuality := SpinAt(Live,FTools.LiveQuality,30,95,294,204);
  ButtonAt(Live,'安装 / 修复',12,278,120,@Install,2);
  FShare := TSharePage.Create(Self);
  FShare.Parent := Share;
  FShare.Align := alClient;
  FCursors := TCursorPage.Create(Self);
  FCursors.Parent := Cur;
  FCursors.Align := alClient;
  FClocks := TClockPage.Create(Self);
  FClocks.Parent := Clock;
  FClocks.Align := alClient;
  LabelAt(Keys,'截屏',12,20);
  FAllShotKey := EditAt(Keys,FTools.ScreenshotKey,294,16,252);
  LabelAt(Keys,'录屏 / 暂停 / 继续',12,70);
  FAllRecordKey := EditAt(Keys,FTools.RecordKey,294,66,252);
  LabelAt(Keys,'桌面直播',12,120);
  FAllLiveKey := EditAt(Keys,FTools.LiveKey,294,116,252);
  Fixed := TListView.Create(Self);
  Fixed.Parent := Keys;
  Fixed.SetBounds(12,178,534,214);
  Fixed.ViewStyle := vsReport;
  Fixed.ReadOnly := True;
  Col := Fixed.Columns.Add;
  Col.Caption := '按键';
  Col.Width := 184;
  Col := Fixed.Columns.Add;
  Col.Caption := '操作';
  Col.Width := 310;
  Key('Ctrl+C / 双击','复制截图');
  Key('Ctrl+S','保存截图');
  Key('Ctrl+Z / Ctrl+Y','撤销 / 重做');
  Key('Alt','像素放大镜');
  Key('Alt+Shift / Alt+C','切换颜色格式 / 复制颜色');
  Key('双击时钟','开始 / 暂停计时工具');
  Key('Ctrl+Alt+D','录像框：绘图');
  Key('Ctrl+Alt+H','录像框：显示 / 隐藏工具条');
  Key('Ctrl+Shift+F / Ctrl+F','录像框：重新选择区域');
  Key('Ctrl+U','录像框：自定义尺寸');
  Key('Ctrl+Enter','录像框：全屏');
  Key('Ctrl+1 … Ctrl+9','录像框：尺寸预设');
  Key('方向键 / Shift+方向键','录像框：微调位置 / 尺寸');
  Key('Esc','关闭选择；录屏时停止');
  FShotKey.OnChange := @HotkeyChanged;
  FRecordKey.OnChange := @HotkeyChanged;
  FLiveKey.OnChange := @HotkeyChanged;
  FAllShotKey.OnChange := @HotkeyChanged;
  FAllRecordKey.OnChange := @HotkeyChanged;
  FAllLiveKey.OnChange := @HotkeyChanged;
  With LabelAt(About,'桌面工具',12,16) Do
    Begin
      Font.Size := 20;
      Font.Style := [fsBold];
    End;
  LabelAt(About,'作者  ohnobug',12,70);
  With LabelAt(About,'https://github.com/ohnobug/OffWorkCountdown',12,104) Do
    Begin
      Font.Color := $e97539;
      Cursor := crHandPoint;
      OnClick := @OpenLink;
    End;
  LabelAt(About,'MIT 开源协议',12,138);
  LabelAt(About,'F1 框选截图，双击图片复制，按需提取文本。',12,196);
  LabelAt(About,'F2 框选录屏；F3 选择区域后点击开始直播。',12,230);
  LabelAt(About,'文件共享：选择文件夹，启动后把地址发给对方。',12,264);
  LabelAt(About,'时钟：勾选显示，选择卡片配置，可增加同款实例。',12,298);
  LabelAt(About,'鼠标：选择样式，保存应用；退出自动恢复原方案。',12,332);
  ButtonAt(About,'使用说明',12,370,100,@OpenLink,1);
  ButtonAt(About,'反馈问题',126,370,100,@OpenLink,2);
  FError := LabelAt(Self,'',138,506);
  FError.AutoSize := False;
  FError.Width := 350;
  FCancel := ButtonAt(Self,'取消',530,502,78,@Cancel);
  FSave := ButtonAt(Self,'保存',620,502,90,@Accept);
  FSave.Default := True;
  FCancel.Cancel := True;
  FNavigation.ItemIndex := 0;
  NavigationChanged(Nil,False);
  AutoAdjustLayout(lapAutoAdjustForDPI,96,Screen.PixelsPerInch,1,1);
End;
Procedure TClockSettingsForm.NavigationChanged(Sender:TObject;User:Boolean);
Begin
  If FNavigation.ItemIndex<0 Then Exit;
  If IsFileView Then
    Begin
      FPages.ActivePage := FMediaPage;
      MediaList.SelectKind(TMediaKind(1-FNavigation.ItemIndex));
      MediaList.Reload(FTools.RecordDir,'','');
    End
  Else FPages.ActivePageIndex := FNavigation.ItemIndex-1;
  FTitle.Caption := FNavigation.Items[FNavigation.ItemIndex];
  If FSave<>Nil Then
    Begin
      FSave.Visible := Not IsFileView And(FNavigation.ItemIndex<>9);
      FCancel.Visible := FSave.Visible;
      FError.Visible := FSave.Visible;
    End;
  If Assigned(FOnPageChanged)Then FOnPageChanged(Self);
End;
Procedure TClockSettingsForm.DrawNavigation(Control:TWinControl;Index:Integer;R:TRect;State:TOwnerDrawState);

Var C: TCanvas;
  Ink,Back: TColor;
  Y,S: Integer;
Begin
  C := FNavigation.Canvas;
  Back := FNavigation.Color;
  Ink := $6f5b48;
  If LCLType.odSelected In State Then
    Begin
      Back := $fce9df;
      Ink := $e97539;
    End;
  C.Brush.Color := Back;
  C.Pen.Style := psClear;
  C.RoundRect(R.Left+1,R.Top+2,R.Right-1,R.Bottom-2,8,8);
  C.Pen.Style := psSolid;
  S := Scale96ToForm(16);
  Y := R.Top+(R.Bottom-R.Top-S)Div 2;
  DrawCaptureIcon(C,Types.Rect(R.Left+7,Y,R.Left+7+S,Y+S),12+(Index Mod 5),Ink,Back);
  C.Font.Assign(Font);
  C.Font.Color := Ink;
  C.TextOut(R.Left+Scale96ToForm(30),R.Top+(R.Bottom-R.Top-C.TextHeight('字'))div 2,FNavigation.Items[Index])
  ;
End;
Procedure TClockSettingsForm.Accept(Sender:TObject);

Var C: TDesktopToolsConfig;
  Err: string;
Begin
  Try
    C := ToolsValue;
    If Not ValidateToolsConfig(C,Err)Then raise Exception.Create(Err);
    Case FNavigation.ItemIndex Of
      5: FShare.Save;
      6: FCursors.Save;
      7: FClocks.Save;
    End;
    FTools := C;
    If Assigned(FOnApply)Then FOnApply(Self)
    Else SaveToolsConfig(C);
    FError.Caption := '已保存';
  Except
    on E: Exception Do
          Begin
            FError.Caption := E.Message;
            MessageDlg(E.Message,mtError,[mbOK],0);
          End;
End;
End;
Procedure TClockSettingsForm.Cancel(Sender:TObject);
Begin
  If Assigned(FOnCancel)Then FOnCancel(Self)
  Else Close;
End;
Procedure TClockSettingsForm.HotkeyChanged(Sender:TObject);
Begin
  If FSync Then Exit;
  FSync := True;
  Try
    If Sender=FAllShotKey Then FShotKey.Text := FAllShotKey.Text
    Else If Sender=FShotKey Then FAllShotKey.Text := FShotKey.Text;
    If Sender=FAllRecordKey Then FRecordKey.Text := FAllRecordKey.Text
    Else If Sender=FRecordKey Then FAllRecordKey.Text := FRecordKey.Text;
    If Sender=FAllLiveKey Then FLiveKey.Text := FAllLiveKey.Text
    Else If Sender=FLiveKey Then FAllLiveKey.Text := FLiveKey.Text;
  Finally
    FSync := False;
End;
End;
Function TClockSettingsForm.Value: TClockConfig;
Begin
  Result := FValue;
End;
Function TClockSettingsForm.ToolsValue: TDesktopToolsConfig;
Begin
  Result := FTools;
  Result.ScreenshotKey := Trim(FShotKey.Text);
  Result.RecordKey := Trim(FRecordKey.Text);
  Result.LiveKey := Trim(FLiveKey.Text);
  Result.ScreenshotDir := Trim(FShotDir.Text);
  Result.RecordDir := Trim(FRecordDir.Text);
  Result.RecordFPS := FRecordFPS.Value;
  Result.RecordCursor := FRecordCursor.Checked;
  Result.SaveScreenshotHistory := FHistory.Checked;
  Result.LivePort := FLivePort.Value;
  Result.LiveFPS := FLiveFPS.Value;
  Result.LiveQuality := FLiveQuality.Value;
  Result.LiveMaxViewers := FLiveMaxViewers.Value;
End;
Function TClockSettingsForm.MediaList: TRecordingListForm;
Begin
  If FMedia=Nil Then
    Begin
      FMedia := TRecordingListForm.CreateList(Self);
      FMedia.EmbedIn(FMediaPage);
    End;
  Result := FMedia;
End;
Function TClockSettingsForm.IsFileView: Boolean;
Begin
  Result := FNavigation.ItemIndex In[0,1];
End;
Procedure TClockSettingsForm.ShowFiles(Kind:TMediaKind;Const Folder,Excluded,SelectedPath:String);
Begin
  FNavigation.ItemIndex := 1-Ord(Kind);
  NavigationChanged(Nil,False);
  MediaList.Reload(Folder,Excluded,SelectedPath);
End;
Procedure TClockSettingsForm.SelectSettings;
Begin
  FNavigation.ItemIndex := 2;
  NavigationChanged(Nil,False);
End;
Procedure TClockSettingsForm.SelectToolPage(Index:Integer);
Begin
  FNavigation.ItemIndex := EnsureRange(Index,0,9);
  NavigationChanged(Nil,False);
End;
Procedure TClockSettingsForm.SelectClock(C:TClockInstance);
Begin
  FNavigation.ItemIndex := 7;
  NavigationChanged(Nil,False);
  If C<>Nil Then FClocks.SelectInstance(C);
End;
Procedure TClockSettingsForm.Browse(Sender:TObject);

Var P: string;
Begin
  If TControl(Sender).Tag=0 Then P := FShotDir.Text
  Else P := FRecordDir.Text;
  If SelectDirectory('保存目录','',P)Then If TControl(Sender).Tag=0 Then FShotDir.Text := P
  Else FRecordDir.Text := P;
End;
Procedure TClockSettingsForm.Install(Sender:TObject);

Var Arg: UnicodeString;
Begin
  Case TComponent(Sender).Tag Of
    1: Arg := 'Recording';
    2: Arg := 'Live';
    Else Arg := 'OCR';
  End;
  ShellExecuteW(Handle,'open',PWideChar(UTF8Decode(ToolsRoot+'\Install-Components.cmd')),PWideChar(Arg),
  PWideChar(UTF8Decode(ToolsRoot)),SW_SHOWNORMAL);
End;
Procedure TClockSettingsForm.OpenLink(Sender:TObject);

Var S: string;
Begin
  S := 'https://github.com/ohnobug/OffWorkCountdown';
  If TComponent(Sender).Tag=1 Then S := ToolsRoot+'\Start-Here.html'
  Else If TComponent(Sender).Tag=2 Then S := S+'/issues';
  ShellExecuteW(Handle,'open',PWideChar(UTF8Decode(S)),nil,nil,SW_SHOWNORMAL);
End;
Procedure TClockSettingsForm.MoveTitle(Sender:TObject;Button:TMouseButton;Shift:TShiftState;X,Y:Integer);
Begin
  If Button=mbLeft Then
    Begin
      Windows.ReleaseCapture;
      SendMessage(Handle,WM_NCLBUTTONDOWN,HTCAPTION,0);
    End;
End;
Procedure TClockSettingsForm.Minimize(Sender:TObject);
Begin
  WindowState := wsMinimized;
End;
End.
