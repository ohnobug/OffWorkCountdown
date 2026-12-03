Unit RegionPicker;
{$mode objfpc}{$H+}{$codepage utf8}

Interface

Uses Classes,SysUtils,Types,Math,Windows,Forms,Controls,Graphics,StdCtrls,Menus,Dialogs,ExtCtrls,LMessages,CaptureIcons,
RecordOverlay;

Type
  TRegionCommand = (rcPause,rcStop,rcReselect,rcSnapshot,rcCopyURL,rcOutputFolder,rcFileList,rcSettings,rcCopyRegion,
                    rcHideWorkspace);
  TRegionActionEvent = Procedure (Sender:TObject;Command:TRegionCommand) Of object;
  TRegionStartEvent = Procedure (Sender:TObject;Const Bounds:TRect) Of object;
  TRegionPicker = Class(TForm)
    Private
      FRegion,FOriginal: TRect;
      FDown: TPoint;
      FHit: Integer;
      FDragging: Boolean;
      FHeader: TForm;
      FSize: TLabel;
      FStartButton,FCancelButton,FStopButton,FMenuButton,FRegionButton,FPresetButton,FAlphaButton,FFullButton,
      FShotButton,FDrawButton: TCaptureIconButton;
      FMenu,FSizeMenu,FAlphaMenu: TPopupMenu;
      FStartItem,FStopItem,FResizeItem,FTopItem,FSizeItem,FShowItem,FHideItem,FDelayItem,FAdjustItem: TMenuItem;
      FActive,FIsLive,FPaused,FHeaderHidden,FHideWorkspace,FStartRequested,FOffscreenPreview: Boolean;
      FStartCaption,FStatus: string;
      FOpacity,FDelay,FDPI: Integer;
      FRatio: Double;
      FCountdown: QWord;
      FCountdownTimer: TTimer;
      FOverlay: TRecordOverlay;
      FOnAction: TRegionActionEvent;
      FOnStart: TRegionStartEvent;
      FOnCancel: TNotifyEvent;
      Procedure PaintFrame(Sender:TObject);
      Procedure PointerDown(Sender:TObject;Button:TMouseButton;Shift:TShiftState;X,Y:Integer);
      Procedure PointerMove(Sender:TObject;Shift:TShiftState;X,Y:Integer);
      Procedure PointerUp(Sender:TObject;Button:TMouseButton;Shift:TShiftState;X,Y:Integer);
      Procedure StartClicked(Sender:TObject);
      Procedure PauseClicked(Sender:TObject);
      Procedure CancelClicked(Sender:TObject);
      Procedure KeyPressed(Sender:TObject;Var Key:Word;Shift:TShiftState);
      Function GripAt(X,Y:Integer): Integer;
      Procedure BuildMenu;
      Procedure MenuClicked(Sender:TObject);
      Procedure OpenMenu(Sender:TObject);
      Procedure PrepareMenu(Sender:TObject);
      Procedure LayoutBar;
      Procedure ExecuteStart;
      Procedure CountdownTick(Sender:TObject);
      Procedure Action(Command:TRegionCommand);
      Procedure ToggleDraw;
      Procedure SavePreferences;
      Procedure ApplyOpacity;
      Function D(Value:Integer): Integer;
      Function StateName: string;
    Protected
      Procedure WndProc(Var Message:TLMessage);
      override;
    Public
      constructor CreatePicker(Const Bounds:TRect;Const StartCaption:String;OffscreenPreview:Boolean=False);
      destructor Destroy;
      override;
      Procedure SetRegion(Const Bounds:TRect);
      Procedure ShowPicker;
      Procedure HidePicker;
      Procedure Start;
      Procedure UpdateSession(Const StatusText,ActionCaption:String;ActionEnabled,StopEnabled:Boolean);
      property Active: Boolean read FActive;
      property OnAction: TRegionActionEvent read FOnAction write FOnAction;
      property Region: TRect read FRegion;
      property OnStart: TRegionStartEvent read FOnStart write FOnStart;
      property OnCancel: TNotifyEvent read FOnCancel write FOnCancel;
      property Toolbar: TForm read FHeader;
      property Overlay: TRecordOverlay read FOverlay;
  End;
Function AdjustRegion(Const Original,Desktop:TRect;Grip,DX,DY:Integer): TRect;

Implementation

Uses DesktopHost,V16Storage,fpjson,MultiMon;

Const FrameMargin = 3;
  MinimumWidth = 192;
  MinimumHeight = 100;
Function SetCaptureAffinity(Wnd:HWND;Affinity:DWORD): BOOL;
stdcall;
external 'user32.dll' name 'SetWindowDisplayAffinity';
Function MonitorDPI(M:HMONITOR;Kind:Integer;out X,Y:UINT): HRESULT;
stdcall;
external 'shcore.dll' name 'GetDpiForMonitor';
Function VirtualDesktop: TRect;
Begin
  Result := Types.Rect(GetSystemMetrics(SM_XVIRTUALSCREEN),GetSystemMetrics(SM_YVIRTUALSCREEN),0,0);
  Result.Right := Result.Left+GetSystemMetrics(SM_CXVIRTUALSCREEN);
  Result.Bottom := Result.Top+GetSystemMetrics(SM_CYVIRTUALSCREEN);
End;
Function AdjustRegion(Const Original,Desktop:TRect;Grip,DX,DY:Integer): TRect;

Var W,H: Integer;
Begin
  Result := Original;
  W := Min(MinimumWidth,Desktop.Right-Desktop.Left);
  H := Min(MinimumHeight,Desktop.Bottom-Desktop.Top);
  If Grip=9 Then
    Begin
      DX := EnsureRange(DX,Desktop.Left-Result.Left,Desktop.Right-Result.Right);
      DY := EnsureRange(DY,Desktop.Top-Result.Top,Desktop.Bottom-Result.Bottom);
      Types.OffsetRect(Result,DX,DY);
      Exit;
    End;
  If Grip In[1,4,8]Then Result.Left := EnsureRange(Original.Left+DX,Desktop.Left,Original.Right-W);
  If Grip In[2,3,6]Then Result.Right := EnsureRange(Original.Right+DX,Original.Left+W,Desktop.Right);
  If Grip In[1,2,5]Then Result.Top := EnsureRange(Original.Top+DY,Desktop.Top,Original.Bottom-H);
  If Grip In[3,4,7]Then Result.Bottom := EnsureRange(Original.Bottom+DY,Original.Top+H,Desktop.Bottom);
End;
Function TRegionPicker.D(Value:Integer): Integer;
Begin
  Result := MulDiv(Value,FDPI,96);
End;
Function TRegionPicker.StateName: string;
Begin
  If FIsLive Then Result := 'live-frame'
  Else Result := 'recording-frame';
End;
constructor TRegionPicker.CreatePicker(Const Bounds:TRect;Const StartCaption:String;OffscreenPreview:Boolean);

Var O: TJSONObject;
Function Icon(Kind,Tag:Integer;Const Hint:String;Handler:TNotifyEvent): TCaptureIconButton;
Begin
  Result := TCaptureIconButton.Create(FHeader);
  Result.Parent := FHeader;
  Result.Kind := Kind;
  Result.Tag := Tag;
  Result.BaseColor := $362c23;
  Result.Hint := Hint;
  Result.ShowHint := True;
  Result.OnClick := Handler;
End;
Begin
  inherited CreateNew(Nil);
  Caption := '区域框';
  BorderStyle := bsNone;
  FormStyle := fsStayOnTop;
  ShowInTaskbar := stNever;
  Position := poDesigned;
  Scaled := False;
  KeyPreview := True;
  FStartCaption := StartCaption;
  FIsLive := StartCaption='开始推流';
  FDPI := 96;
  FOpacity := 100;
  FOffscreenPreview := OffscreenPreview;
  O := LoadState(StateName);
  Try
    FOpacity := EnsureRange(O.Get('opacity',100),20,100);
    FDelay := EnsureRange(O.Get('delay',0),0,10);
    FHideWorkspace := O.Get('hideWorkspace',False);
    FRatio := O.Get('ratio',0.0);
    If Not O.Get('topmost',True)Then FormStyle := fsNormal;
  Finally
    O.Free;
End;
OnPaint := @PaintFrame;
OnMouseDown := @PointerDown;
OnMouseMove := @PointerMove;
OnMouseUp := @PointerUp;
OnKeyDown := @KeyPressed;
FHeader := TForm.CreateNew(Nil);
FHeader.BorderStyle := bsNone;
FHeader.FormStyle := FormStyle;
FHeader.ShowInTaskbar := stNever;
FHeader.Position := poDesigned;
FHeader.Scaled := False;
FHeader.PopupMode := pmExplicit;
FHeader.PopupParent := Self;
FHeader.Color := $362c23;
FHeader.Font.Name := 'Segoe UI';
FHeader.Font.Color := $f4ede7;
FHeader.Font.Size := 9;
FHeader.KeyPreview := True;
FHeader.OnKeyDown := @KeyPressed;
FHeader.OnMouseDown := @PointerDown;
FMenuButton := Icon(17,0,'菜单',@OpenMenu);
FRegionButton := Icon(18,10,'重新选择区域',@MenuClicked);
FPresetButton := Icon(19,1,'尺寸',@OpenMenu);
FAlphaButton := Icon(20,2,'工具条不透明度',@OpenMenu);
FFullButton := Icon(25,30,'全屏幕',@MenuClicked);
FFullButton.TextButton := True;
FFullButton.Caption := '全屏幕';
FSize := TLabel.Create(FHeader);
FSize.Parent := FHeader;
FSize.AutoSize := False;
FSize.ShowHint := True;
FSize.OnMouseDown := @PointerDown;
FSize.Cursor := crSizeAll;
FStartButton := Icon(11,0,'开始 / 停止',@StartClicked);
FStartButton.TextButton := True;
FStartButton.GlyphInk := $504cf0;
FStartButton.Caption := 'REC';
If FIsLive Then FStartButton.Caption := '开始推流';
FStopButton := Icon(21,0,'暂停 / 继续',@PauseClicked);
FShotButton := Icon(13,11,'截取当前区域',@MenuClicked);
FDrawButton := Icon(4,31,'绘制模式 Ctrl+Alt+D',@MenuClicked);
FCancelButton := Icon(24,0,'关闭选框',@CancelClicked);
FCountdownTimer := TTimer.Create(Self);
FCountdownTimer.Enabled := False;
FCountdownTimer.Interval := 100;
FCountdownTimer.OnTimer := @CountdownTick;
BuildMenu;
PopupMenu := FMenu;
FHeader.PopupMenu := FMenu;
SetRegion(Bounds);
End;
destructor TRegionPicker.Destroy;
Begin
  if FCountdownTimer<>nil then FCountdownTimer.Enabled := False;
  try SavePreferences;except on Exception do ;end;
  FOverlay.Free;
  FHeader.Free;
  inherited;
End;
Procedure TRegionPicker.SavePreferences;

Var O: TJSONObject;
Begin
  O := TJSONObject.Create;
  Try
    O.Add('opacity',FOpacity);
    O.Add('delay',FDelay);
    O.Add('hideWorkspace',FHideWorkspace);
    O.Add('ratio',FRatio);
    O.Add('topmost',FormStyle=fsStayOnTop);
    SaveState(StateName,O);
  Finally
    O.Free;
End;
End;
Procedure TRegionPicker.ApplyOpacity;
Begin
  SetWindowLongPtr(FHeader.Handle,GWL_EXSTYLE,GetWindowLongPtr(FHeader.Handle,GWL_EXSTYLE)or WS_EX_LAYERED);
  SetLayeredWindowAttributes(FHeader.Handle,0,Round(FOpacity*255/100),LWA_ALPHA);
  If FOverlay<>Nil Then
    Begin
      SetWindowLongPtr(FOverlay.Tools.Handle,GWL_EXSTYLE,GetWindowLongPtr(FOverlay.Tools.Handle,GWL_EXSTYLE)or
      WS_EX_LAYERED);
      SetLayeredWindowAttributes(FOverlay.Tools.Handle,0,Round(FOpacity*255/100),LWA_ALPHA);
    End;
End;
Procedure TRegionPicker.SetRegion(Const Bounds:TRect);

Var Outer,Inner: HRGN;
  Desktop: TRect;
  W,H,FrameL,FrameT,FrameR,FrameB: Integer;
  DX,DY: UINT;
Begin
  If FActive And Not EqualRect(FRegion,Bounds)Then Exit;
  Desktop := VirtualDesktop;
  If FActive Then
    Begin
      W := FRegion.Right-FRegion.Left;
      H := FRegion.Bottom-FRegion.Top;
    End
  Else
    Begin
      W := EnsureRange(Bounds.Right-Bounds.Left,Min(MinimumWidth,Desktop.Right-Desktop.Left),Desktop.Right-Desktop.Left)
      ;
      H := EnsureRange(Bounds.Bottom-Bounds.Top,Min(MinimumHeight,Desktop.Bottom-Desktop.Top),Desktop.Bottom-Desktop.Top
           );
      FRegion.Left := EnsureRange(Bounds.Left,Desktop.Left,Desktop.Right-W);
      FRegion.Top := EnsureRange(Bounds.Top,Desktop.Top,Desktop.Bottom-H);
      FRegion.Right := FRegion.Left+W;
      FRegion.Bottom := FRegion.Top+H;
    End;
  FrameL:=Max(Desktop.Left,FRegion.Left-FrameMargin);FrameT:=Max(Desktop.Top,FRegion.Top-FrameMargin);
  FrameR:=Min(Desktop.Right,FRegion.Right+FrameMargin);FrameB:=Min(Desktop.Bottom,FRegion.Bottom+FrameMargin);
  // At a display edge the outline is drawn just inside the capture rectangle;
  // display-affinity excludes this UI without changing the encoder's geometry.
  SetBounds(FrameL,FrameT,Max(1,FrameR-FrameL),Max(1,FrameB-FrameT));
  Outer := CreateRectRgn(0,0,Width,Height);
  Inner := CreateRectRgn(FrameMargin,FrameMargin,Width-FrameMargin,Height-FrameMargin);
  CombineRgn(Outer,Outer,Inner,RGN_DIFF);
  DeleteObject(Inner);
  SetWindowRgn(Handle,Outer,True);
  DX := 96;
  DY := 96;
  MonitorDPI(MonitorFromRect(@FRegion,MONITOR_DEFAULTTONEAREST),0,DX,DY);
  FDPI := DX;
  LayoutBar;
  SetCaptureAffinity(Handle,$11);
  SetCaptureAffinity(FHeader.Handle,$11);
  ApplyOpacity;
  Invalidate;
End;
Procedure TRegionPicker.LayoutBar;

Var Area: TRect;
  W,H,BarW,BarX,BarY,L,R,BW: Integer;
Procedure LeftIcon(B:TCaptureIconButton;ShowIt:Boolean;LogicalWidth:Integer=26);
Begin
  B.Visible := ShowIt;
  If Not ShowIt Then Exit;
  B.SetBounds(L,D(2),D(LogicalWidth),D(26));
  Inc(L,D(LogicalWidth+2));
End;
Procedure RightIcon(B:TCaptureIconButton;ShowIt:Boolean;LogicalWidth:Integer=26);
Begin
  B.Visible := ShowIt;
  If Not ShowIt Then Exit;
  Dec(R,D(LogicalWidth));
  B.SetBounds(R,D(2),D(LogicalWidth),D(26));
  Dec(R,D(2));
End;
Begin
  W := FRegion.Right-FRegion.Left;
  H := FRegion.Bottom-FRegion.Top;
  Area := WorkAreaAt(Types.Point(FRegion.Left+W Div 2,FRegion.Top+H Div 2));
  BarW := Min(Max(W+FrameMargin*2,D(192)),Area.Right-Area.Left);
  BarX := EnsureRange(Left,Area.Left,Area.Right-BarW);
  BarY := Top-D(30);
  If BarY<Area.Top Then BarY := FRegion.Bottom+FrameMargin;
  If BarY+D(30)>Area.Bottom Then BarY := Max(Area.Top,FRegion.Top+4);
  FHeader.SetBounds(BarX,BarY,BarW,D(30));
  FHeader.Font.PixelsPerInch := FDPI;
  L := D(3);
  R := BarW-D(3);
  BW := MulDiv(BarW,96,FDPI);
  RightIcon(FCancelButton,True);
  RightIcon(FDrawButton,BW>=340);
  RightIcon(FShotButton,BW>=310);
  If FIsLive Then RightIcon(FStartButton,True,100)
  Else If FActive Then RightIcon(FStartButton,True,92)
  Else RightIcon(FStartButton,True,60);
  RightIcon(FStopButton,FActive And(BW>=255));
  LeftIcon(FMenuButton,True);
  LeftIcon(FRegionButton,BW>=310);
  LeftIcon(FPresetButton,BW>=420);
  LeftIcon(FAlphaButton,BW>=460);
  LeftIcon(FFullButton,BW>=520,76);
  FSize.SetBounds(L,D(7),Max(1,R-L),D(19));
  FSize.Visible := (R-L)>D(45);
  FSize.Caption := Format('%d×%d',[W,H]);
  FSize.Hint := FSize.Caption+' '+FStatus;
  FRegionButton.Enabled := Not FActive And Not FStartRequested;
  FPresetButton.Enabled := FRegionButton.Enabled;
  FFullButton.Enabled := FRegionButton.Enabled;
  If FOverlay<>Nil Then
    Begin
      FOverlay.Place(FRegion,BarY);
      If FOverlay.Tools.Visible Then FOverlay.Tools.BringToFront;
    End;
End;
Procedure TRegionPicker.ShowPicker;
Begin
  FCountdownTimer.Enabled := False;
  FCountdown := 0;
  FStartRequested := False;
  FActive := False;
  FPaused := False;
  FStatus := '';
  FStartButton.Kind := 11;
  FStartButton.Caption := 'REC';
  If FIsLive Then FStartButton.Caption := '开始推流';
  FStartButton.Enabled := True;
  FHeaderHidden := False;
  SetRegion(FRegion);
  If Not FOffscreenPreview Then
    Begin
      Show;
      FHeader.Show;
      FHeader.BringToFront;
    End;
End;
Procedure TRegionPicker.WndProc(Var Message:TLMessage);
Begin
  If (FHeader<>Nil)And(Message.Msg=$02E0)Then
    Begin
      FDPI := EnsureRange(Message.WParam And $ffff,96,768);
      LayoutBar;
      Message.Result := 0;
      Exit;
    End;
  If (FHeader<>Nil)And(Message.Msg=WM_DISPLAYCHANGE)Then
    Begin
      LayoutBar;
      Message.Result := 0;
      Exit;
    End;
  inherited WndProc(Message);
End;
Procedure TRegionPicker.UpdateSession(Const StatusText,ActionCaption:String;ActionEnabled,StopEnabled:Boolean);

Var WasActive: Boolean;
  P: Integer;
Begin
  WasActive := FActive;
  FActive := True;
  FStatus := StatusText;
  FPaused := (Not FIsLive)And(ActionCaption='继续');
  FStopButton.Enabled := ActionEnabled;
  FStartButton.Enabled := StopEnabled;
  FStartButton.Kind := 23;
  FStartButton.Caption := '停止';
  If Not FIsLive Then
    Begin
      P := LastDelimiter(' ',StatusText);
      If P>0 Then FStartButton.Caption := Copy(StatusText,P+1,MaxInt);
    End;
  If FPaused Then FStopButton.Kind := 22
  Else FStopButton.Kind := 21;
  If FIsLive Then
    Begin
      FStopButton.Kind := 19;
      FStopButton.Hint := '复制观看地址';
      FStartButton.Caption := '停止直播';
      FStartButton.GlyphInk := $98dcaf;
    End;
  If Not WasActive Then SetRegion(FRegion);
  If Not FOffscreenPreview Then
    Begin
      If Not Visible Then Show;
      If Not FHeaderHidden Then
        Begin
          FHeader.Show;
          If Not WasActive Then FHeader.BringToFront;
        End;
    End;
  FStartButton.Invalidate;
  FStopButton.Invalidate;
  Invalidate;
End;
Procedure TRegionPicker.HidePicker;
Begin
  FCountdownTimer.Enabled := False;
  FCountdown := 0;
  FHeader.Hide;
  If FOverlay<>Nil Then
    Begin
      FOverlay.HideTools;
      FOverlay.Hide;
    End;
  Hide;
End;
Function TRegionPicker.GripAt(X,Y:Integer): Integer;
Begin
  If (X<16)And(Y<16)Then Exit(1);
  If (X>Width-16)And(Y<16)Then Exit(2);
  If (X>Width-16)And(Y>Height-16)Then Exit(3);
  If (X<16)And(Y>Height-16)Then Exit(4);
  If Y<FrameMargin Then Exit(5);
  If X>Width-FrameMargin Then Exit(6);
  If Y>Height-FrameMargin Then Exit(7);
  If X<FrameMargin Then Exit(8);
  Result := 9;
End;
Procedure TRegionPicker.PaintFrame(Sender:TObject);

Var X,Y: Integer;
Begin
  If FActive Then
    Begin
      If FIsLive Then Canvas.Brush.Color := $98dcaf
      Else If FPaused Then Canvas.Brush.Color := $3ba4e4
      Else Canvas.Brush.Color := $504ce6;
    End
  Else Canvas.Brush.Color := $9e7447;
  Canvas.FillRect(ClientRect);
  If FActive Then Exit;
  Canvas.Brush.Color := clWhite;
  Canvas.Pen.Color := $9e7447;
  For X:=0 To 2 Do
    For Y:=0 To 2 Do
      If Not((X=1)And(Y=1))Then Canvas.Rectangle(X*(Width-6)div 2,Y*(Height-6)div 2,X*(Width-6)div 2+6,Y*(Height-6)div 2
        +6);
End;
Procedure TRegionPicker.PointerDown(Sender:TObject;Button:TMouseButton;Shift:TShiftState;X,Y:Integer);
Begin
  If (Button<>mbLeft)Or FActive Or FStartRequested Then Exit;
  FOriginal := FRegion;
  GetCursorPos(FDown);
  If Sender=Self Then FHit := GripAt(X,Y)
  Else FHit := 9;
  FDragging := True;
  MouseCapture := True;
End;
Procedure TRegionPicker.PointerMove(Sender:TObject;Shift:TShiftState;X,Y:Integer);

Var P: TPoint;
  R: TRect;
  W: Integer;
Begin
  If Not FDragging Then
    Begin
      Case GripAt(X,Y) Of
        1,3: Cursor := crSizeNWSE;
        2,4: Cursor := crSizeNESW;
        5,7: Cursor := crSizeNS;
        6,8: Cursor := crSizeWE;
        Else Cursor := crSizeAll;
      End;
      Exit;
    End;
  GetCursorPos(P);
  R := AdjustRegion(FOriginal,VirtualDesktop,FHit,P.X-FDown.X,P.Y-FDown.Y);
  If (FRatio>0)And(FHit<>9)Then
    Begin
      W := R.Right-R.Left;
      R.Bottom := R.Top+Round(W/FRatio);
    End;
  SetRegion(R);
End;
Procedure TRegionPicker.PointerUp(Sender:TObject;Button:TMouseButton;Shift:TShiftState;X,Y:Integer);
Begin
  If (Button=mbLeft)And FDragging Then
    Begin
      PointerMove(Sender,Shift,X,Y);
      FDragging := False;
      MouseCapture := False;
    End;
End;
Procedure TRegionPicker.Action(Command:TRegionCommand);
Begin
  If Assigned(FOnAction)Then FOnAction(Self,Command);
End;
Procedure TRegionPicker.ExecuteStart;
Begin
  FCountdownTimer.Enabled := False;
  FCountdown := 0;
  FStartRequested := True;
  If FHideWorkspace Then Action(rcHideWorkspace);
  If Assigned(FOnStart)Then FOnStart(Self,FRegion);
End;
Procedure TRegionPicker.CountdownTick(Sender:TObject);

Var NowTick: QWord;
Begin
  NowTick := GetTickCount64;
  If NowTick>=FCountdown Then
    Begin
      ExecuteStart;
      Exit;
    End;
  FStartButton.Caption := IntToStr((FCountdown-NowTick+999)Div 1000)+' 秒';
  FStartButton.Invalidate;
End;
Procedure TRegionPicker.Start;
Begin
  If FActive Then
    Begin
      If FIsLive Then Action(rcCopyURL)
      Else Action(rcPause);
    End
  Else If Not FStartRequested And(FCountdown=0)Then
         Begin
           If FDelay>0 Then
             Begin
               FCountdown := GetTickCount64+QWord(FDelay)*1000;
               FCountdownTimer.Enabled := True;
               FStartButton.Enabled := False;
               CountdownTick(Nil);
             End
           Else ExecuteStart;
         End;
End;
Procedure TRegionPicker.StartClicked(Sender:TObject);
Begin
  If FActive Then Action(rcStop)
  Else Start;
End;
Procedure TRegionPicker.PauseClicked(Sender:TObject);
Begin
  If FActive Then Start;
End;
Procedure TRegionPicker.CancelClicked(Sender:TObject);
Begin
  FCountdownTimer.Enabled := False;
  FCountdown := 0;
  If FActive Then Action(rcStop)
  Else If Assigned(FOnCancel)Then FOnCancel(Self)
  Else HidePicker;
End;
Procedure TRegionPicker.ToggleDraw;
Begin
  If FOverlay=Nil Then
    Begin
      FOverlay := TRecordOverlay.CreateOverlay;
      try
        FOverlay.Place(FRegion,FHeader.Top);
        SetCaptureAffinity(FOverlay.Tools.Handle,$11);
        ApplyOpacity;
      except FreeAndNil(FOverlay);raise;end;
    End;
  FOverlay.Toggle;
  FDrawButton.Down := FOverlay.Tools.Visible;
End;
Procedure TRegionPicker.KeyPressed(Sender:TObject;Var Key:Word;Shift:TShiftState);

Procedure Run(ID:Integer);

Var Item: TMenuItem;
Begin
  Item := TMenuItem.Create(Nil);
  Try
    Item.Tag := ID;
    MenuClicked(Item);
  Finally
    Item.Free;
End;
End;
Begin
  If Key=VK_ESCAPE Then
    Begin
      CancelClicked(Self);
      Key := 0;
      Exit;
    End;
  If (ssCtrl In Shift)And(ssAlt In Shift)Then Case Key Of
                                                Ord('D'):
                                                          Begin
                                                            ToggleDraw;
                                                            Key := 0;
                                                          End;
                                                Ord('H'):
                                                          Begin
                                                            Run(34);
                                                            Key := 0;
                                                          End;
    End;
  If (ssCtrl In Shift)And(Key=Ord('C'))Then
    Begin
      Action(rcCopyRegion);
      Key := 0;
    End;
  If Not FActive And Not FStartRequested Then
    Begin
      If (ssCtrl In Shift)Then Case Key Of
                                 Ord('F'):
                                           Begin
                                             Action(rcReselect);
                                             Key := 0;
                                           End;
                                 Ord('U'):
                                           Begin
                                             Run(103);
                                             Key := 0;
                                           End;
                                 VK_RETURN:
                                            Begin
                                              Run(30);
                                              Key := 0;
                                            End;
                                 Ord('1')..Ord('9'):
                                                     Begin
                                                       Run(110+Key-Ord('1'));
                                                       Key := 0;
                                                     End;
        End;
      Case Key Of
        VK_LEFT:
                 Begin
                   If ssShift In Shift Then Run(405)
                   Else Run(400);
                   Key := 0;
                 End;
        VK_RIGHT:
                  Begin
                    If ssShift In Shift Then Run(404)
                    Else Run(401);
                    Key := 0;
                  End;
        VK_UP:
               Begin
                 If ssShift In Shift Then Run(406)
                 Else Run(402);
                 Key := 0;
               End;
        VK_DOWN:
                 Begin
                   If ssShift In Shift Then Run(407)
                   Else Run(403);
                   Key := 0;
                 End;
      End;
    End;
End;
{$I regionmenu.inc}
End.
