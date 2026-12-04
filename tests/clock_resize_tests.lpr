program ClockResizeTests;
{$mode objfpc}{$H+}{$codepage utf8}
uses SysUtils,Classes,Types,Windows,WidgetModel,ClockLayoutSession;
var C:TClockCollection;M:TClockInstance;Session:TClockLayoutSession;Mon:TClockLayoutMonitor;
  Original,Changed:TClockLayoutState;Checks,K:Integer;Base:string;
procedure Check(OK:Boolean;const S:string);
begin Inc(Checks);if not OK then raise Exception.Create(S);WriteLn('PASS ',S);end;
begin
  Base:=ExpandFileName('lib\tests\clock-resize-'+IntToStr(GetCurrentProcessId));ForceDirectories(Base);SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(Base)));
  C:=nil;Session:=nil;
  try
    try
      C:=TClockCollection.Create;while C.Count>0 do C.Remove(C.Item(0));M:=C.Add(33);M.X:=300;M.Y:=250;M.Scale:=100;M.Monitor:=0;
      Mon.Bounds:=Types.Rect(0,0,1920,1080);Mon.WorkArea:=Types.Rect(0,0,1920,1040);Mon.DPI:=96;
      Original:=ClockLayoutSnapshot(M);Changed:=ClockLayoutResize(Original,33,2,125,112,Mon);
      Check((Changed.Scale=200)and(Changed.X=300)and(Changed.Y=250),'bottom-right resizing grows uniformly and fixes the opposite corner');
      Changed:=ClockLayoutResize(Original,33,0,-125,-112,Mon);
      Check((Changed.Scale=200)and(Changed.X=175)and(Changed.Y=138),'top-left resizing keeps original bottom-right anchored');
      Changed:=ClockLayoutResize(Original,33,1,125,-112,Mon);
      Check((Changed.Scale=200)and(Changed.X=300)and(Changed.Y=138),'top-right resizing keeps original bottom-left anchored');
      Changed:=ClockLayoutResize(Original,33,3,-125,112,Mon);
      Check((Changed.Scale=200)and(Changed.X=175)and(Changed.Y=250),'bottom-left resizing keeps original top-right anchored');
      Changed:=ClockLayoutResize(Original,33,2,-1000,-1000,Mon);Check(Changed.Scale=60,'minimum zoom agrees with the existing model');
      Changed:=ClockLayoutResize(Original,33,2,10000,10000,Mon);Check(Changed.Scale=200,'maximum zoom agrees with the existing model');
      for K:=0 to 3 do begin Changed:=ClockLayoutResize(Original,33,K,0,0,Mon);Check((Changed.X=Original.X)and(Changed.Y=Original.Y)and(Changed.Scale=100),'no-motion resize preserves corner '+IntToStr(K));end;
      for K:=4 to 7 do begin
        case K of 4:Changed:=ClockLayoutResize(Original,33,K,0,-112,Mon);5:Changed:=ClockLayoutResize(Original,33,K,125,0,Mon);6:Changed:=ClockLayoutResize(Original,33,K,0,112,Mon);7:Changed:=ClockLayoutResize(Original,33,K,-125,0,Mon);end;
        Check(Changed.Scale=200,'edge '+IntToStr(K)+' resizes uniformly');
        if K in[4,6]then Check(Abs((Changed.X+125)-(Original.X+62))<=1,'vertical edge preserves horizontal center')
        else Check((Changed.Y+112)=(Original.Y+56),'horizontal edge preserves vertical center');
        case K of 4:Check(Changed.Y+224=Original.Y+112,'top edge fixes bottom');5:Check(Changed.X=Original.X,'right edge fixes left');6:Check(Changed.Y=Original.Y,'bottom edge fixes top');7:Check(Changed.X+250=Original.X+125,'left edge fixes right');end;
        Changed:=ClockLayoutResize(Original,33,K,0,0,Mon);Check((Changed.X=Original.X)and(Changed.Y=Original.Y)and(Changed.Scale=100),'edge '+IntToStr(K)+' without motion preserves layout');
      end;
      Original.X:=1790;Changed:=ClockLayoutResize(Original,33,2,1000,1000,Mon);
      Check((Changed.X+Round(125*Changed.Scale/100)<=1920)and(Changed.Scale<200),'resizing near monitor edge stays within the work area');
      Mon.Bounds:=Types.Rect(-2560,0,0,1440);Mon.WorkArea:=Types.Rect(-2560,0,0,1400);Mon.DPI:=192;Original.X:=-2000;Original.Y:=200;Original.Monitor:=1;
      Changed:=ClockLayoutResize(Original,33,2,125,112,Mon);Check((Changed.Scale=150)and(Changed.X=-2000)and(Changed.Y=200)and(Changed.Monitor=1),'negative-coordinate high-DPI monitor uses physical resize deltas');
      Session:=TClockLayoutSession.Create(C);Session.Item(0).Scale:=175;Check(M.Scale=100,'resize preview never alters the formal instance');Session.Free;Session:=nil;Check(M.Scale=100,'cancel keeps the original zoom');
      Session:=TClockLayoutSession.Create(C);Session.Item(0).Scale:=175;M.Locked:=True;M.ClickThrough:=True;M.AccumulatedMS:=123456;Session.Commit;
      Check((M.Scale=175)and M.Locked and M.ClickThrough and(M.AccumulatedMS=123456),'Save merges only changed scale and preserves preferences and timer runtime');Session.Free;Session:=nil;
      Session:=TClockLayoutSession.Create(C);M.Scale:=190;Session.Commit;Check(M.Scale=190,'untouched preview zoom preserves a concurrent external zoom change');
      WriteLn('PASS ',Checks,' clock resizing geometry and transaction checks');
    finally Session.Free;C.Free;end;
  except on E:Exception do begin WriteLn('FAIL ',E.Message);ExitCode:=1;end;end;
end.
