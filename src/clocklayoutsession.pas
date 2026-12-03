unit ClockLayoutSession;
{$mode objfpc}{$H+}{$codepage utf8}
interface
uses Classes,SysUtils,Types,Math,Contnrs,fpjson,WidgetModel,WidgetRenderer;
type
  TClockLayoutMonitor=record
    Bounds,WorkArea:TRect;
    DPI:Integer;
    Primary:Boolean;
  end;
  TClockLayoutMonitors=array of TClockLayoutMonitor;
  TClockLayoutState=record X,Y,Monitor,Scale:Integer;Enabled:Boolean;end;
  // Owns only cloned instances. Opening, dragging and cancelling never mutate Source.
  TClockLayoutSession=class
  private
    FSource:TClockCollection;FItems:TObjectList;
    FOriginal:array of TClockLayoutState;
  public
    constructor Create(Source:TClockCollection);
    destructor Destroy;override;
    function Count:Integer;
    function Item(Index:Integer):TClockInstance;
    function Find(const ID:string):TClockInstance;
    procedure Commit;
    property Source:TClockCollection read FSource;
  end;
function ClockLayoutBounds(M:TClockInstance;const Mon:TClockLayoutMonitor):TRect;
function ClockLayoutClamp(const Position:TPoint;Width,Height:Integer;const Area:TRect):TPoint;
function ClockLayoutSnapshot(M:TClockInstance):TClockLayoutState;
function ClockLayoutResize(const Start:TClockLayoutState;TemplateIndex,Corner,DeltaX,DeltaY:Integer;const Mon:TClockLayoutMonitor):TClockLayoutState;
procedure MoveClockToLayoutMonitor(M:TClockInstance;const FromMon,ToMon:TClockLayoutMonitor;Index:Integer);
implementation
constructor TClockLayoutSession.Create(Source:TClockCollection);
var I:Integer;M,C:TClockInstance;O:TJSONObject;
begin
  inherited Create;FSource:=Source;FItems:=TObjectList.Create(True);
  if Source=nil then Exit;
  SetLength(FOriginal,Source.Count);
  for I:=0 to Source.Count-1 do begin
    M:=Source.Item(I);C:=TClockInstance.Create(M.TemplateIndex);FItems.Add(C);
    O:=M.JSON;try C.Load(O);finally O.Free;end;
    C.Running:=M.Running;C.StartedAt:=M.StartedAt;C.AccumulatedMS:=M.AccumulatedMS;
    FOriginal[I]:=ClockLayoutSnapshot(M);
  end;
end;
destructor TClockLayoutSession.Destroy;begin FItems.Free;inherited;end;
function TClockLayoutSession.Count:Integer;begin Result:=FItems.Count;end;
function TClockLayoutSession.Item(Index:Integer):TClockInstance;begin Result:=TClockInstance(FItems[Index]);end;
function TClockLayoutSession.Find(const ID:string):TClockInstance;
var I:Integer;
begin Result:=nil;for I:=0 to Count-1 do if Item(I).ID=ID then Exit(Item(I));end;
procedure TClockLayoutSession.Commit;
var I,J:Integer;C,D:TClockInstance;O:TClockLayoutState;
begin
  if FSource=nil then Exit;
  for I:=0 to Count-1 do begin
    C:=Item(I);D:=nil;for J:=0 to FSource.Count-1 do if FSource.Item(J).ID=C.ID then begin D:=FSource.Item(J);Break;end;
    // A removed source instance is never recreated, and unrelated live fields are never replaced.
    if D=nil then Continue;O:=FOriginal[I];
    if(C.X<>O.X)or(C.Y<>O.Y)or(C.Monitor<>O.Monitor)then begin D.X:=C.X;D.Y:=C.Y;D.Monitor:=C.Monitor;end;
    if C.Scale<>O.Scale then D.Scale:=C.Scale;
    if C.Enabled<>O.Enabled then D.Enabled:=C.Enabled;
  end;
end;
function ClockLayoutBounds(M:TClockInstance;const Mon:TClockLayoutMonitor):TRect;
var W,H:Integer;
begin
  WidgetDimensions(M.TemplateIndex,W,H);W:=Round(W*M.Scale/100*Math.Max(96,Mon.DPI)/96);H:=Round(H*M.Scale/100*Math.Max(96,Mon.DPI)/96);
  Result:=Types.Rect(M.X-Mon.Bounds.Left,M.Y-Mon.Bounds.Top,M.X-Mon.Bounds.Left+W,M.Y-Mon.Bounds.Top+H);
end;
function ClockLayoutClamp(const Position:TPoint;Width,Height:Integer;const Area:TRect):TPoint;
begin
  Result.X:=EnsureRange(Position.X,Area.Left,Math.Max(Area.Left,Area.Right-Width));
  Result.Y:=EnsureRange(Position.Y,Area.Top,Math.Max(Area.Top,Area.Bottom-Height));
end;
function ClockLayoutSnapshot(M:TClockInstance):TClockLayoutState;
begin Result.X:=M.X;Result.Y:=M.Y;Result.Monitor:=M.Monitor;Result.Scale:=M.Scale;Result.Enabled:=M.Enabled;end;
function ClockLayoutResize(const Start:TClockLayoutState;TemplateIndex,Corner,DeltaX,DeltaY:Integer;const Mon:TClockLayoutMonitor):TClockLayoutState;
var BaseW,BaseH,W,H,NewW,NewH,AnchorX,AnchorY,AvailableW,AvailableH,MaxScale:Integer;
  UnitW,UnitH,XChange,YChange,Factor:Double;P:TPoint;
begin
  Result:=Start;if not(Corner in[0..3])then Exit;
  WidgetDimensions(TemplateIndex,BaseW,BaseH);
  UnitW:=BaseW*Math.Max(96,Mon.DPI)/9600;UnitH:=BaseH*Math.Max(96,Mon.DPI)/9600;
  W:=Round(UnitW*Start.Scale);H:=Round(UnitH*Start.Scale);
  AnchorX:=Start.X;AnchorY:=Start.Y;
  if Corner in[0,3]then Inc(AnchorX,W);
  if Corner in[0,1]then Inc(AnchorY,H);
  XChange:=DeltaX/Math.Max(1,W);if Corner in[0,3]then XChange:=-XChange;
  YChange:=DeltaY/Math.Max(1,H);if Corner in[0,1]then YChange:=-YChange;
  if Abs(XChange)>=Abs(YChange)then Factor:=1+XChange else Factor:=1+YChange;
  if Corner in[0,3]then AvailableW:=AnchorX-Mon.WorkArea.Left else AvailableW:=Mon.WorkArea.Right-AnchorX;
  if Corner in[0,1]then AvailableH:=AnchorY-Mon.WorkArea.Top else AvailableH:=Mon.WorkArea.Bottom-AnchorY;
  MaxScale:=Math.Max(60,Math.Min(200,Floor(Math.Min(AvailableW/UnitW,AvailableH/UnitH))));
  Result.Scale:=EnsureRange(Round(Start.Scale*Factor),60,MaxScale);
  NewW:=Round(UnitW*Result.Scale);NewH:=Round(UnitH*Result.Scale);
  Result.X:=AnchorX;Result.Y:=AnchorY;
  if Corner in[0,3]then Dec(Result.X,NewW);
  if Corner in[0,1]then Dec(Result.Y,NewH);
  P:=ClockLayoutClamp(Types.Point(Result.X,Result.Y),NewW,NewH,Mon.WorkArea);Result.X:=P.X;Result.Y:=P.Y;
end;
procedure MoveClockToLayoutMonitor(M:TClockInstance;const FromMon,ToMon:TClockLayoutMonitor;Index:Integer);
var P:TPoint;R:TRect;NX,NY:Double;
begin
  NX:=(M.X-FromMon.WorkArea.Left)/Math.Max(1,FromMon.WorkArea.Right-FromMon.WorkArea.Left);
  NY:=(M.Y-FromMon.WorkArea.Top)/Math.Max(1,FromMon.WorkArea.Bottom-FromMon.WorkArea.Top);
  M.Monitor:=Index;R:=ClockLayoutBounds(M,ToMon);
  P:=ClockLayoutClamp(Types.Point(ToMon.WorkArea.Left+Round(NX*(ToMon.WorkArea.Right-ToMon.WorkArea.Left)),ToMon.WorkArea.Top+Round(NY*(ToMon.WorkArea.Bottom-ToMon.WorkArea.Top))),R.Right-R.Left,R.Bottom-R.Top,ToMon.WorkArea);
  M.X:=P.X;M.Y:=P.Y;
end;
end.
