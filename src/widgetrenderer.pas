
Unit WidgetRenderer;
{$mode objfpc}{$H+}{$codepage utf8}

Interface

Uses Classes,SysUtils,Math,Types,Graphics,DateUtils,WidgetModel,WorkClock;
Procedure RenderWidget(C:TCanvas;Const R:TRect;M:TClockInstance;Const T:TClockTemplate;UTC:TDateTime;Transparent:Boolean=False;Coverage:Boolean=False);
Procedure WidgetDimensions(TemplateIndex:Integer;out W,H:Integer);

Implementation
Procedure WidgetDimensions(TemplateIndex:Integer;out W,H:Integer);
Begin
  If (TemplateIndex=1)Or(TemplateIndex>=24)Or(TemplateIndex=15)Then
    Begin
      W := 220;
      H := 220;
    End
  Else
    Begin
      W := 300;
      H := 180;
      If TemplateIndex In[8,11,14,16,17]Then H := 130;
      If TemplateIndex In[21,22]Then H := 210;
    End;
End;
Procedure RenderWidget(C:TCanvas;Const R:TRect;M:TClockInstance;Const T:TClockTemplate;UTC:TDateTime;Transparent:Boolean;Coverage:Boolean);

Const BG: array[0..11] Of TColor = ($2b2115,$fbfdfd,$e5f1f7,$edf5f8,$b6d9e9,$ffffff,$1c1917,$ffffff,$2b2518,$ffffff,$502d12,$f7efe8);
  FG: array[0..11] Of TColor = ($e8e2d7,$4b3726,$303b49,$252c34,$253749,$2a2018,$7ec4e4,$4a3627,$dff8d7,$7d6752,$ffead8,$4b3524);
  Roman: array[0..11] Of string = ('XII','I','II','III','IV','V','VI','VII','VIII','IX','X','XI');
  Chinese: array[0..11] Of string = ('十二','一','二','三','四','五','六','七','八','九','十',
                                     '十一');
  Week: array[1..7] Of string = ('一','二','三','四','五','六','日');

Var W,H,I,J,K,V,Face,Rad,CX,CY,HH,NN,SS,MS,DayN,First,Days: Integer;
  Ink,Back,Muted,Accent,Tick: TColor;
  DT,Z: TDateTime;
  A,Frac: Double;
  S,Value,City: string;
  Info: TShiftInfo;
  E: QWord;
  P: array[0..3] Of TPoint;
Function X(N:Double): Integer;
Begin
  Result := R.Left+Round(N*W/300);
End;
Function Y(N:Double): Integer;
Begin
  Result := R.Top+Round(N*H/180);
End;
Procedure Text(Const S:String;PX,PY,Size:Double;Color:TColor;Center:Boolean=False);

Var TX: Integer;
Begin
  C.Font.Name := M.Font;
  C.Font.Height := -Max(8,Round(Size*Min(W/300,H/180)));
  C.Font.Color := Color;
  C.Font.Style := [];
  C.Brush.Style := bsClear;
  TX := X(PX);
  If Center Then TX := TX-C.TextWidth(S)Div 2;
  C.TextOut(TX,Y(PY),S);
  C.Brush.Style := bsSolid;
End;
Procedure Box(X1,Y1,X2,Y2:Double;Color:TColor;Rounded:Boolean=True);
Begin
  C.Pen.Style := psClear;
  C.Brush.Color := Color;
  If Rounded Then C.RoundRect(X(X1),Y(Y1),X(X2),Y(Y2),Max(3,W Div 28),Max(3,H Div 18))
  Else C.FillRect(X(X1),Y(Y1),X(X2),Y(Y2));
  C.Pen.Style := psSolid;
End;
Procedure Line(X1,Y1,X2,Y2:Double;Color:TColor;Size:Integer=1);
Begin
  C.Pen.Color := Color;
  C.Pen.Width := Max(1,Round(Size*W/300));
  C.Line(X(X1),Y(Y1),X(X2),Y(Y2));
  C.Pen.Width := 1;
End;
Procedure Bar(Progress:Double;PY:Double);
Begin
  Box(20,PY,280,PY+5,Muted);
  Box(20,PY,20+260*EnsureRange(Progress,0.0,1.0),PY+5,Accent);
End;
Procedure Dial(DCX,DCY,Radius:Integer;Hour,Minute,Second:Double;Style:Integer);

Var Q,Outer,Inner,NR,XX,YY,HandInk: Integer;
  Angle: Double;
  Numeral: string;
Procedure Hand(Angle,Len:Double;Width:Integer;Color:TColor);
Begin
  C.Pen.Color := Color;
  C.Pen.Width := Max(1,Width);
  Angle := Angle-Pi/2;
  C.Line(DCX,DCY,DCX+Round(Cos(Angle)*Len),DCY+Round(Sin(Angle)*Len));
End;
Begin
  C.Brush.Color := Back;
  if Transparent and(Style=9)then C.Brush.Style:=bsClear;
  C.Pen.Color := Muted;
  C.Pen.Width := 1;
  C.Ellipse(DCX-Radius,DCY-Radius,DCX+Radius,DCY+Radius);
  C.Brush.Style:=bsSolid;
  If Style=11 Then
    Begin
      C.Brush.Color := Accent;
      C.Pen.Style := psClear;
      C.Pie(DCX-Radius+2,DCY-Radius+2,DCX+Radius-2,DCY+Radius-2,DCX,DCY-Radius,DCX,DCY+Radius);
      C.Pen.Style := psSolid;
    End;
  If M.Ticks Then For Q:=0 To 59 Do
                    Begin
                      Angle := Q*Pi/30-Pi/2;
                      Outer := Round(Radius*0.9);
                      If Q Mod 5=0 Then Inner := Round(Radius*0.79)
                      Else Inner := Round(Radius*0.85);
                      C.Pen.Color := Muted;
                      If Q Mod 5=0 Then C.Pen.Color := Ink;
                      C.Pen.Width := 1+Ord((Style In[5,8])And(Q Mod 5=0));
                      C.Line(DCX+Round(Cos(Angle)*Inner),DCY+Round(Sin(Angle)*Inner),DCX+Round(Cos(Angle)*
                      Outer),DCY+Round(Sin(Angle)*Outer));
                    End;
  If (Style In[1,2,3,4,6,8,10])Then For Q:=0 To 11 Do
                                      Begin
                                        Angle := Q*Pi/6-Pi/2;
                                        NR := Round(Radius*0.64);
                                        Numeral := IntToStr(Q);
                                        If Q=0 Then Numeral := '12';
                                        If Style=2 Then Numeral := Chinese[Q];
                                        If Style=3 Then Numeral := Roman[Q];
                                        C.Font.Name := M.Font;
                                        C.Font.Height := -Max(9,Radius Div 7);
                                        C.Font.Color := Ink;
                                        C.Brush.Style := bsClear;
                                        XX := DCX+Round(Cos(Angle)*NR);
                                        YY := DCY+Round(Sin(Angle)*NR);
                                        C.TextOut(XX-C.TextWidth(Numeral)div 2,YY-C.TextHeight(Numeral)div 2,
                                        Numeral);
                                        C.Brush.Style := bsSolid;
                                      End;
  HandInk:=Ink;if Coverage then HandInk:=clWhite else if M.HandColor<>''then if not TryStrToInt(M.HandColor,HandInk)then HandInk:=Ink;
  Hand((Hour+Minute/60)*Pi/6,Radius*0.46,Max(2,Radius Div 22),HandInk);
  Hand((Minute+Second/60)*Pi/30,Radius*0.70,Max(1,Radius Div 32),HandInk);
  If M.Seconds Then Hand(Second*Pi/30,Radius*0.82,Max(1,Radius Div 60),Accent);
  C.Pen.Style := psClear;
  C.Brush.Color := Accent;
  Q := Max(2,Radius Div 30);
  C.Ellipse(DCX-Q,DCY-Q,DCX+Q,DCY+Q);
  C.Pen.Style := psSolid;
  C.Pen.Width := 1;
End;
Procedure Ring(Progress:Double;RX,RY,RR:Double);

Var Q,N: Integer;
  Angle: Double;
Begin
  N := Round(120*EnsureRange(Progress,0.0,1.0));
  For Q:=0 To 119 Do
    Begin
      Angle := Q*Pi/60-Pi/2;
      If Q<N Then C.Pen.Color := Accent
      Else C.Pen.Color := Muted;
      C.Pen.Width := Max(2,W Div 65);
      C.Line(X(RX+Cos(Angle)*RR),Y(RY+Sin(Angle)*RR),X(RX+Cos(Angle+0.035)*RR),Y(RY+Sin(Angle+0.035)*RR));
    End;
  C.Pen.Width := 1;
End;
Procedure LED(Const Digits:String);

Const Seg: array[0..9] Of Byte = ($3f,$06,$5b,$4f,$66,$6d,$7d,$07,$7f,$6f);

Var Q,N,BX,J: Integer;
Begin
  For Q:=1 To Length(Digits) Do
    Begin
      BX := 15+(Q-1)*34;
      If Digits[Q]=':'Then
        Begin
          Box(BX+8,70,BX+12,74,Accent,False);
          Box(BX+8,89,BX+12,93,Accent,False);
          Continue;
        End;
      N := Ord(Digits[Q])-48;
      If (N<0)Or(N>9)Then Continue;
      For J:=0 To 6 Do
        Begin
          If (Seg[N]And(1 shl J))<>0 Then Tick := Accent
          Else Tick := $302b24;
          Case J Of
            0: Box(BX+4,53,BX+24,57,Tick,False);
            1: Box(BX+24,58,BX+28,78,Tick,False);
            2: Box(BX+24,83,BX+28,104,Tick,False);
            3: Box(BX+4,104,BX+24,108,Tick,False);
            4: Box(BX,83,BX+4,104,Tick,False);
            5: Box(BX,58,BX+4,78,Tick,False);
            6: Box(BX+4,78,BX+24,82,Tick,False);
          End;
        End;
    End;
End;
Begin
  W := R.Right-R.Left;
  H := R.Bottom-R.Top;
  If (W<1)Or(H<1)Then Exit;
  Ink := $4b3726;
  Back := clWhite;
  Muted := $d9dfe7;
  Accent := M.Accent;
  Face := M.TemplateIndex-24;
  If Face>=0 Then
    Begin
      Ink := FG[Face];
      Back := BG[Face];
    End;
  If M.Theme=2 Then
    Begin
      Back := $302317;
      Ink := $ffefe5;
      Muted := $685340;
    End
  Else If M.Theme=1 Then
         Begin
           Back := clWhite;
           Ink := $4b3524;
           Muted := $d8c9bd;
         End;
  If M.TemplateIndex In[3,7]Then
    Begin
      Back := $201711;
      Ink := $eef5ff;
      Muted := $392d20;
    End;
  if Transparent and(M.TemplateIndex=33)then begin
    Back:=clBlack;C.Brush.Style:=bsSolid;C.Brush.Color:=clBlack;C.FillRect(R);
    if Coverage then begin Ink:=clWhite;Muted:=clWhite;Accent:=clWhite;end;
  end;
  C.Brush.Color := Back;
  C.Pen.Color := Muted;
  C.Pen.Width := 1;
  if not(Transparent and(M.TemplateIndex=33))then C.RoundRect(R.Left,R.Top,R.Right-1,R.Bottom-1,Max(6,W Div 25),Max(6,H Div 18));
  DT := ZoneTime(M.Zone,UTC);
  HH := HourOf(DT);
  NN := MinuteOf(DT);
  SS := SecondOf(DT);
  MS := MilliSecondOf(DT);
  S := 'hh:nn';
  If M.Seconds Then S := S+':ss';
  If Not M.Format24 Then S := S+' am/pm';
  Value := FormatDateTime(S,DT);
  If Face>=0 Then
    Begin
      Dial(R.Left+W Div 2,R.Top+H Div 2,Min(W,H)div 2-8,HH,NN,SS+MS/1000,Face);
      Exit;
    End;
  Case M.TemplateIndex Of
    0:
       Begin
         Text(Value,150,62,42,Ink,True);
         Text(FormatDateTime('mm月dd日',DT)+'  周'+Week[DayOfTheWeek(DT)],150,116,13,$8a7764,True);
       End;
    1: Dial(R.Left+W Div 2,R.Top+H Div 2,Min(W,H)div 2-10,HH,NN,SS+MS/1000,0);
    2:
       Begin
         K := 3;
         If Not M.Seconds Then K := 2;
         V := HH;
         If Not M.Format24 Then
           Begin
             V := HH Mod 12;
             If V=0 Then V := 12;
           End;
         For I:=0 To K-1 Do
           Begin
             Box(16+I*276/K,44,16+(I+1)*276/K-10,128,$3b2b20);
             S := Format('%.2d',[V]);
             If I=1 Then S := Format('%.2d',[NN]);
             If I=2 Then S := Format('%.2d',[SS]);
             Text(S,16+(I+0.5)*276/K-5,58,42,clWhite,True);
             Line(20+I*276/K,86,12+(I+1)*276/K,86,$55412e);
           End;
         If Not M.Format24 Then Text(FormatDateTime('am/pm',DT),150,140,12,Ink,True);
       End;
    3:
       Begin
         V := HH;
         If Not M.Format24 Then
           Begin
             V := HH Mod 12;
             If V=0 Then V := 12;
           End;
         S := Format('%.2d:%.2d',[V,NN]);
         If M.Seconds Then S := S+Format(':%.2d',[SS]);
         LED(S);
       End;
    4:
       Begin
         Ring((SS+MS/1000)/60,150,90,72);
         Text(FormatDateTime('hh:nn',DT),150,73,29,Ink,True);
       End;
    5:
       Begin
         Text(FormatDateTime('mmmm',DT),24,20,16,Accent);
         Text(IntToStr(DayOf(DT)),24,47,62,Ink);
         Text(FormatDateTime('yyyy',DT),190,30,14,$8a7764);
         Text(Value,190,93,22,Ink,True);
         Text('星期'+Week[DayOfTheWeek(DT)],190,124,14,$8a7764,True);
       End;
    6:
       Begin
         Text(Value,150,64,36,Ink,True);
         Line(80,116,220,116,Accent);
       End;
    7:
       Begin
         Text(Value,151,63,42,$8b573b,True);
         Text(Value,150,62,42,Accent,True);
         Text(FormatDateTime('yyyy / mm / dd',DT),150,122,13,Ink,True);
       End;
    8..13:
           Begin
             Info := CalculateSchedule(DT,M.Schedule);
             S := CountdownText(Info.RemainingSeconds);
             If M.TemplateIndex=8 Then S := CountdownText(Info.RemainingMilliseconds Div 1000);
             If M.Title<>''Then Text(M.Title,20,14,12,Accent);
             Case M.TemplateIndex Of
               8:
                  Begin
                    Text(S,20,49,43,Ink);
                    If M.Seconds Then Text('.'+Format('%.3d',[Info.RemainingMilliseconds Mod 1000]),245,90,15,
                      Accent);
                  End;
               9:
                  Begin
                    Text(FormatFloat('0%',Info.Progress*100),150,45,38,Ink,True);
                    Bar(Info.Progress,108);
                    Text(S,150,127,18,$8a7764,True);
                  End;
               10:
                   Begin
                     Ring(Info.Progress,150,90,70);
                     Text(S,150,76,26,Ink,True);
                   End;
               11:
                   Begin
                     Text(M.IncomeLabel,20,24,14,$8a7764);
                     Text(M.Currency+MoneyText(Info.IncomeCents),20,64,43,Accent);
                   End;
               12:
                   Begin
                     Text(S,20,29,40,Ink);
                     Box(20,90,280,129,$f7f4ee);
                     Text(M.IncomeLabel,30,101,13,$8a7764);
                     Text(M.Currency+MoneyText(Info.IncomeCents),210,96,25,Accent,True);
                     Bar(Info.Progress,144);
                   End;
               13:
                   Begin
                     Text(FormatDateTime('yyyy年m月',DT),20,10,14,Ink);
                     First := DayOfTheWeek(StartOfTheMonth(DT))-1;
                     Days := DaysInMonth(DT);
                     For I:=1 To Days Do
                       Begin
                         J := First+I-1;
                         K := (DayOfTheWeek(EncodeDate(YearOf(DT),MonthOf(DT),I))-1);
                         Tick := $8a7764;
                         If (M.Schedule.WorkDaysMask And(1 shl K))<>0 Then Tick := Ink;
                         If I=DayOf(DT)Then Box(18+(J Mod 7)*38,40+(J Div 7)*22,48+(J Mod 7)*38,61+(J Div 7)*
                           22,$fce9df);
                         Text(IntToStr(I),32+(J Mod 7)*38,42+(J Div 7)*22,12,Tick,True);
                       End;
                   End;
             End;
             If M.TemplateIndex In[8,11]Then
               Begin
                 Text(M.StartLabel+' '+MinuteText(M.Schedule.StartMinute),20,143,12,$8a7764);
                 Text(M.EndLabel+' '+MinuteText(M.Schedule.EndMinute),210,143,12,$8a7764);
               End;
           End;
    14..19:
            Begin
              E := M.Elapsed;
              If M.TemplateIndex>=17 Then E := M.Remaining;
              S := CountdownText(E Div 1000);
              Case M.TemplateIndex Of
                14:
                    Begin
                      Text(S,150,48,42,Ink,True);
                      Text('秒表',150,120,12,Accent,True);
                    End;
                15:
                    Begin
                      Dial(R.Left+W Div 2,R.Top+H Div 2,Min(W,H)div 2-12,(E Div 60000)mod 12,(E Div 1000)mod
                      60,(E Mod 60000)/1000,1);
                      Text(IntToStr(E Div 60000)+' min',150,121,12,Accent,True);
                    End;
                16:
                    Begin
                      Text(S,125,48,37,Ink,True);
                      Text('.'+Format('%.3d',[E Mod 1000]),259,85,19,Accent,True);
                    End;
                17:
                    Begin
                      Text(S,150,50,43,Ink,True);
                      Bar(E/M.DurationMS,132);
                    End;
                18:
                    Begin
                      Ring(E/M.DurationMS,150,90,70);
                      If E<3600000 Then S := Copy(S,4,5);
                      Text(S,150,70,29,Ink,True);
                      Text('专注',150,109,12,Accent,True);
                    End;
                19:
                    Begin
                      Line(100,25,200,25,Ink,3);
                      Line(100,155,200,155,Ink,3);
                      P[0] := Point(X(107),Y(31));
                      P[1] := Point(X(193),Y(31));
                      P[2] := Point(X(153),Y(90));
                      P[3] := Point(X(107),Y(31));
                      C.Brush.Color := Muted;
                      C.Pen.Color := Ink;
                      C.Polygon(P);
                      P[0] := Point(X(153),Y(90));
                      P[1] := Point(X(107),Y(149));
                      P[2] := Point(X(193),Y(149));
                      P[3] := Point(X(153),Y(90));
                      C.Polygon(P);
                      Frac := 1-E/M.DurationMS;
                      Box(115,145-Frac*35,185,148,Accent,False);
                      Line(150,91,150,144,Accent);
                      If E<3600000 Then S := Copy(S,4,5);
                      Text(S,150,158,11,Ink,True);
                    End;
              End;
            End;
    20..23:
            Begin
              K := M.CityCount;
              If M.TemplateIndex=21 Then K := 3;
              If M.TemplateIndex=23 Then K := 2;
              For I:=0 To K-1 Do
                Begin
                  Z := ZoneTime(M.Zones[I],UTC);
                  City := M.Zones[I];
                  For J:=0 To High(ZoneKeys) Do
                    If ZoneKeys[J]=M.Zones[I]Then City := ZoneNames[J];
                  If M.TemplateIndex=23 Then
                    Begin
                      Dial(X(77+I*146),Y(92),Min(W Div 5,H Div 3),HourOf(Z),MinuteOf(Z),SecondOf(Z),0);
                      Text(City,77+I*146,149,12,Ink,True);
                    End
                  Else
                    Begin
                      V := 18+I*(148 Div K);
                      Text(City,20,V,12,$8a7764);
                      Text(FormatDateTime(S,Z),186,V,24,Ink,True);
                      If I<K-1 Then Line(20,V+32,280,V+32,Muted);
                    End;
                End;
            End;
  End;
End;
End.
