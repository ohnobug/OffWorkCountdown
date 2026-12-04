
Program V16Probe;
{$mode objfpc}{$H+}{$codepage utf8}
{$R ../app.res}

Uses Interfaces,Forms,SysUtils,Classes,Types,Math,Windows,Graphics,Controls,StdCtrls,LMessages,SettingsDialog,
AppConfig,V16ScrollBox,V16Pages,
DesktopServices,WidgetModel,WidgetRenderer,V16Storage,NativeShare,CursorThemes,fpjson,TypInfo,TestWindowIsolation,
ToolsConfig,ConfigStore,RecordingLibrary,WinMediaFoundation;

type TControlAccess=class(TControl)
  public property Font;
end;
TDemoMovie=class(TThread)
  public Path,ErrorText:string;
  protected procedure Execute;override;
end;
procedure TDemoMovie.Execute;
var Writer:TMFVideoWriter;Pixels:array of DWORD;K,N:Integer;
begin
  try
    MFThreadStartup;
    try
      SetLength(Pixels,320*180);Writer:=TMFVideoWriter.Create(Path,320,180,10,500000);
      try
        for K:=0 to 9 do begin for N:=0 to High(Pixels)do Pixels[N]:=$00306090+DWORD(K shl 16);Writer.WriteRGB32(@Pixels[0],Length(Pixels)*4,Int64(K)*1000000,1000000);end;
        Writer.Finish;
      finally Writer.Free;end;
    finally MFThreadShutdown;end;
  except on E:Exception do ErrorText:=E.Message;end;
end;

Var Settings: TClockSettingsForm;
  Nav: TListBox;
  I,J,DPI,DPIProbeIndex: Integer;
  BottomScroll:TV16ScrollBox;
  Base: string;
  Bitmap,Sheet: TBitmap;
  PNG: TPortableNetworkGraphic;
  C: TClockInstance;
  Share: TNativeShare;
  SC: TShareConfig;
procedure SeedDemoMedia;
var Config:TDesktopToolsConfig;LibraryIndex:TRecordingLibrary;Empty:TJSONArray;
  B:TBitmap;P:TPortableNetworkGraphic;Movie:TDemoMovie;
  K:Integer;Path:string;
begin
  // Never scan the user's Pictures/Videos directories while producing docs.
  Config:=LoadToolsConfig;Config.ScreenshotDir:=Base+'\demo-screenshots';Config.RecordDir:=Base+'\demo-recordings';
  ForceDirectories(Config.ScreenshotDir);ForceDirectories(Config.RecordDir);SaveToolsConfig(Config);
  Empty:=TJSONArray.Create;try SaveConfigValue('mediaLibrary',Empty);finally Empty.Free;end;
  LibraryIndex:=TRecordingLibrary.Create(ConfigFileName);B:=TBitmap.Create;P:=TPortableNetworkGraphic.Create;
  try
    B.SetSize(640,360);
    for K:=1 to 3 do begin
      B.Canvas.Brush.Color:=RGB(30+K*15,60+K*20,100+K*25);B.Canvas.FillRect(0,0,640,360);
      Path:=Config.ScreenshotDir+'\示例截图-'+IntToStr(K)+'.png';P.Assign(B);P.SaveToFile(Path);LibraryIndex.Add(Path,0,640,360);
    end;
    Path:=Config.RecordDir+'\示例录像.mp4';Movie:=TDemoMovie.Create(True);
    try Movie.Path:=Path;Movie.Start;Movie.WaitFor;if Movie.ErrorText<>''then raise Exception.Create(Movie.ErrorText);finally Movie.Free;end;
    LibraryIndex.Add(Path,1000,320,180);
  finally P.Free;B.Free;LibraryIndex.Free;end;
end;
Procedure Check(OK:Boolean;Const S:String);
Begin
  If Not OK Then raise Exception.Create(S);
  WriteLn('PASS ',S);
End;
Procedure Render(Const Name:String);
procedure SaveGeometry;
var Root:TJSONObject;Items:TJSONArray;Data:TStringList;
  procedure Walk(P:TWinControl);
  var K:Integer;Q:TControl;Pos,Origin:TPoint;O:TJSONObject;Text:string;
  begin
    Origin:=Settings.ClientToScreen(Types.Point(0,0));
    for K:=0 to P.ControlCount-1 do begin
      Q:=P.Controls[K];if not Q.IsVisible then Continue;
      Pos:=Q.ClientToScreen(Types.Point(0,0));O:=TJSONObject.Create;
      O.Add('class',Q.ClassName);O.Add('name',Q.Name);Text:='';
      if IsPublishedProp(Q,'Caption')then Text:=GetStrProp(Q,'Caption')
      else if IsPublishedProp(Q,'Text')then Text:=GetStrProp(Q,'Text');
      O.Add('text',Text);O.Add('x',Pos.X-Origin.X);O.Add('y',Pos.Y-Origin.Y);
      O.Add('width',Q.Width);O.Add('height',Q.Height);
      O.Add('font',TControlAccess(Q).Font.Name);O.Add('fontHeight',TControlAccess(Q).Font.Height);
      Items.Add(O);if Q is TWinControl then Walk(TWinControl(Q));
    end;
  end;
begin
  Root:=TJSONObject.Create;Data:=TStringList.Create;
  try
    Root.Add('width',Settings.Width);Root.Add('height',Settings.Height);Root.Add('ppi',Settings.PixelsPerInch);
    Items:=TJSONArray.Create;Root.Add('controls',Items);Walk(Settings);
    Data.Text:=Root.FormatJSON;Data.SaveToFile(Base+'\'+Name+'.json');
  finally Data.Free;Root.Free;end;
end;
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
  Ancestor:TWinControl;
  A:TPoint;
  procedure ClipAncestors(Control:TControl;const LocalOrigin:TPoint);
  begin
    Ancestor:=Control.Parent;
    while Ancestor<>nil do begin
      A:=Ancestor.ClientToScreen(Types.Point(0,0));
      IntersectClipRect(Bitmap.Canvas.Handle,A.X-LocalOrigin.X,A.Y-LocalOrigin.Y,
        A.X-LocalOrigin.X+Ancestor.ClientWidth,A.Y-LocalOrigin.Y+Ancestor.ClientHeight);
      if Ancestor=Settings then Break;
      Ancestor:=Ancestor.Parent;
    end;
  end;
Begin
  // HWND children always sit above windowless graphic controls. Paint each
  // parent's graphics first, then its HWND children, preserving that real
  // window ordering instead of repainting all graphics over every checkbox.
  For K:=0 To P.ControlCount-1 Do
    Begin
      Q := P.Controls[K];
      If Not Q.IsVisible Then Continue;
      If Q is TGraphicControl Then
             Begin
               Pos := Q.ClientToScreen(Types.Point(0,0));
               Saved := SaveDC(Bitmap.Canvas.Handle);
               SetViewportOrgEx(Bitmap.Canvas.Handle,Pos.X-Settings.Left,Pos.Y-Settings.Top,Nil);
               IntersectClipRect(Bitmap.Canvas.Handle,0,0,Q.Width,Q.Height);
               ClipAncestors(Q,Pos);
               Q.Perform(LM_PAINT,Bitmap.Canvas.Handle,0);
               RestoreDC(Bitmap.Canvas.Handle,Saved);
             End;
    End;
  For K:=0 To P.ControlCount-1 Do begin
    Q:=P.Controls[K];if not Q.IsVisible or not(Q is TWinControl)then Continue;
    Saved:=SaveDC(Bitmap.Canvas.Handle);
    try
      Pos:=Q.ClientToScreen(Types.Point(0,0));
      ClipAncestors(Q,Types.Point(Settings.Left,Settings.Top));
      TWinControl(Q).PaintTo(Bitmap.Canvas,Pos.X-Settings.Left,Pos.Y-Settings.Top);
      PaintGraphic(TWinControl(Q));
    finally RestoreDC(Bitmap.Canvas.Handle,Saved);end;
  end;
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
  SaveGeometry;
  Settings.Hide;
End;
Begin
  Application.Initialize;HideTestApplicationWindow;
  Base := ExpandFileName('lib\tests\v16');
  ForceDirectories(Base);
  SetEnvironmentVariable('LOCALAPPDATA',PChar(Base));
  Try
  if(ParamStr(1)<>'share')and(ParamStr(1)<>'cursor')then SeedDemoMedia;
  InitializeTestDesktopServices(ParamStr(1)='cursor');HideTestApplicationWindow;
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
      if I=5 then begin
        for J:=0 to Settings.ComponentCount-1 do if Settings.Components[J]is TSharePage then begin
          with TSharePage(Settings.Components[J])do begin
            for DPIProbeIndex:=0 to ComponentCount-1 do if Components[DPIProbeIndex]is TV16ScrollBox then begin
              BottomScroll:=TV16ScrollBox(Components[DPIProbeIndex]);BottomScroll.RefreshScrollMetrics;
              BottomScroll.VertScrollBar.Position:=Max(0,BottomScroll.VertScrollBar.Range-BottomScroll.VertScrollBar.Page);
              Render('page-5-bottom-'+IntToStr(DPI));BottomScroll.VertScrollBar.Position:=0;
            end;
          end;
        end;
      end;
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
