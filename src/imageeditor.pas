unit ImageEditor;
{$mode objfpc}{$H+}{$codepage utf8}
interface
uses Classes, SysUtils, Math, Windows, Types, Graphics, FPImage, IntfGraphics;
type
  TAnnotationTool=(atMove,atRectangle,atEllipse,atArrow,atPen,atHighlight,atMosaic,atText,atEraser);
  TImageEditSnapshot=class
    Image,Base:TBitmap;
    Viewport:TRect;
    constructor Create(Current,Original:TBitmap;const SourceViewport:TRect);
    destructor Destroy; override;
  end;
  TImageEditor=class
  private
    FImage,FBase,FBefore:TBitmap;
    FUndo,FRedo:TList;
    FPoints:array of TPoint;
    FStart,FLast:TPoint;
    FTool:TAnnotationTool;
    FStroke:Boolean;
    FColor:TColor;
    FWidth:Integer;
    FViewport:TRect;
    FRevision:QWord;
    procedure ClearHistory(List:TList);
    procedure PushUndo;
    procedure DrawShape(const P:TPoint; Final:Boolean);
    procedure EraseLine(const A,B:TPoint);
    procedure Highlight;
    procedure Mosaic(const R:TRect);
  public
    constructor Create(Image:TBitmap);
    destructor Destroy; override;
    procedure BeginStroke(Tool:TAnnotationTool; const P:TPoint);
    procedure MoveStroke(const P:TPoint);
    procedure EndStroke(const P:TPoint);
    procedure AddText(const P:TPoint; const Text:string);
    procedure Undo;
    procedure Redo;
    procedure Transform(Kind:Integer);
    procedure Replace(Image:TBitmap);
    procedure SetSourceOrigin(const Origin:TPoint);
    function ReframePreview(NewBase:TBitmap;const NewViewport:TRect):TBitmap;
    procedure Reframe(NewBase:TBitmap;const NewViewport:TRect);
    function CanUndo:Boolean;
    function CanRedo:Boolean;
    property Bitmap:TBitmap read FImage;
    property Color:TColor read FColor write FColor;
    property LineWidth:Integer read FWidth write FWidth;
    property Viewport:TRect read FViewport;
    property Revision:QWord read FRevision;
  end;
implementation
function BlendImage(DC:HDC; X,Y,W,H:Integer; SrcDC:HDC; SX,SY,SW,SH:Integer;
  Blend:BLENDFUNCTION):BOOL; stdcall; external 'msimg32.dll' name 'AlphaBlend';
constructor TImageEditSnapshot.Create(Current,Original:TBitmap;const SourceViewport:TRect);
begin inherited Create; Image:=TBitmap.Create; Base:=TBitmap.Create; Image.Assign(Current); Base.Assign(Original);Viewport:=SourceViewport;end;
destructor TImageEditSnapshot.Destroy;
begin Image.Free; Base.Free; inherited Destroy; end;
constructor TImageEditor.Create(Image:TBitmap);
begin
  inherited Create; FImage:=TBitmap.Create; FBase:=TBitmap.Create; FBefore:=TBitmap.Create;
  FImage.Assign(Image); FBase.Assign(FImage);
  FUndo:=TList.Create; FRedo:=TList.Create; FColor:=$00284DFF; FWidth:=3;
  FViewport:=Types.Rect(0,0,Image.Width,Image.Height);
end;
destructor TImageEditor.Destroy;
begin ClearHistory(FUndo); ClearHistory(FRedo); FUndo.Free; FRedo.Free; FImage.Free; FBase.Free; FBefore.Free; inherited Destroy; end;
procedure TImageEditor.ClearHistory(List:TList);
var I:Integer;
begin for I:=0 to List.Count-1 do TObject(List[I]).Free; List.Clear; end;
procedure TImageEditor.PushUndo;
var Limit:Integer;
begin
  Inc(FRevision);
  FUndo.Add(TImageEditSnapshot.Create(FImage,FBase,FViewport)); ClearHistory(FRedo);
  Limit:=Max(1,Min(20,(64*1024*1024) div Max(1,Int64(FImage.Width)*FImage.Height*6)));
  while FUndo.Count>Limit do begin TObject(FUndo[0]).Free; FUndo.Delete(0); end;
end;
function TImageEditor.CanUndo:Boolean;
begin Result:=FUndo.Count>0; end;
function TImageEditor.CanRedo:Boolean;
begin Result:=FRedo.Count>0; end;
procedure TImageEditor.Undo;
var S:TImageEditSnapshot;
begin
  if not CanUndo then Exit;
  Inc(FRevision);
  FRedo.Add(TImageEditSnapshot.Create(FImage,FBase,FViewport)); S:=TImageEditSnapshot(FUndo.Last); FUndo.Delete(FUndo.Count-1);
  FImage.Assign(S.Image); FBase.Assign(S.Base);FViewport:=S.Viewport;S.Free;
end;
procedure TImageEditor.Redo;
var S:TImageEditSnapshot;
begin
  if not CanRedo then Exit;
  Inc(FRevision);
  FUndo.Add(TImageEditSnapshot.Create(FImage,FBase,FViewport)); S:=TImageEditSnapshot(FRedo.Last); FRedo.Delete(FRedo.Count-1);
  FImage.Assign(S.Image); FBase.Assign(S.Base);FViewport:=S.Viewport;S.Free;
end;
procedure TImageEditor.BeginStroke(Tool:TAnnotationTool; const P:TPoint);
begin
  if Tool in [atMove,atText] then Exit;
  PushUndo; FTool:=Tool; FStart:=P; FLast:=P; FBefore.Assign(FImage); FStroke:=True;
  SetLength(FPoints,1); FPoints[0]:=P;
end;
procedure TImageEditor.EraseLine(const A,B:TPoint);
var I,N,X,Y,Radius:Integer; R:TRect;
begin
  N:=Max(1,Max(Abs(B.X-A.X),Abs(B.Y-A.Y))); Radius:=Max(5,FWidth*3);
  for I:=0 to N do
  begin
    X:=A.X+(B.X-A.X)*I div N; Y:=A.Y+(B.Y-A.Y)*I div N;
    R:=Types.Rect(Max(0,X-Radius),Max(0,Y-Radius),Min(FImage.Width,X+Radius+1),Min(FImage.Height,Y+Radius+1));
    if (R.Right>R.Left)and(R.Bottom>R.Top) then FImage.Canvas.CopyRect(R,FBase.Canvas,R);
  end;
end;
procedure TImageEditor.Highlight;
var I,Saved:Integer; Solid:TBitmap; Blend:BLENDFUNCTION; DC:HDC; Pen:HPEN;
begin
  FImage.Clear; FImage.SetSize(FBefore.Width,FBefore.Height); FImage.Canvas.Draw(0,0,FBefore);
  DC:=FImage.Canvas.Handle; Saved:=SaveDC(DC); Solid:=TBitmap.Create;
  try
    Solid.SetSize(1,1); Solid.Canvas.Pixels[0,0]:=FColor;
    Pen:=CreatePen(PS_SOLID,Max(12,FWidth*5),ColorToRGB(FColor)); SelectObject(DC,Pen);
    Windows.BeginPath(DC); MoveToEx(DC,FPoints[0].X,FPoints[0].Y,nil);
    Windows.LineTo(DC,FPoints[0].X+1,FPoints[0].Y);
    for I:=1 to High(FPoints) do Windows.LineTo(DC,FPoints[I].X,FPoints[I].Y);
    Windows.EndPath(DC);
    if not WidenPath(DC) then RaiseLastOSError;
    if not SelectClipPath(DC,RGN_COPY) then RaiseLastOSError;
    Blend.BlendOp:=AC_SRC_OVER; Blend.BlendFlags:=0; Blend.SourceConstantAlpha:=85; Blend.AlphaFormat:=0;
    BlendImage(DC,0,0,FImage.Width,FImage.Height,Solid.Canvas.Handle,0,0,1,1,Blend);
  finally RestoreDC(DC,Saved); DeleteObject(Pen); Solid.Free; end;
end;
procedure TImageEditor.Mosaic(const R:TRect);
var X,Y,S:Integer; Area,B:TRect; C:TColor;
begin
  Area:=Types.Rect(Max(0,R.Left),Max(0,R.Top),Min(FImage.Width,R.Right),Min(FImage.Height,R.Bottom));
  S:=Max(8,FWidth*4); Y:=Area.Top;
  while Y<Area.Bottom do
  begin
    X:=Area.Left;
    while X<Area.Right do
    begin
      B:=Types.Rect(X,Y,Min(Area.Right,X+S),Min(Area.Bottom,Y+S));
      C:=FBefore.Canvas.Pixels[(B.Left+B.Right-1)div 2,(B.Top+B.Bottom-1)div 2];
      FImage.Canvas.Brush.Style:=bsSolid; FImage.Canvas.Brush.Color:=C; FImage.Canvas.FillRect(B);
      Inc(X,S);
    end;
    Inc(Y,S);
  end;
end;
procedure TImageEditor.DrawShape(const P:TPoint; Final:Boolean);
var R:TRect; Angle,Length:Double; Tip:TPoint;
begin
  FImage.Assign(FBefore); R:=Types.Rect(Min(FStart.X,P.X),Min(FStart.Y,P.Y),Max(FStart.X,P.X),Max(FStart.Y,P.Y));
  FImage.Canvas.Pen.Color:=FColor; FImage.Canvas.Pen.Width:=FWidth;
  FImage.Canvas.Pen.Style:=psSolid; FImage.Canvas.Brush.Style:=bsClear;
  case FTool of
    atRectangle:FImage.Canvas.Rectangle(R);
    atEllipse:FImage.Canvas.Ellipse(R);
    atArrow:begin
      FImage.Canvas.Line(FStart,P); Angle:=ArcTan2(P.Y-FStart.Y,P.X-FStart.X); Length:=12+FWidth*2;
      Tip:=Types.Point(P.X-Round(Length*Cos(Angle-Pi/6)),P.Y-Round(Length*Sin(Angle-Pi/6))); FImage.Canvas.Line(P,Tip);
      Tip:=Types.Point(P.X-Round(Length*Cos(Angle+Pi/6)),P.Y-Round(Length*Sin(Angle+Pi/6))); FImage.Canvas.Line(P,Tip);
    end;
    atMosaic:if Final then Mosaic(R) else begin FImage.Canvas.Pen.Style:=psDash; FImage.Canvas.Rectangle(R); end;
  end;
  FImage.Canvas.Brush.Style:=bsSolid;
end;
procedure TImageEditor.MoveStroke(const P:TPoint);
begin
  if not FStroke then Exit;
  case FTool of
    atPen:begin
      FImage.Canvas.Pen.Color:=FColor; FImage.Canvas.Pen.Width:=FWidth; FImage.Canvas.Pen.Style:=psSolid;
      if (FLast.X=P.X)and(FLast.Y=P.Y) then FImage.Canvas.Line(P.X,P.Y,P.X+1,P.Y)
      else FImage.Canvas.Line(FLast,P);
    end;
    atEraser:EraseLine(FLast,P);
    atHighlight:begin SetLength(FPoints,Length(FPoints)+1); FPoints[High(FPoints)]:=P; Highlight; end;
    else DrawShape(P,False);
  end;
  FLast:=P;
end;
procedure TImageEditor.EndStroke(const P:TPoint);
begin
  if not FStroke then Exit;
  MoveStroke(P); if FTool=atMosaic then DrawShape(P,True); FStroke:=False;
end;
procedure TImageEditor.AddText(const P:TPoint; const Text:string);
begin
  if Trim(Text)='' then Exit; PushUndo;
  FImage.Canvas.Font.Name:='Microsoft YaHei UI'; FImage.Canvas.Font.Size:=Max(14,FWidth*5);
  FImage.Canvas.Font.Color:=FColor; FImage.Canvas.Brush.Style:=bsClear;
  FImage.Canvas.TextOut(P.X,P.Y,Text); FImage.Canvas.Brush.Style:=bsSolid;
end;
procedure ApplyTransform(Image:TBitmap; Kind:Integer);
var Source,Dest:TLazIntfImage; X,Y,DX,DY:Integer; C:TFPColor; V:Word;
begin
  Source:=Image.CreateIntfImage; Dest:=TLazIntfImage.Create(0,0);
  try
    Dest.DataDescription:=Source.DataDescription;
    if Kind=0 then Dest.SetSize(Source.Height,Source.Width) else Dest.SetSize(Source.Width,Source.Height);
    for Y:=0 to Source.Height-1 do for X:=0 to Source.Width-1 do
    begin
      DX:=X; DY:=Y; C:=Source.Colors[X,Y];
      case Kind of
        0:begin DX:=Source.Height-1-Y; DY:=X; end;
        1:DX:=Source.Width-1-X;
        2:DY:=Source.Height-1-Y;
        3:begin
          V:=(LongWord(C.Red)*30+LongWord(C.Green)*59+LongWord(C.Blue)*11)div 100;
          C.Red:=V; C.Green:=V; C.Blue:=V;
        end;
      end;
      Dest.Colors[DX,DY]:=C;
    end;
    Image.LoadFromIntfImage(Dest);
  finally Source.Free; Dest.Free; end;
end;
procedure TImageEditor.Transform(Kind:Integer);
begin PushUndo; ApplyTransform(FImage,Kind); ApplyTransform(FBase,Kind);FViewport.Right:=FViewport.Left+FImage.Width;FViewport.Bottom:=FViewport.Top+FImage.Height;end;
procedure TImageEditor.Replace(Image:TBitmap);
begin PushUndo; FImage.Assign(Image); FBase.Assign(FImage);FViewport.Right:=FViewport.Left+FImage.Width;FViewport.Bottom:=FViewport.Top+FImage.Height;end;
procedure TImageEditor.SetSourceOrigin(const Origin:TPoint);
begin FViewport:=Types.Rect(Origin.X,Origin.Y,Origin.X+FImage.Width,Origin.Y+FImage.Height);end;
procedure CopyViewportOverlap(Dest:TBitmap;const DestViewport:TRect;Source:TBitmap;const SourceViewport:TRect);
var Shared,FromRect,ToRect:TRect;
begin
 if not IntersectRect(Shared,SourceViewport,DestViewport)then Exit;
 FromRect:=Shared;OffsetRect(FromRect,-SourceViewport.Left,-SourceViewport.Top);
 ToRect:=Shared;OffsetRect(ToRect,-DestViewport.Left,-DestViewport.Top);
 Dest.Canvas.CopyRect(ToRect,Source.Canvas,FromRect);
end;
function TImageEditor.ReframePreview(NewBase:TBitmap;const NewViewport:TRect):TBitmap;
begin
 if(NewBase=nil)or(NewBase.Width<>NewViewport.Right-NewViewport.Left)or(NewBase.Height<>NewViewport.Bottom-NewViewport.Top)then raise Exception.Create('Invalid screenshot viewport');
 Result:=TBitmap.Create;
 try
  Result.SetSize(NewBase.Width,NewBase.Height);Result.Canvas.Draw(0,0,NewBase);
  // Keep exact existing edited pixels in the overlap; expose new frozen source
  // pixels at the expanded edges. This is a pixel crop, never a bitmap zoom.
  CopyViewportOverlap(Result,NewViewport,FImage,FViewport);
 except Result.Free;raise;end;
end;
procedure TImageEditor.Reframe(NewBase:TBitmap;const NewViewport:TRect);
var Image,Clean:TBitmap;
begin
 Image:=ReframePreview(NewBase,NewViewport);Clean:=TBitmap.Create;
 try
  Clean.SetSize(NewBase.Width,NewBase.Height);Clean.Canvas.Draw(0,0,NewBase);
  // The eraser also retains an already transformed clean base in the overlap.
  CopyViewportOverlap(Clean,NewViewport,FBase,FViewport);
  PushUndo;FImage.Assign(Image);FBase.Assign(Clean);FViewport:=NewViewport;
 finally Clean.Free;Image.Free;end;
end;
end.
