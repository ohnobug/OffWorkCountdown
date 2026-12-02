program DesktopContractTests;

{$mode objfpc}{$H+}{$codepage utf8}

uses Windows, SysUtils, Types, DesktopHost, AppConfig;

var PID: DWORD; Widget: HWND = 0; TaskbarWindows: Integer = 0;
  C: TClockConfig; Host, Icons, Hit, PreviousVisible: HWND; Style, ExStyle: PtrInt;
  R: TRect; P: TPoint; Checks: Integer = 0; FirstFrame: THandle;
  Deadline: QWord;

procedure Check(Condition: Boolean; const Name: string);
begin
  Inc(Checks);
  if not Condition then begin WriteLn('FAIL: ', Name); Halt(1); end;
end;

function Inspect(Wnd: HWND; Param: LPARAM): BOOL; stdcall;
var WindowPID: DWORD; Bounds: TRect; S, E: PtrInt;
begin
  Result := True;
  GetWindowThreadProcessId(Wnd, @WindowPID);
  if WindowPID <> PID then Exit;
  GetWindowRect(Wnd, Bounds);
  S := GetWindowLongPtr(Wnd, GWL_STYLE);
  E := GetWindowLongPtr(Wnd, GWL_EXSTYLE);
  if GetProp(Wnd, 'OffWorkCountdown.Widget') <> 0 then Widget := Wnd;
  if IsWindowVisible(Wnd) and ((S and WS_CHILD) = 0) and
    ((E and WS_EX_TOOLWINDOW) = 0) and
    (((E and WS_EX_APPWINDOW) <> 0) or (GetWindow(Wnd, GW_OWNER) = 0)) then
    Inc(TaskbarWindows);
end;

function InspectTop(Wnd: HWND; Param: LPARAM): BOOL; stdcall;
begin
  Inspect(Wnd, Param);
  EnumChildWindows(Wnd, @Inspect, Param);
  Result := True;
end;

begin
  if ParamCount <> 1 then begin WriteLn('Usage: desktop_contract_tests PID'); Halt(1); end;
  PID := StrToInt(ParamStr(1));
  C := LoadConfig;
  Deadline := GetTickCount64 + 8000;
  repeat
    Widget := 0;
    TaskbarWindows := 0;
    EnumWindows(@InspectTop, 0);
    if (Widget <> 0) and (GetProp(Widget, 'OffWorkCountdown.CommittedFrames') > 0) then Break;
    Sleep(50);
  until GetTickCount64 >= Deadline;
  Check(Widget <> 0, 'countdown window exists');
  Host := GetParent(Widget);
  Style := GetWindowLongPtr(Widget, GWL_STYLE);
  ExStyle := GetWindowLongPtr(Widget, GWL_EXSTYLE);
  GetWindowRect(Widget, R);
  Check(IsWindowVisible(Widget), 'embedded window is visible');
  Check(GetProp(Widget, 'OffWorkCountdown.CommittedFrames') > 0,
    'DirectComposition has committed the actual bitmap frames');
  FirstFrame := GetProp(Widget, 'OffWorkCountdown.CommittedFrames');
  Sleep(1250);
  Check(GetProp(Widget, 'OffWorkCountdown.CommittedFrames') > FirstFrame,
    'bitmap composition continues updating on the live countdown timer');
  Check((Style and WS_CHILD) <> 0, 'embedded as a child window');
  Check((Style and WS_POPUP) = 0, 'popup style removed');
  Check((ExStyle and WS_EX_APPWINDOW) = 0, 'embedded window has no taskbar entry');
  Check((ExStyle and WS_EX_TOPMOST) = 0, 'embedded window is not topmost');
  Check((ExStyle and WS_EX_TRANSPARENT) <> 0, 'locked widget passes mouse input');
  Check((ExStyle and WS_EX_NOACTIVATE) <> 0, 'locked widget does not activate');
  Check(TaskbarWindows = 0, 'no visible application taskbar windows while embedded');
  KeepOnScreen(C.X, C.Y, R.Right - R.Left, R.Bottom - R.Top);
  Check((R.Left = C.X) and (R.Top = C.Y), 'saved screen position preserved within the active monitor');
  Check((R.Right - R.Left >= 280) and (R.Right - R.Left <= 510) and
    (R.Bottom - R.Top >= 90) and (R.Bottom - R.Top <= 450), 'chosen layout dimensions');
  Check((WindowClass(Host) = 'Progman') or (WindowClass(Host) = 'WorkerW'), 'desktop host');
  if WindowClass(Host) = 'Progman' then
  begin
    Check((ExStyle and WS_EX_LAYERED) <> 0, 'modern desktop has layered rendering');
    Icons := FindWindowEx(Host, 0, 'SHELLDLL_DefView', nil);
    // An invisible IME helper can be inserted between these sibling windows.
    // Only visible siblings affect the required desktop composition order.
    PreviousVisible := GetWindow(Widget, GW_HWNDPREV);
    while (PreviousVisible <> 0) and not IsWindowVisible(PreviousVisible) do
      PreviousVisible := GetWindow(PreviousVisible, GW_HWNDPREV);
    Check(PreviousVisible = Icons, 'widget lies below the visible desktop icon layer');
    P := Point(R.Left + 180, R.Top + 100);
    Windows.ScreenToClient(Host, P);
    Hit := ChildWindowFromPointEx(Host, P, CWP_SKIPINVISIBLE or CWP_SKIPDISABLED or CWP_SKIPTRANSPARENT);
    Check(Hit = Icons, 'mouse over the card is routed to the desktop selection layer');
  end;
  WriteLn('PASS: ', Checks, ' desktop checks');
  WriteLn('position=', R.Left, ',', R.Top, ' host=', WindowClass(Host));
end.
