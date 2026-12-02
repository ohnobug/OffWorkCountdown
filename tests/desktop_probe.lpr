program DesktopProbe;
{$mode objfpc}{$H+}
uses Windows, SysUtils;

var TargetPID: DWORD; AppFound: Boolean = False;

function Describe(Wnd: HWND; Param: LPARAM): BOOL; stdcall;
var Buf: array[0..255] of Char; PID: DWORD; R: TRect; Cls: string;
begin
  Result := True;
  GetClassName(Wnd, Buf, Length(Buf));
  Cls := StrPas(Buf);
  GetWindowThreadProcessId(Wnd, @PID);
  if (PID <> TargetPID) and (Cls <> 'Progman') and
    (Cls <> 'WorkerW') and (Cls <> 'SHELLDLL_DefView') then Exit;
  GetWindowRect(Wnd, R);
  WriteLn('hwnd=', Wnd, ' class=', Cls, ' pid=', PID,
    ' parent=', GetParent(Wnd), ' visible=', IsWindowVisible(Wnd),
    ' rect=', R.Left, ',', R.Top, ',', R.Right, ',', R.Bottom,
    ' style=', IntToHex(GetWindowLongPtr(Wnd, GWL_STYLE), 8),
    ' exstyle=', IntToHex(GetWindowLongPtr(Wnd, GWL_EXSTYLE), 8));
  if (PID = TargetPID) and (Cls = 'Window') then AppFound := True;
end;

function TopWindow(Wnd: HWND; Param: LPARAM): BOOL; stdcall;
begin
  Describe(Wnd, Param);
  EnumChildWindows(Wnd, @Describe, Param);
  Result := True;
end;

begin
  if ParamCount <> 1 then begin WriteLn('Usage: desktop_probe PID'); Halt(1); end;
  TargetPID := StrToInt(ParamStr(1));
  EnumWindows(@TopWindow, 0);
end.
