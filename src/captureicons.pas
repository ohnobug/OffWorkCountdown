Unit CaptureIcons;
{$mode objfpc}{$H+}

Interface

Uses Classes, Types, Windows, Math, Graphics, Buttons;

Type
  TCaptureIconButton = Class(TSpeedButton)
    Private
      FKind: Integer;
      FBaseColor,FGlyphInk: TColor;
      FTextButton: Boolean;
    Protected
      Procedure Paint;
      override;
    Public
      constructor Create(AOwner:TComponent);
      override;
      property Kind: Integer read FKind write FKind;
      property BaseColor: TColor read FBaseColor write FBaseColor;
      property GlyphInk: TColor read FGlyphInk write FGlyphInk;
      property TextButton: Boolean read FTextButton write FTextButton;
  End;
Procedure DrawCaptureIcon(Target:TCanvas; Const Bounds:TRect; Kind:Integer; Ink,Background:TColor);

Implementation
Procedure DrawCaptureIcon(Target:TCanvas; Const Bounds:TRect; Kind:Integer; Ink,Background:TColor);

Var B: TBitmap;
  C: TCanvas;
  I,J,OldMode: Integer;
Procedure Line(X,Y,EX,EY:Integer);
Begin
  C.Line(X*4,Y*4,EX*4,EY*4);
End;
Procedure Box(L,T,R,D:Integer);
Begin
  C.Rectangle(L*4,T*4,R*4,D*4);
End;
Begin
  B := TBitmap.Create;
  Try
    B.SetSize(96,96);
    C := B.Canvas;
    C.Brush.Color := Background;
    C.FillRect(0,0,96,96);
    C.Pen.Color := Ink;
    C.Pen.Width := 7;
    C.Brush.Style := bsClear;
    Case Kind Of
      0:
         Begin
           Line(4,12,20,12);
           Line(12,4,12,20);
           Line(4,12,8,8);
           Line(4,12,8,16);
           Line(20,12,16,8);
           Line(20,12,16,16);
           Line(12,4,8,8);
           Line(12,4,16,8);
           Line(12,20,8,16);
           Line(12,20,16,16);
         End;
      1: C.RoundRect(4*4,5*4,20*4,19*4,8,8);
      2: C.Ellipse(4*4,4*4,20*4,20*4);
      3:
         Begin
           Line(5,19,19,5);
           Line(10,5,19,5);
           Line(19,5,19,14);
         End;
      4:
         Begin
           C.Polygon([Types.Point(80,16),Types.Point(68,8),Types.Point(20,56),Types.Point(12,80),Types.Point(36,72)]);
           Line(7,13,12,18);
           Line(3,21,21,21);
         End;
      5:
         Begin
           C.Polygon([Types.Point(48,16),Types.Point(80,48),Types.Point(48,80),Types.Point(16,48)]);
           Line(7,18,12,21);
           C.Pen.Color := $00BDE9A6;
           C.Pen.Width := 12;
           Line(3,22,20,22);
         End;
      6:
         Begin
           For I:=0 To 2 Do
             For J:=0 To 2 Do
               Begin
                 C.Brush.Style := bsSolid;
                 If (I+J)Mod 2=0 Then C.Brush.Color := Ink
                 Else C.Brush.Color := $00837463;
                 C.Pen.Style := psClear;
                 Box(4+I*6,4+J*6,9+I*6,9+J*6);
               End;
         End;
      7:
         Begin
           Line(4,5,20,5);
           Line(12,5,12,20);
           Line(8,20,16,20);
         End;
      8:
         Begin
           C.Polygon([Types.Point(12,56),Types.Point(52,16),Types.Point(84,48),Types.Point(52,80),Types.Point(36,80)]);
           Line(8,11,16,19);
           Line(10,21,21,21);
         End;
      9:
         Begin
           C.Arc(5*4,7*4,21*4,21*4,20*4,18*4,6*4,9*4);
           Line(5,4,5,11);
           Line(5,11,12,11);
         End;
      10:
          Begin
            C.Arc(3*4,7*4,19*4,21*4,18*4,9*4,4*4,18*4);
            Line(19,4,19,11);
            Line(19,11,12,11);
          End;
      11:
          Begin
            C.Brush.Style := bsSolid;
            C.Brush.Color := Ink;
            C.Ellipse(4*4,4*4,20*4,20*4);
          End;
      12:
          Begin
            Box(3,5,17,19);
            Line(17,9,22,6);
            Line(22,6,22,18);
            Line(22,18,17,15);
          End;
      13:
          Begin
            Box(3,6,21,19);
            C.Ellipse(8*4,8*4,16*4,16*4);
            Line(6,6,8,3);
            Line(8,3,16,3);
            Line(16,3,18,6);
          End;
      14:
          Begin
            C.Ellipse(9*4,9*4,15*4,15*4);
            C.Arc(4*4,4*4,20*4,20*4,17*4,5*4,17*4,19*4);
            C.Arc(1*4,1*4,23*4,23*4,19*4,2*4,19*4,22*4);
          End;
      15:
          Begin
            C.Ellipse(3*4,3*4,21*4,21*4);
            Line(12,6,12,12);
            Line(12,12,17,15);
          End;
      16:
          Begin
            Box(2,5,22,19);
            Line(6,9,8,9);
            Line(11,9,13,9);
            Line(16,9,18,9);
            Line(6,13,8,13);
            Line(11,13,13,13);
            Line(16,13,18,13);
            Line(7,16,17,16);
          End;
      17:
          Begin
            Line(4,6,20,6);
            Line(4,12,20,12);
            Line(4,18,20,18);
          End;
      18:
          Begin
            Line(3,9,3,3);
            Line(3,3,9,3);
            Line(15,3,21,3);
            Line(21,3,21,9);
            Line(21,15,21,21);
            Line(21,21,15,21);
            Line(9,21,3,21);
            Line(3,21,3,15);
          End;
      19:
          Begin
            Box(3,5,21,19);
            Box(8,9,16,15);
          End;
      20:
          Begin
            C.Polygon([Types.Point(48,12),Types.Point(20,52),Types.Point(20,72),Types.Point(48,88),Types.Point(76,72),
            Types.Point(76,52)]);
          End;
      21:
          Begin
            Line(9,5,9,19);
            Line(15,5,15,19);
          End;
      22: C.Polygon([Types.Point(28,16),Types.Point(80,48),Types.Point(28,80)]);
      23: Box(6,6,18,18);
      24:
          Begin
            Line(6,6,18,18);
            Line(18,6,6,18);
          End;
      25:
          Begin
            Box(3,4,21,17);
            Line(8,21,16,21);
            Line(12,17,12,21);
          End;
      26: Line(5,19,19,5);
      27:
          Begin
            C.Ellipse(3*4,3*4,21*4,21*4);
            Line(10,10,12,8);
            Line(12,8,12,17);
          End;
      28:
          Begin
            Line(4,6,20,6);
            Box(7,6,17,21);
            Line(9,3,15,3);
            Line(10,10,10,17);
            Line(14,10,14,17);
          End;
      29: C.Polygon([Types.Point(20,12),Types.Point(76,52),Types.Point(48,56),Types.Point(36,84)]);
    End;
    OldMode := SetStretchBltMode(Target.Handle,HALFTONE);
    Try
      Target.CopyRect(Bounds,C,Types.Rect(0,0,96,96));
    Finally
      SetStretchBltMode(Target.Handle,OldMode);
End;
Finally
  B.Free;
End;
End;
Procedure TCaptureIconButton.Paint;

Var Background,Ink: TColor;
  S: Integer;
Begin
  Background := FBaseColor;
  Ink := $00E8DED2;
  If Down Then
    Begin
      Background := $00BA7C47;
      Ink := $00F4EDE7;
    End
  Else If MouseInControl Then
         Begin
           Background := $00BA7C47;
           If FKind=24 Then Background := $00453CC4;
         End;
  If Not Enabled Then Ink := $00756857;
  If Tag>=100 Then Ink := Font.Color;
  If FGlyphInk<>clNone Then Ink := FGlyphInk;
  Canvas.Brush.Color := FBaseColor;
  Canvas.FillRect(ClientRect);
  Canvas.Pen.Style := psClear;
  Canvas.Brush.Color := Background;
  Canvas.RoundRect(1,1,Width-1,Height-1,10,10);
  S := Max(10,Round(Height*0.68));
  If FTextButton Then
    Begin
      DrawCaptureIcon(Canvas,Types.Rect(Max(2,Height Div 7),(Height-S)div 2,Max(2,Height Div 7)+S,(Height+S)div 2),FKind
      ,Ink,Background);
      Canvas.Font.Assign(Font);
      Canvas.Font.Color := $f4ede7;
      Canvas.Brush.Style := bsClear;
      Canvas.TextOut(S+Max(6,Height Div 3),(Height-Canvas.TextHeight(Caption))div 2,Caption);
      Canvas.Brush.Style := bsSolid;
    End
  Else DrawCaptureIcon(Canvas,Types.Rect((Width-S)div 2,(Height-S)div 2,(Width+S)div 2,(Height+S)div 2),FKind,Ink,
    Background);
End;
constructor TCaptureIconButton.Create(AOwner:TComponent);
Begin
  inherited;
  FBaseColor := $00251B11;
  FGlyphInk := clNone;
  Flat := True;
End;
End.
