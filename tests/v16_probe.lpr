
Program V16Probe;
{$mode objfpc}{$H+}{$codepage utf8}
{$R ../app.res}

Uses Interfaces,Forms,SysUtils,Classes,Types,Windows,Graphics,Controls,StdCtrls,LMessages,SettingsDialog,
AppConfig,
DesktopServices,WidgetModel,WidgetRenderer,V16Storage,NativeShare,CursorThemes;

Var Settings: TClockSettingsForm;
  Nav: TListBox;
  I,J,DPI: Integer;
  Base: string;
  Bitmap,Sheet: TBitmap;
  PNG: TPortableNetworkGraphic;
  C: TClockInstance;
  Share: TNativeShare;
  SC: TShareConfig;
Procedure Check(OK:Boolean;Const S:String);
Begin
  If Not OK Then raise Exception.Create(S);
  WriteLn('PASS ',S);
End;
Procedure Render(Const Name:String);
Procedure Handles(P:TWinControl);

Var K: Integer;
Begin
  P.HandleNeeded;
  For K:=0 To P.ControlCount-1 Do
    If P.Controls[K]is TWinControl Then Handles(TWinControl(P.Controls[K]));
End;
Procedure PaintGraphic(P:TWinControl);

Var K,Saved: Integer;
  Q: TControl;
  Pos: TPoint;
Begin
  For K:=0 To P.ControlCount-1 Do
    Begin
      Q := P.Controls[K];
      If Not Q.IsVisible Then Continue;
      If Q is TWinControl Then PaintGraphic(TWinControl(Q))
      Else If Q is TGraphicControl Then
             Begin
               Pos := Q.ClientToScreen(Types.Point(0,0));
               Saved := SaveDC(Bitmap.Canvas.Handle);
               SetViewportOrgEx(Bitmap.Canvas.Handle,Pos.X-Settings.Left,Pos.Y-Settings.Top,Nil);
               IntersectClipRect(Bitmap.Canvas.Handle,0,0,Q.Width,Q.Height);
               Q.Perform(LM_PAINT,Bitmap.Canvas.Handle,0);
               RestoreDC(Bitmap.Canvas.Handle,Saved);
             End;
    End;
End;
Begin
  Handles(Settings);
  Settings.Position := poDesigned;
  Settings.Left := 10000;
  Settings.Top := 10000;
  Settings.ShowInTaskbar := stNever;
  SetWindowLongPtr(Settings.Handle,GWL_EXSTYLE,GetWindowLongPtr(Settings.Handle,GWL_EXSTYLE)or
  WS_EX_NOACTIVATE);
  Settings.Visible := True;
  ShowWindow(Settings.Handle,SW_SHOWNOACTIVATE);
  Application.ProcessMessages;
  Bitmap.SetSize(Settings.Width,Settings.Height);
  Settings.PaintTo(Bitmap.Canvas,0,0);
  PaintGraphic(Settings);
  PNG.Assign(Bitmap);
  PNG.SaveToFile(Base+'\'+Name+'.png');
  Settings.Hide;
End;
Begin
  Application.Initialize;
  Base := ExpandFileName('lib\tests\v16');
  ForceDirectories(Base);
  SetEnvironmentVariable('LOCALAPPDATA',PChar(Base));
  Try
    If ParamStr(1)='share' Then
      Begin
        Share := TNativeShare.Create;
        Try
          SC.Root := Base;
          SC.Address := '127.0.0.1';
          SC.Port := 18761;
          SC.Upload := True;
          SC.Enabled := True;
          Share.Start(SC);
          WriteLn(Share.URL);
          Flush(Output);
          ReadLn;
        Finally
          Share.Stop;
          Share.Free;
      End;
    Halt(0);
End;
If ParamStr(1)='cursor' Then
  Begin
    Services.Cursors.Apply;
    WriteLn('Applied 17 cursors');
    Services.Cursors.Restore;
    WriteLn('Restored');
    StopServices;
    Halt(0);
  End;
Settings := TClockSettingsForm.CreateSettings(Nil,LoadConfig);
Bitmap := TBitmap.Create;
PNG := TPortableNetworkGraphic.Create;
Sheet := TBitmap.Create;
DPI := 96;
If TryStrToInt(ParamStr(1),DPI)Then Settings.AutoAdjustLayout(lapAutoAdjustForDPI,96,DPI,1,1)
Else DPI := 96;
Try
  Nav := Nil;
  For I:=0 To Settings.ComponentCount-1 Do
    If Settings.Components[I]is TListBox Then Nav := TListBox(Settings.Components[I]);
  Check((Nav<>Nil)and(Nav.Items.Count=10),'ten native pages');
  Check((Settings.Width=MulDiv(720,DPI,96))and(Settings.Height=MulDiv(540,DPI,96)),'logical 720 x 540 at '+
  IntToStr(DPI)+' DPI');
  For I:=0 To 9 Do
    Begin
      Nav.ItemIndex := I;
      Nav.OnSelectionChange(Nav,False);
      Render('page-'+IntToStr(I)+'-'+IntToStr(DPI));
    End;
  Sheet.SetSize(6*240,6*160);
  For I:=0 To 35 Do
    Begin
      C := TClockInstance.Create(I);
      Try
        RenderWidget(Sheet.Canvas,Types.Rect((I Mod 6)*240,(I Div 6)*160,(I Mod 6+1)*240,(I Div 6+1)*160),C,
        Services.Clocks.Collection.Template(I),UTCNow);
      Finally
        C.Free;
    End;
End;
PNG.Assign(Sheet);
PNG.SaveToFile(Base+'\clocks.png');
WriteLn('Rendered ten pages and 36 clocks');
Finally
  Settings.Free;
  Bitmap.Free;
  PNG.Free;
  Sheet.Free;
  StopServices;
End;
Except
  on E: Exception Do
        Begin
          WriteLn(E.ClassName,': ',E.Message);
          Halt(1);
        End;
End;
End.
