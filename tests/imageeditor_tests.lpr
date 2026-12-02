program ImageEditorTests;
{$mode objfpc}{$H+}
uses Interfaces, Forms, SysUtils, Types, Windows, Graphics, ImageEditor, ImageShadow, PixelInspector;
var B:Graphics.TBitmap; E:TImageEditor; C:TColor; I,Count:Integer; S:TImageShadow; R:TRect;
procedure Check(Value:Boolean; const Name:string);
begin Inc(Count); if not Value then begin WriteLn('FAIL: '+Name); Flush(Output); Halt(1); end; WriteLn('PASS: '+Name); end;
procedure Stroke(Tool:TAnnotationTool; X,Y,EX,EY:Integer);
begin E.BeginStroke(Tool,Types.Point(X,Y)); E.MoveStroke(Types.Point(EX,EY)); E.EndStroke(Types.Point(EX,EY)); end;
begin
  Application.Initialize; B:=Graphics.TBitmap.Create; B.SetSize(100,80);
  B.Canvas.Brush.Color:=clWhite; B.Canvas.FillRect(0,0,100,80); E:=TImageEditor.Create(B);
  try
    E.Color:=clRed; E.LineWidth:=3; Stroke(atRectangle,10,10,60,60);
    Check(E.Bitmap.Canvas.Pixels[10,30]=clRed,'rectangle annotation changes outline');
    Check(E.Bitmap.Canvas.Pixels[30,30]=clWhite,'rectangle interior preserves source');
    E.Undo; Check((E.Bitmap.Canvas.Pixels[10,30]=clWhite)and E.CanRedo,'undo restores original pixels');
    E.Redo; Check(E.Bitmap.Canvas.Pixels[10,30]=clRed,'redo restores annotation');
    Stroke(atEraser,10,20,10,40); Check(E.Bitmap.Canvas.Pixels[10,30]=clWhite,'eraser restores source pixels');
    E.Undo; Check(E.Bitmap.Canvas.Pixels[10,30]=clRed,'eraser is undoable'); E.Undo;
    Stroke(atPen,5,40,80,40); Check(E.Bitmap.Canvas.Pixels[40,40]=clRed,'freehand pen draws');
    Check(not E.CanRedo,'new stroke discards redo branch'); E.Undo;
    E.Color:=clBlue; Stroke(atHighlight,10,40,80,40); C:=ColorToRGB(E.Bitmap.Canvas.Pixels[40,40]);
    Check((C<>ColorToRGB(clWhite))and(C<>ColorToRGB(clBlue)),'highlighter blends with source');
    E.Undo; Check(E.Bitmap.Canvas.Pixels[40,40]=clWhite,'highlight undo restores source brightness');
    Check(B.Canvas.Pixels[40,40]=clWhite,'native highlight blending does not mutate original bitmap');
    E.AddText(Types.Point(10,10),'A'); Check(E.CanUndo,'text annotation can be undone'); E.Undo;
    for I:=0 to 99 do begin B.Canvas.Pen.Color:=RGB(I*2,0,0); B.Canvas.Line(I,0,I,80); end;
    E.Replace(B); Stroke(atMosaic,0,0,48,48);
    Check(E.Bitmap.Canvas.Pixels[2,2]=E.Bitmap.Canvas.Pixels[8,2],'mosaic groups source pixels');
    E.Undo; Check(E.Bitmap.Canvas.Pixels[2,2]<>E.Bitmap.Canvas.Pixels[8,2],'mosaic undo restores detail');
    B.SetSize(3,2); B.Canvas.Brush.Color:=clWhite; B.Canvas.FillRect(0,0,3,2);
    B.Canvas.Pixels[0,0]:=clRed; B.Canvas.Pixels[2,1]:=clBlue; E.Replace(B);
    E.Transform(0); Check((E.Bitmap.Width=2)and(E.Bitmap.Height=3)and(E.Bitmap.Canvas.Pixels[1,0]=clRed)and(E.Bitmap.Canvas.Pixels[0,2]=clBlue),'rotate preserves exact pixel mapping');
    E.Undo; E.Transform(1); Check(E.Bitmap.Canvas.Pixels[2,0]=clRed,'horizontal flip preserves edge pixel');
    E.Undo; E.Transform(2); Check(E.Bitmap.Canvas.Pixels[0,1]=clRed,'vertical flip preserves edge pixel');
    E.Undo; E.Transform(3); C:=ColorToRGB(E.Bitmap.Canvas.Pixels[0,0]);
    Check((GetRValue(C)=GetGValue(C))and(GetGValue(C)=GetBValue(C)),'grayscale equalizes channels');
    Check((ShadowAlpha(1)>ShadowAlpha(5))and(ShadowAlpha(5)>ShadowAlpha(11))and(ShadowAlpha(12)=0),'shadow fades smoothly to transparent');
    Check(PixelColorText(RGB(29,60,90),False)='29, 60, 90','pixel inspector formats RGB');
    Check(UpperCase(PixelColorText(RGB(29,60,90),True))='#1D3C5A','pixel inspector formats HEX');
    Check(PixelPosition(Types.Point(1259,323),Types.Rect(-1920,0,1920,1080))='(-661, 323)','pixel inspector preserves negative monitor coordinates');
    S:=TImageShadow.Create(0);
    try
      R:=Types.Rect(100,100,300,240); S.Update(R);
      Check((GetWindowLongPtr(S.Handle,GWL_EXSTYLE)and(WS_EX_LAYERED or WS_EX_TRANSPARENT or WS_EX_NOACTIVATE))=(WS_EX_LAYERED or WS_EX_TRANSPARENT or WS_EX_NOACTIVATE),'shadow is layered, click-through and nonactivating');
      GetWindowRect(S.Handle,R); Check((R.Left=88)and(R.Top=88)and(R.Right=312)and(R.Bottom=252),'shadow stays outside image bounds');
      S.SetVisible(False); Check(not IsWindowVisible(S.Handle),'shadow can be hidden');
    finally S.Free; end;
  finally E.Free; B.Free; end;
  WriteLn('PASS: ',Count,' image editing and shadow checks');
end.
