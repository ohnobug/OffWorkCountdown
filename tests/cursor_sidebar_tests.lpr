program CursorSidebarTests;
{$mode objfpc}{$H+}{$codepage utf8}
{$R ../app.res}
uses Interfaces,Forms,Classes,SysUtils,Math,Types,Windows,Controls,Graphics,StdCtrls,
 SettingsDialog,V16Pages,V16Style,V16ScrollBox,DesktopServices,AppConfig,TestWindowIsolation;
type TControlAccess=class(TControl)public property Font;end;
var Settings:TClockSettingsForm;Page:TCursorPage;Sidebar:TV16ScrollBox;
 DPI,I,J,K,Count,CardCount:Integer;Base,OldProfile:string;Child:TControl;
 Measure:TBitmap;Bar,Track,Thumb:TRect;
procedure Check(OK:Boolean;const S:string);
begin Inc(Count);if not OK then raise Exception.Create('FAIL '+S);WriteLn('PASS ',S);end;
function D(Value:Integer):Integer;begin Result:=MulDiv(Value,DPI,96);end;
procedure CheckChildren(Parent:TWinControl);
var N:Integer;C:TControl;
begin
 for N:=0 to Parent.ControlCount-1 do begin
  C:=Parent.Controls[N];if not C.Visible then Continue;
  Check((C.Left>=0)and(C.Left+C.Width<=Parent.ClientWidth+1),'sidebar child fits horizontal client bounds: '+C.ClassName+' at '+IntToStr(DPI));
  if C is TLabel then begin
   Measure.Canvas.Font.Assign(TControlAccess(C).Font);
   Check(Measure.Canvas.TextWidth(TLabel(C).Caption)<=C.Width+1,'sidebar label is not clipped: '+TLabel(C).Caption+' at '+IntToStr(DPI));
  end;
  if C is TWinControl then CheckChildren(TWinControl(C));
 end;
end;
begin
 try
  Application.Initialize;OldProfile:=SysUtils.GetEnvironmentVariable('LOCALAPPDATA');
  Base:=ExpandFileName('lib\cursor-gutter-fix\profile-'+IntToStr(GetCurrentProcessId));ForceDirectories(Base);
  SetEnvironmentVariable('LOCALAPPDATA',PChar(Base));Measure:=TBitmap.Create;Measure.SetSize(1,1);Settings:=nil;
  InitializeTestDesktopServices;HideTestApplicationWindow;
  try
   for I:=0 to 2 do begin
    DPI:=96+I*48;Settings:=TClockSettingsForm.CreateSettings(nil,LoadConfig);
    try
     if DPI<>96 then Settings.AutoAdjustLayout(lapAutoAdjustForDPI,96,DPI,1,1);
     Settings.SelectToolPage(6);Settings.Position:=poDesigned;Settings.Left:=10000;Settings.Top:=10000;
     Settings.ShowInTaskbar:=stNever;SetWindowLongPtrW(Settings.Handle,GWL_EXSTYLE,GetWindowLongPtrW(Settings.Handle,GWL_EXSTYLE)or WS_EX_NOACTIVATE);
     Settings.Visible:=True;ShowWindow(Settings.Handle,SW_SHOWNOACTIVATE);
     HideTestApplicationWindow;
     for J:=1 to 3 do Application.ProcessMessages;
     Page:=nil;for J:=0 to Settings.ComponentCount-1 do if Settings.Components[J]is TCursorPage then Page:=TCursorPage(Settings.Components[J]);
     Check(Page<>nil,'cursor page exists at '+IntToStr(DPI));Sidebar:=nil;
     for J:=0 to Page.ComponentCount-1 do if(Page.Components[J]is TV16ScrollBox)and(TV16ScrollBox(Page.Components[J]).Left>0)then Sidebar:=TV16ScrollBox(Page.Components[J]);
     Check(Sidebar<>nil,'cursor configuration retains native skinned scrolling');Sidebar.RefreshScrollMetrics;
     for J:=1 to 3 do Application.ProcessMessages;
     Check(Abs(Page.ClientWidth-Sidebar.Left-Sidebar.Width)<=1,'right viewport reaches page edge without an extra 15px gutter at '+IntToStr(DPI));
     Check(Sidebar.ScrollbarGeometry(Bar,Track,Thumb),'native scrollbar keeps real painted and clickable geometry at '+IntToStr(DPI));
     CardCount:=0;
     for K:=0 to Sidebar.ControlCount-1 do begin
      Child:=Sidebar.Controls[K];if not Child.Visible or not(Child is TV16Card)then Continue;Inc(CardCount);
      Check(Abs(Sidebar.ClientWidth-Child.Left-Child.Width-D(8))<=1,'sidebar card keeps 8 logical px after native scrollbar reservation at '+IntToStr(DPI));
      CheckChildren(TWinControl(Child));
     end;
     Check(CardCount=3,'preview, 17 roles and settings all use the same sidebar width');
     Sidebar.VertScrollBar.Position:=Max(0,Sidebar.VertScrollBar.Range-Sidebar.VertScrollBar.Page);Application.ProcessMessages;
     Check(Sidebar.VertScrollBar.Position>0,'settings remain reachable at bottom of sidebar');
     Check(not Services.Cursors.Enabled,'layout fixture never applies system cursor replacement');
    finally Settings.Free;Settings:=nil;end;
   end;
   WriteLn('PASS ',Count,' cursor sidebar geometry and text checks');
  finally Settings.Free;Measure.Free;StopServices;SetEnvironmentVariable('LOCALAPPDATA',PChar(OldProfile));end;
 except on E:Exception do begin WriteLn(E.ClassName+': '+E.Message);Halt(1);end;end;
end.
