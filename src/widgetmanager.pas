
Unit WidgetManager;
{$mode objfpc}{$H+}{$codepage utf8}

Interface

Uses Classes,SysUtils,Math,Types,Windows,Forms,Graphics,ExtCtrls,Contnrs,Menus,MultiMon,WidgetModel,WidgetRenderer,
DesktopHost,CompositionRenderer,AlphaWidgetRaster;

Type
  TWidgetManager = Class;
  TWidgetPositionSnapshot=record
    ID:string;X,Y,Monitor:Integer;Enabled,Locked,ClickThrough:Boolean;
  end;
    TDesktopWidget = Class
      Private
        FManager: TWidgetManager;
        FWindow,FHost: HWND;
        FRenderer: TCompositionRenderer;
        FBitmap: TBitmap;
        FAlphaRaster:TAlphaWidgetRaster;
        FWidth,FHeight: Integer;
        FDragging,FAdjusting,FPhysicalDrag:Boolean;
        FDragStart,FOrigin: TPoint;
        FNextFrame: QWord;
        procedure MoveDragTo(const ScreenPoint:TPoint);
        procedure FinishDrag;
        Procedure Attach;
        Procedure CreateNativeWindow;
      Public
        Model: TClockInstance;
        constructor Create(Manager:TWidgetManager;C:TClockInstance);
        destructor Destroy;
        override;
        Procedure Update(Force:Boolean=False);
        Procedure Draw;
    End;
    TWidgetManager = Class
      Private
        FCollection: TClockCollection;
        FWindows: TObjectList;
        FTimer: TTimer;
        FNextHealth: QWord;
        FOnConfigure: TNotifyEvent;
        FSelected: TClockInstance;
        FMenu: TPopupMenu;
        FError: string;
        FHostOverride:HWND;
        FPositionForm:TForm;
        FPositionSnapshot:TWidgetPositionSnapshot;
        function PositionModel:TClockInstance;
        procedure EndPositionAdjustment(Commit:Boolean);
        procedure UpdatePositionInfo;
        procedure ShowPositionTools;

        Procedure Tick(Sender:TObject);
        Procedure MenuClick(Sender:TObject);
        Procedure Popup(W:TDesktopWidget);
      Public
        constructor Create(HostOverride:HWND=0);
        destructor Destroy;
        override;
        Procedure Refresh(Force:Boolean=True);
        Procedure Save;
        Procedure MoveToMonitor(C:TClockInstance;Index,Corner:Integer);
        Procedure Configure(C:TClockInstance);
        Function WindowFor(C:TClockInstance): HWND;
        Procedure Adjust(C:TClockInstance);
        property Collection: TClockCollection read FCollection;
        property Selected: TClockInstance read FSelected;
        property OnConfigure: TNotifyEvent read FOnConfigure write FOnConfigure;
        property ErrorText: string read FError;
        property PositionDialog:TForm read FPositionForm;
    End;

    Implementation
    uses Controls,StdCtrls,ActionShortcuts,V16Style,fpjson,V16Storage;
    type
      TWidgetPositionForm=class(TForm)
      private
        FManager:TWidgetManager;FInfo:TLabel;
        procedure Confirm(Sender:TObject);procedure Cancel(Sender:TObject);
        procedure PositionKeyDown(Sender:TObject;var Key:Word;Shift:TShiftState);
        procedure Closing(Sender:TObject;var CloseAction:TCloseAction);
      public
        constructor CreatePosition(Manager:TWidgetManager);
        procedure UpdateInfo;
      end;
    constructor TWidgetPositionForm.CreatePosition(Manager:TWidgetManager);
    var B:TV16Button;
    begin
      inherited CreateNew(nil);FManager:=Manager;Name:='WidgetPositionForm';Caption:='调整时钟位置';
      BorderStyle:=bsToolWindow;ShowInTaskbar:=stNever;Position:=poDesigned;ClientWidth:=280;ClientHeight:=110;
      Font.Name:='Microsoft YaHei UI';Font.Height:=-13;Color:=V16Background;KeyPreview:=True;OnKeyDown:=@PositionKeyDown;OnClose:=@Closing;
      FInfo:=TLabel.Create(Self);FInfo.Parent:=Self;FInfo.SetBounds(16,14,248,24);FInfo.Font.Color:=V16Text;
      B:=TV16Button.Create(Self);B.Parent:=Self;B.Caption:='取消';B.SetBounds(110,62,70,31);B.Cancel:=False;B.Default:=False;B.OnClick:=@Cancel;
      B:=TV16Button.Create(Self);B.Parent:=Self;B.Caption:='保存';B.SetBounds(188,62,76,31);B.Cancel:=False;B.Default:=False;B.Primary:=True;B.OnClick:=@Confirm;
      AutoAdjustLayout(lapAutoAdjustForDPI,96,Screen.PixelsPerInch,1,1);
    end;
    procedure TWidgetPositionForm.UpdateInfo;
    var C:TClockInstance;
    begin C:=FManager.PositionModel;if C<>nil then FInfo.Caption:='位置  '+IntToStr(C.X)+' , '+IntToStr(C.Y);end;
    procedure TWidgetPositionForm.Confirm(Sender:TObject);begin FManager.EndPositionAdjustment(True);end;
    procedure TWidgetPositionForm.Cancel(Sender:TObject);begin FManager.EndPositionAdjustment(False);end;
    procedure TWidgetPositionForm.Closing(Sender:TObject;var CloseAction:TCloseAction);begin FManager.EndPositionAdjustment(False);CloseAction:=caHide;end;
    procedure TWidgetPositionForm.PositionKeyDown(Sender:TObject;var Key:Word;Shift:TShiftState);
    begin
      if not Visible or(FManager.FPositionSnapshot.ID='')then Exit;
      if EditorShortcutMatches(eaConfirm,Key,Shift)then begin Confirm(nil);Key:=0;end
      else if EditorShortcutMatches(eaCancel,Key,Shift)then begin Cancel(nil);Key:=0;end
      // Prevent native default-button/dialog handling from reintroducing old
      // Enter/Esc actions after a binding is changed or explicitly disabled.
      else if Key in[VK_RETURN,VK_ESCAPE]then Key:=0;
    end;
    Function MonitorDPI(M:HMONITOR;Kind:Integer;out X,Y:UINT): HRESULT;
    stdcall;
    external 'shcore.dll' name 'GetDpiForMonitor';
    Function WidgetProc(Wnd:HWND;Msg:UINT;WP:WPARAM;LP:LPARAM): LRESULT;
    stdcall;

    Var W: TDesktopWidget;
      P: TPoint;
      R: TRect;
    Begin
      W := TDesktopWidget(GetWindowLongPtr(Wnd,GWLP_USERDATA));
      If W<>Nil Then Case Msg Of
                       WM_PAINT:
                                 Begin
                                   ValidateRect(Wnd,Nil);
                                   Exit(0);
                                 End;
                       WM_ERASEBKGND: Exit(1);
                       WM_MOUSEACTIVATE:Exit(MA_NOACTIVATE);
                       WM_NCHITTEST:If W.Model.ClickThrough And Not W.FAdjusting Then Exit(HTTRANSPARENT)Else Exit(HTCLIENT);
                       WM_LBUTTONDOWN:If W.FAdjusting Or(Not W.Model.Locked And Not W.Model.ClickThrough)Then
                         begin
                           P:=Types.Point(SmallInt(Word(PtrUInt(LP)and $FFFF)),SmallInt(Word((PtrUInt(LP)shr 16)and $FFFF)));Windows.ClientToScreen(Wnd,P);W.FDragStart:=P;
                           GetWindowRect(Wnd,R);W.FOrigin:=Types.Point(R.Left,R.Top);W.FDragging:=True;
                           W.FPhysicalDrag:=(GetAsyncKeyState(VK_LBUTTON)and $8000)<>0;SetCapture(Wnd);Exit(0);
                         end;
                       WM_MOUSEMOVE:If W.FDragging Then
                         begin P:=Types.Point(SmallInt(Word(PtrUInt(LP)and $FFFF)),SmallInt(Word((PtrUInt(LP)shr 16)and $FFFF)));Windows.ClientToScreen(Wnd,P);W.MoveDragTo(P);Exit(0);end;
                       WM_LBUTTONUP:If W.FDragging Then
                         begin P:=Types.Point(SmallInt(Word(PtrUInt(LP)and $FFFF)),SmallInt(Word((PtrUInt(LP)shr 16)and $FFFF)));Windows.ClientToScreen(Wnd,P);W.MoveDragTo(P);W.FinishDrag;Exit(0);end;
                       WM_CAPTURECHANGED,WM_CANCELMODE:If W.FDragging Then W.FinishDrag;
                       WM_LBUTTONDBLCLK: If W.Model.TemplateIndex In[14..19]Then
                                           Begin
                                             W.Model.ToggleTimer;
                                             W.FManager.Save;
                                             Exit(0);
                                           End;
                       WM_RBUTTONUP:
                                     Begin
                                       W.FManager.Popup(W);
                                       Exit(0);
                                     End;
                       WM_NCDESTROY:
                                     Begin
                                       SetWindowLongPtr(Wnd,GWLP_USERDATA,0);
                                       W.FWindow := 0;
                                     End;
                       WM_DISPLAYCHANGE,$02E0:
                                               Begin
                                                 if W.FDragging then Exit(0);
                                                 W.FManager.MoveToMonitor(W.Model,W.Model.Monitor,-1);
                                                 W.Update(True);
                                                 Exit(0);
                                               End;
        End;
      Result := DefWindowProcW(Wnd,Msg,WP,LP);
    End;
    procedure TDesktopWidget.MoveDragTo(const ScreenPoint:TPoint);
    var P:TPoint;
    begin
      if not FDragging then Exit;Model.X:=FOrigin.X+ScreenPoint.X-FDragStart.X;Model.Y:=FOrigin.Y+ScreenPoint.Y-FDragStart.Y;
      P:=Types.Point(Model.X,Model.Y);if FHost<>0 then Windows.ScreenToClient(FHost,P);
      SetWindowPos(FWindow,0,P.X,P.Y,0,0,SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE);
    end;
    procedure TDesktopWidget.FinishDrag;
    var Mon:HMONITOR;R:TRect;I:Integer;
    begin
      if not FDragging then Exit;FDragging:=False;FPhysicalDrag:=False;
      if GetCapture=FWindow then Windows.ReleaseCapture;
      R:=Types.Rect(Model.X,Model.Y,Model.X+FWidth,Model.Y+FHeight);Mon:=MultiMon.MonitorFromRect(@R,MONITOR_DEFAULTTONEAREST);
      for I:=0 to Screen.MonitorCount-1 do if Screen.Monitors[I].Handle=Mon then Model.Monitor:=I;
      try Update(True);if FAdjusting and(FManager.FPositionSnapshot.ID=Model.ID)then FManager.UpdatePositionInfo else begin FAdjusting:=False;FManager.Save;end;except on E:Exception do FManager.FError:=E.Message;end;
    end;
    constructor TDesktopWidget.Create(Manager:TWidgetManager;C:TClockInstance);
    Begin
      inherited Create;
      FManager := Manager;
      Model := C;
      FBitmap := TBitmap.Create;
      CreateNativeWindow;
      Update(True);
    End;
    Procedure TDesktopWidget.CreateNativeWindow;

    Var WC: TWNDCLASSW;
    Begin
      FillChar(WC,SizeOf(WC),0);
      WC.lpfnWndProc := @WidgetProc;
      WC.hInstance := HInstance;
      WC.lpszClassName := 'OffWorkCountdown.V16.Widget';
      WC.style := CS_DBLCLKS;
      WC.hCursor := LoadCursor(0,IDC_ARROW);
      RegisterClassW(WC);
      FWindow := CreateWindowExW(WS_EX_TOOLWINDOW Or WS_EX_NOACTIVATE,WC.lpszClassName,PWideChar(UTF8Decode(
                 Model.ID)),WS_POPUP,Model.X,Model.Y,10,10,0,0,HInstance,Nil);
      If FWindow=0 Then RaiseLastOSError;
      SetWindowLongPtr(FWindow,GWLP_USERDATA,PtrInt(Self));
    End;
    destructor TDesktopWidget.Destroy;
    Begin
      FRenderer.Free;
      FAlphaRaster.Free;
      If FWindow<>0 Then
        Begin
          SetWindowLongPtr(FWindow,GWLP_USERDATA,0);
          DestroyWindow(FWindow);
        End;
      FBitmap.Free;
      inherited;
    End;
    Procedure TDesktopWidget.Attach;

    Var E: PtrInt;
      R: HRGN;
    Begin
      if FManager.FHostOverride<>0 then FHost:=FManager.FHostOverride else FHost:=FindWidgetHost(not Model.ClickThrough or FAdjusting);
      If Not EmbedWindow(FWindow,FHost,Model.X,Model.Y,FWidth,FHeight,Model.Opacity,not Model.ClickThrough or FAdjusting)Then
        raise Exception.Create('桌面层暂不可用，请等待 Explorer 恢复');
      E := GetWindowLongPtr(FWindow,GWL_EXSTYLE);
      If Model.ClickThrough And Not FAdjusting Then E := E Or WS_EX_TRANSPARENT
      Else E := E And Not WS_EX_TRANSPARENT;
      SetWindowLongPtr(FWindow,GWL_EXSTYLE,E);
      If (Model.TemplateIndex=1)Or(Model.TemplateIndex>=24)Or(Model.TemplateIndex=15)Then R :=
                                                                                             CreateEllipticRgn
                                                                                               (3,3,FWidth-3,
                                                                                               FHeight-3)
      Else R := CreateRoundRectRgn(0,0,FWidth,FHeight,12,12);
      SetWindowRgn(FWindow,R,True);
      SetLayeredWindowAttributes(FWindow,0,Round(Model.Opacity*255/100),LWA_ALPHA);
    End;
    Procedure TDesktopWidget.Update(Force:Boolean);

    Var W,H: Integer;
      DX,DY: UINT;
      M: TMonitor;
      ResizeNeeded: Boolean;
    Begin
      If Not IsWindow(FWindow)Then
        Begin
          FreeAndNil(FRenderer);
          CreateNativeWindow;
          Force := True;
        End;
      M := Screen.Monitors[EnsureRange(Model.Monitor,0,Screen.MonitorCount-1)];
      DX := 96;
      DY := 96;
      MonitorDPI(M.Handle,0,DX,DY);
      WidgetDimensions(Model.TemplateIndex,W,H);
      W := Round(W*Model.Scale/100*DX/96);
      H := Round(H*Model.Scale/100*DY/96);
      ResizeNeeded := (W<>FWidth)Or(H<>FHeight);
      FWidth := W;
      FHeight := H;
      If ResizeNeeded Or Force Or(FRenderer=Nil)Or Not IsWindow(FHost)Or(GetParent(FWindow)<>FHost)Then
        Begin
          if FManager.FHostOverride=0 then KeepOnScreen(Model.X,Model.Y,FWidth,FHeight);
          FreeAndNil(FRenderer);
          Attach;
          FBitmap.SetSize(FWidth,FHeight);
          FreeAndNil(FAlphaRaster);
          FAlphaRaster:=TAlphaWidgetRaster.Create(FWidth,FHeight);
          FRenderer := TCompositionRenderer.Create(FWindow,FWidth,FHeight,True);
        End;
      Draw;
      MaintainDesktopOrder(FWindow,FHost,not Model.ClickThrough or FAdjusting);
    End;
    Procedure TDesktopWidget.Draw;
    Begin
      If (FRenderer=Nil)Or Not Model.Enabled Then Exit;
      if FAlphaRaster<>nil then begin
        FAlphaRaster.Render(Model,FManager.Collection.Template(Model.TemplateIndex),UTCNow,FAdjusting);
        FRenderer.PresentAlpha(FAlphaRaster.Pixels,FWidth*4);
        Windows.SetProp(FWindow,'OffWorkCountdown.CommittedFrames',THandle(FRenderer.Frames));
        Windows.SetProp(FWindow,'OffWorkCountdown.AlphaSurface',1);
        Exit;
      end;
      RenderWidget(FBitmap.Canvas,Types.Rect(0,0,FWidth,FHeight),Model,FManager.Collection.Template(Model.
                                                                                                 TemplateIndex
      ),UTCNow);
      If FAdjusting Then
        Begin
          FBitmap.Canvas.Brush.Style := bsClear;
          FBitmap.Canvas.Pen.Color := $e97539;
          FBitmap.Canvas.Pen.Width := 3;
          FBitmap.Canvas.Rectangle(2,2,FWidth-2,FHeight-2);
          FBitmap.Canvas.Brush.Style := bsSolid;
        End;
      FRenderer.Present(FBitmap.Canvas.Handle);
      Windows.SetProp(FWindow,'OffWorkCountdown.CommittedFrames',THandle(FRenderer.Frames));
    End;
    constructor TWidgetManager.Create(HostOverride:HWND);

    Const Names: array[0..5] Of string = ('配置此时钟','锁定位置','鼠标穿透','开始 / 暂停',
                                          '复位','隐藏');

    Var I: Integer;
      MI: TMenuItem;
    Begin
      inherited Create;
      FHostOverride:=HostOverride;
      FCollection := TClockCollection.Create;
      FWindows := TObjectList.Create(True);
      FMenu := TPopupMenu.Create(Nil);
      For I:=0 To High(Names) Do
        Begin
          MI := TMenuItem.Create(FMenu);
          MI.Caption := Names[I];
          MI.Tag := I;
          MI.OnClick := @MenuClick;
          FMenu.Items.Add(MI);
        End;
      FTimer := TTimer.Create(Nil);
      FTimer.Interval := 33;
      FTimer.OnTimer := @Tick;
      Refresh;
    End;
    destructor TWidgetManager.Destroy;
    Begin
      FTimer.Free;
      EndPositionAdjustment(False);
      FreeAndNil(FPositionForm);
      Save;
      FWindows.Free;
      FCollection.Free;
      FMenu.Free;
      inherited;
    End;
    Procedure TWidgetManager.Refresh(Force:Boolean);

    Var I,J: Integer;
      Found: Boolean;
      C: TClockInstance;
    Begin
      FError := '';
      Found := False;
      For I:=0 To FCollection.Count-1 Do
        If FCollection.Item(I)=FSelected Then
          Begin
            Found := True;
            Break;
          End;
      If Not Found Then FSelected := Nil;
      For I:=FWindows.Count-1 Downto 0 Do
        Begin
          Found := False;
          For J:=0 To FCollection.Count-1 Do
            If FCollection.Item(J)=TDesktopWidget(FWindows[I]).Model Then
              Begin
                Found := FCollection.Item(J).Enabled;
                Break;
              End;
          If Not Found Then FWindows.Delete(I);
        End;
      For I:=0 To FCollection.Count-1 Do
        Begin
          C := FCollection.Item(I);
          If Not C.Enabled Then Continue;
          Found := False;
          For J:=0 To FWindows.Count-1 Do
            If TDesktopWidget(FWindows[J]).Model=C Then
              Begin
                Found := True;
                Try
                  TDesktopWidget(FWindows[J]).Update(Force);
                Except
                  on E: Exception Do FError := E.Message;
              End;
          Break;
        End;
      If Not Found Then
        Try
          FWindows.Add(TDesktopWidget.Create(Self,C));
        Except
          on E: Exception Do FError := E.Message;
    End;
  End;
End;
Procedure TWidgetManager.Tick(Sender:TObject);

Var I: Integer;
  W: TDesktopWidget;
  Health: Boolean;
  Interval: QWord;
  PointerPosition:TPoint;
Begin
  // Rendering must not keep a WM_TIMER continuously pending. In particular,
  // high-DPI supersampling can take longer than one nominal 33ms frame.
  FTimer.Enabled:=False;
  try
  Health := GetTickCount64>=FNextHealth;
  If Health Then
    Begin
      FNextHealth := GetTickCount64+5000;
      Refresh(False);
    End;
  For I:=0 To FWindows.Count-1 Do
    Begin
      W := TDesktopWidget(FWindows[I]);
      // A nonactivating desktop child may lose normal capture outside its
      // visible region. Poll only during a real physical drag so movement and
      // mouse-up still finish correctly across monitor/Explorer boundaries.
      if W.FDragging and W.FPhysicalDrag then begin GetCursorPos(PointerPosition);W.MoveDragTo(PointerPosition);if(GetAsyncKeyState(VK_LBUTTON)and $8000)=0 then W.FinishDrag;end;
      If W.Model.Running And(W.Model.TemplateIndex>=17)And(W.Model.Remaining=0)Then
        Begin
          W.Model.ToggleTimer;
          MessageBeep(MB_ICONINFORMATION);
          Save;
        End;
      If GetTickCount64<W.FNextFrame Then Continue;
      If (W.Model.TemplateIndex In[8,14..19])Then Interval:=33
      Else If W.Model.Seconds Then Interval:=100
      Else Interval:=1000;
      Try
        If Health Then W.Update
        Else W.Draw;
      Except
        on E: Exception Do
              Begin
                FError := E.Message;
                FreeAndNil(W.FRenderer);
              End;
    End;
      W.FNextFrame:=GetTickCount64+Interval;
End;
  finally
    FTimer.Enabled:=True;
  end;
End;
Procedure TWidgetManager.Save;
var Root,O:TJSONObject;A:TJSONArray;I:Integer;C:TClockInstance;
begin
  if FPositionSnapshot.ID=''then begin FCollection.Save;Exit;end;
  // Other timer/menu saves during an explicit adjustment must not commit its
  // provisional coordinates. Runtime fields still come from the live model.
  Root:=TJSONObject.Create;A:=TJSONArray.Create;Root.Add('instances',A);
  try
    for I:=0 to FCollection.Count-1 do begin C:=FCollection.Item(I);O:=C.JSON;
      if C.ID=FPositionSnapshot.ID then begin O.Integers['x']:=FPositionSnapshot.X;O.Integers['y']:=FPositionSnapshot.Y;O.Integers['monitor']:=FPositionSnapshot.Monitor;O.Booleans['enabled']:=FPositionSnapshot.Enabled;end;
      A.Add(O);
    end;SaveState('widgets',Root);
  finally Root.Free;end;
end;
function TWidgetManager.PositionModel:TClockInstance;
var I:Integer;
begin Result:=nil;if FPositionSnapshot.ID=''then Exit;for I:=0 to FCollection.Count-1 do if FCollection.Item(I).ID=FPositionSnapshot.ID then Exit(FCollection.Item(I));end;
procedure TWidgetManager.UpdatePositionInfo;
begin if FPositionForm<>nil then TWidgetPositionForm(FPositionForm).UpdateInfo;end;
procedure TWidgetManager.ShowPositionTools;
var C:TClockInstance;R:TRect;X,Y:Integer;
begin
  C:=PositionModel;if C=nil then Exit;if FPositionForm=nil then FPositionForm:=TWidgetPositionForm.CreatePosition(Self);UpdatePositionInfo;
  R:=WorkAreaAt(Types.Point(C.X,C.Y));X:=C.X;Y:=C.Y+140;
  if FHostOverride<>0 then begin GetWindowRect(FHostOverride,R);X:=R.Left+20;Y:=R.Top+480;end
  else begin if Y+FPositionForm.Height>R.Bottom then Y:=C.Y-FPositionForm.Height-12;X:=EnsureRange(X,R.Left,Max(R.Left,R.Right-FPositionForm.Width));Y:=EnsureRange(Y,R.Top,Max(R.Top,R.Bottom-FPositionForm.Height));end;
  FPositionForm.SetBounds(X,Y,FPositionForm.Width,FPositionForm.Height);
  if FHostOverride<>0 then begin FPositionForm.ShowInTaskbar:=stNever;SetWindowLongPtrW(FPositionForm.Handle,GWL_EXSTYLE,GetWindowLongPtrW(FPositionForm.Handle,GWL_EXSTYLE)or WS_EX_NOACTIVATE);FPositionForm.Show;end
  else begin FPositionForm.Show;FPositionForm.BringToFront;FPositionForm.SetFocus;end;
end;
procedure TWidgetManager.EndPositionAdjustment(Commit:Boolean);
var C:TClockInstance;I:Integer;W:TDesktopWidget;
begin
  if FPositionSnapshot.ID=''then Exit;C:=PositionModel;
  if C<>nil then begin
    for I:=0 to FWindows.Count-1 do begin W:=TDesktopWidget(FWindows[I]);if W.Model=C then begin W.FDragging:=False;W.FPhysicalDrag:=False;W.FAdjusting:=False;if GetCapture=W.FWindow then Windows.ReleaseCapture;end;end;
    if not Commit then begin C.X:=FPositionSnapshot.X;C.Y:=FPositionSnapshot.Y;C.Monitor:=FPositionSnapshot.Monitor;C.Enabled:=FPositionSnapshot.Enabled;end;
    C.Locked:=FPositionSnapshot.Locked;C.ClickThrough:=FPositionSnapshot.ClickThrough;
  end;
  FPositionSnapshot.ID:='';if FPositionForm<>nil then FPositionForm.Hide;
  try Refresh;Save;except on E:Exception do FError:=E.Message;end;
end;
Function TWidgetManager.WindowFor(C:TClockInstance): HWND;

Var I: Integer;
Begin
  Result := 0;
  For I:=0 To FWindows.Count-1 Do
    If TDesktopWidget(FWindows[I]).Model=C Then Exit(TDesktopWidget(FWindows[I]).FWindow);
End;
Procedure TWidgetManager.Adjust(C:TClockInstance);
var I:Integer;W:TDesktopWidget;
begin
  if C=nil then Exit;
  if FPositionSnapshot.ID=C.ID then begin ShowPositionTools;Exit;end;
  EndPositionAdjustment(False);
  FPositionSnapshot.ID:=C.ID;FPositionSnapshot.X:=C.X;FPositionSnapshot.Y:=C.Y;FPositionSnapshot.Monitor:=C.Monitor;
  FPositionSnapshot.Enabled:=C.Enabled;FPositionSnapshot.Locked:=C.Locked;FPositionSnapshot.ClickThrough:=C.ClickThrough;
  C.Enabled:=True;Refresh;
  for I:=0 to FWindows.Count-1 do begin W:=TDesktopWidget(FWindows[I]);if W.Model=C then begin W.FAdjusting:=True;W.Update(True);ShowPositionTools;Exit;end;end;
  EndPositionAdjustment(False);
end;
Procedure TWidgetManager.MoveToMonitor(C:TClockInstance;Index,Corner:Integer);

Var R: TRect;
  W,H: Integer;
  DX,DY: UINT;
  M: TMonitor;
Begin
  C.Monitor := EnsureRange(Index,0,Screen.MonitorCount-1);
  M := Screen.Monitors[C.Monitor];
  R := M.WorkareaRect;
  DX := 96;
  DY := 96;
  MonitorDPI(M.Handle,0,DX,DY);
  WidgetDimensions(C.TemplateIndex,W,H);
  W := Round(W*C.Scale/100*DX/96);
  H := Round(H*C.Scale/100*DY/96);
  Case Corner Of
    0:
       Begin
         C.X := R.Left+20;
         C.Y := R.Top+20;
       End;
    1:
       Begin
         C.X := R.Right-W-20;
         C.Y := R.Top+20;
       End;
    2:
       Begin
         C.X := R.Left+20;
         C.Y := R.Bottom-H-20;
       End;
    3:
       Begin
         C.X := R.Right-W-20;
         C.Y := R.Bottom-H-20;
       End;
  End;
  C.X := EnsureRange(C.X,R.Left,Max(R.Left,R.Right-W));
  C.Y := EnsureRange(C.Y,R.Top,Max(R.Top,R.Bottom-H));
End;
Procedure TWidgetManager.Configure(C:TClockInstance);
Begin
  FSelected := C;
  If Assigned(FOnConfigure)Then FOnConfigure(Self);
End;
Procedure TWidgetManager.Popup(W:TDesktopWidget);

Var P: TPoint;
Begin
  FSelected := W.Model;
  FMenu.Items[1].Checked := FSelected.Locked;
  FMenu.Items[2].Checked := FSelected.ClickThrough;
  FMenu.Items[3].Visible := FSelected.TemplateIndex In[14..19];
  FMenu.Items[4].Visible := FMenu.Items[3].Visible;
  GetCursorPos(P);
  FMenu.PopUp(P.X,P.Y);
End;
Procedure TWidgetManager.MenuClick(Sender:TObject);
Begin
  If FSelected=Nil Then Exit;
  Case TMenuItem(Sender).Tag Of
    0: Configure(FSelected);
    1: FSelected.Locked := Not FSelected.Locked;
    2: FSelected.ClickThrough := Not FSelected.ClickThrough;
    3: FSelected.ToggleTimer;
    4: FSelected.ResetTimer;
    5: FSelected.Enabled := False;
  End;
  Save;
  Refresh;
End;
End.
