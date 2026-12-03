
Program ClockDesignTests;
{$mode objfpc}{$H+}{$codepage utf8}
{$R ../app.res}

Uses Interfaces,Forms,Classes,SysUtils,Types,Windows,Graphics,DateUtils,
WidgetModel,WidgetRenderer,AlphaWidgetRaster,ClockZoneTime;

Type TPixel = packed Record
  B,G,R,A: Byte;
End;
TPixels = array[0..$7FFFFFF] Of TPixel;
PPixels = ^TPixels;

Const FacePalette: array[0..11] Of DWORD = ($15212b,$fdfdfb,$f7f1e5,$f8f5ed,$e9d9b6,$ffffff,$17191c,$ffffff,$18252b,0,$122d50,$e8eff7);

Var C: TClockCollection;
  M: TClockInstance;
  Sheet,Face: TBitmap;
  PNG: TPortableNetworkGraphic;
  Raster: TAlphaWidgetRaster;
  P: PPixels;
  Base: string;
  I,J,W,H,X,Y,Checks,Clear,Visible: Integer;
  UTC: TDateTime;
  Actual,Expected: TDateTime;
  Color: TColor;
  BluePixels,GoldPixels: Integer;
Procedure Check(OK:Boolean;Const S:String);
Begin
  Inc(Checks);
  If Not OK Then raise Exception.Create(S);
  WriteLn('PASS ',S);
End;
Procedure Save(Const Name:String);
Begin
  PNG.Assign(Sheet);
  PNG.SaveToFile(Base+'\'+Name+'.png');
End;
Procedure Seed(Model:TClockInstance);
Begin
  Model.Zone := 'China Standard Time';
  Model.Title := '';
  Model.EndLabel := '下班';
  Model.IncomeLabel := '收入';
  Model.Currency := '¥';
  Model.Schedule.StartMinute := 570;
  Model.Schedule.EndMinute := 1140;
  Model.Schedule.MorningMinutes := 180;
  Model.Schedule.AfternoonMinutes := 300;
  Model.Schedule.WorkDaysMask := 31;
  Model.Schedule.DailyPayCents := 10000;
  Model.AccumulatedMS := 83000;
  Model.DurationMS := 25*60000;
  Model.Running := False;
End;
Begin
  Application.Initialize;
  Base := ExpandFileName('lib\clock-design-parity');
  ForceDirectories(Base);
  ForceDirectories(Base+'\config');
  SetEnvironmentVariable('LOCALAPPDATA',PChar(Base+'\config'));
  C := TClockCollection.Create;
  Sheet := TBitmap.Create;
  Face := TBitmap.Create;
  PNG := TPortableNetworkGraphic.Create;
  Try
    UTC := EncodeDateTime(2026,12,3,8,30,15,0);
    Sheet.SetSize(1086,792);
    Sheet.Canvas.Brush.Color := clWhite;
    Sheet.Canvas.FillRect(0,0,1086,792);
    For I:=0 To 35 Do
      Begin
        M := TClockInstance.Create(I);
        Try
          Seed(M);
          WidgetDimensions(I,W,H);
          Check((W=125)and(((I<24)and(H=70))or((I>=24)and(H=112))),Format('template %d CSS desktop dimensions',[I]));
          X := (I Mod 6)*181;
          Y := (I Div 6)*132;
          Face.SetSize(171,112);
          RenderWidget(Face.Canvas,Types.Rect(0,0,171,112),M,C.Template(I),UTC,False,False,wcLibrary,96);
          Sheet.Canvas.Draw(X+5,Y+20,Face);
          Sheet.Canvas.Font.Name := 'Segoe UI';
          Sheet.Canvas.Font.Height := -10;
          Sheet.Canvas.Font.Color := clBlack;
          Sheet.Canvas.TextOut(X+5,Y+3,Format('%d %s',[I,C.Template(I).Name]));
          Raster := TAlphaWidgetRaster.Create(W,H);
          Try
            Raster.Render(M,C.Template(I),UTC);
            P := PPixels(Raster.Pixels);
            Clear := 0;
            Visible := 0;
            For J:=0 To W*H-1 Do
              Begin
                If P^[J].A=0 Then Inc(Clear)
                Else Inc(Visible);
                If (P^[J].R>P^[J].A)Or(P^[J].G>P^[J].A)Or(P^[J].B>P^[J].A)Then
                  raise Exception.CreateFmt('template %d non-premultiplied pixel %d: %d,%d,%d alpha%d',[I,J,P^[J].R,P^[J].G,P^[J].B,P^[J].A]);
              End;
            Check((Clear>W*H Div 6)and(Visible>30),Format('template %d has true transparent exterior and visible ink',[I]));
            Check(P^[0].A=0,Format('template %d desktop corner alpha zero',[I]));
            If I>=24 Then
              Begin
                J := 72*W+48;
                If I=33 Then Check(P^[J].A=0,'outline has no synthetic face fill')
                Else Check((P^[J].A=255)and(P^[J].R=(FacePalette[I-24]shr 16))and
                  (P^[J].G=((FacePalette[I-24]shr 8)and $ff))and(P^[J].B=(FacePalette[I-24]And $ff)),
                  Format('round template %d uses its reference face colour',[I]));
              End;
          Finally
            Raster.Free;
      End;
  Finally
    M.Free;
End;
End;
Save('native-library-36');
Sheet.SetSize(1176,1068);
Sheet.Canvas.Brush.Color := clWhite;
Sheet.Canvas.FillRect(0,0,1176,1068);
For I:=0 To 35 Do
  Begin
    M := TClockInstance.Create(I);
    Try
      Seed(M);
      Face.SetSize(186,158);
      RenderWidget(Face.Canvas,Types.Rect(0,0,186,158),M,C.Template(I),UTC,False,False,wcConfiguration,96);
      X := (I Mod 6)*196;
      Y := (I Div 6)*178;
      Sheet.Canvas.Draw(X+5,Y+20,Face);
      Sheet.Canvas.Font.Name := 'Segoe UI';
      Sheet.Canvas.Font.Height := -10;
      Sheet.Canvas.Font.Color := clBlack;
      Sheet.Canvas.TextOut(X+5,Y+3,Format('%d %s',[I,C.Template(I).Name]));
    Finally
      M.Free;
  End;
End;
Save('native-configuration-36');
Check((ClockCitySlots(20) = 2)and(ClockCitySlots(21) = 3)and(ClockCitySlots(22) = 4)and(ClockCitySlots(23) = 2),'world styles use exact reference city counts');
For I:=0 To High(ZoneKeys) Do
  For J:=0 To 1 Do
    Begin
      UTC := EncodeDateTime(2026,1+J*6,1,12,35,48,123);
      Actual := ClockLocalTime(ZoneKeys[I],UTC);
      Expected := ZoneTime(ZoneKeys[I],UTC);
      Check(Abs(Actual-Expected)<1/MSecsPerDay,Format('cached zone %d preserves seasonal and millisecond conversion %d',[I,J]));
    End;
UTC := EncodeDateTime(2026,12,3,8,30,15,0);
M := TClockInstance.Create(19);
Try
  Seed(M);
  Face.SetSize(171,70);
  RenderWidget(Face.Canvas,Types.Rect(0,0,171,70),M,C.Template(19),UTC);
  BluePixels := 0;
  GoldPixels := 0;
  For Y:=0 To 34 Do
    For X:=65 To 105 Do
      Begin
        Color := ColorToRGB(Face.Canvas.Pixels[X,Y]);
        If (GetBValue(Color)>GetRValue(Color)+15)And(GetBValue(Color)>150)Then Inc(BluePixels);
        If (GetRValue(Color)>GetBValue(Color)+30)And(GetRValue(Color)>180)Then Inc(GoldPixels);
      End;
  Check((BluePixels>10)and(GoldPixels>10),'hourglass uses the reference colour glyph, not a monochrome symbol');
Finally
  M.Free;
End;
For I:=0 To 2 Do
  Begin
    Sheet.SetSize(186*(I+2)div 2,158*(I+2)div 2);
    M := TClockInstance.Create(25);
    Try
      Seed(M);
      RenderWidget(Sheet.Canvas,Types.Rect(0,0,Sheet.Width,Sheet.Height),M,C.Template(25),UTC,False,False,wcConfiguration,96*(I+2)div 2);
      Save('native-config-'+IntToStr(100+I*50));
      Check(ColorToRGB(Sheet.Canvas.Pixels[Sheet.Width Div 2,Sheet.Height Div 2+Sheet.Height Div 5])<>clWhite,'configuration 150px face scales with DPI');
    Finally
      M.Free;
  End;
End;
WriteLn('PASS ',Checks,' clock design and pixel-alpha checks');
Except
  on E: Exception Do
        Begin
          WriteLn('FAIL ',E.ClassName,': ',E.Message);
          Halt(1);
        End;
End;
PNG.Free;
Face.Free;
Sheet.Free;
C.Free;
End.
