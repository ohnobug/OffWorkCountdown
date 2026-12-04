unit WindowCaptureTarget;
{$mode objfpc}{$H+}
interface
uses Windows,Types;
type
 TCaptureWindowTarget=record Window:HWND;Bounds:TRect;end;
function CaptureWindowBounds(Wnd:HWND;out Bounds:TRect):Boolean;
function CaptureWindowEligible(Wnd,IgnoredWindow:HWND):Boolean;
function FindCaptureWindowAt(const ScreenPoint:TPoint;IgnoredWindow:HWND=0):TCaptureWindowTarget;
implementation
uses Controls,SysUtils;
type
 TDwmAttribute=function(Wnd:HWND;Attribute:DWORD;Value:Pointer;Size:DWORD):HRESULT;stdcall;
 TCaptureSearch=record Point:TPoint;Ignore:HWND;Target:TCaptureWindowTarget;end;
 PCaptureSearch=^TCaptureSearch;
var DwmModule:HMODULE;DwmAttribute:TDwmAttribute;
function NativeGetWindowDisplayAffinity(Wnd:HWND;out Affinity:DWORD):BOOL;stdcall;
 external 'user32.dll' name 'GetWindowDisplayAffinity';
function CaptureWindowBounds(Wnd:HWND;out Bounds:TRect):Boolean;
begin
 FillChar(Bounds,SizeOf(Bounds),0);Result:=IsWindow(Wnd)and GetWindowRect(Wnd,Bounds);
 if not Result then Exit;
 // DWM bounds omit the invisible resize margin included by GetWindowRect.
 if Assigned(DwmAttribute)then DwmAttribute(Wnd,9,@Bounds,SizeOf(Bounds));
 Result:=(Bounds.Right>Bounds.Left)and(Bounds.Bottom>Bounds.Top);
end;
function CaptureWindowEligible(Wnd,IgnoredWindow:HWND):Boolean;
var Affinity,Cloaked,ProcessID:DWORD;Owner:HWND;Control:TWinControl;ClassName:string;N:Integer;
begin
 Result:=False;
 if(Wnd=0)or(Wnd=IgnoredWindow)or not IsWindowVisible(Wnd)or IsIconic(Wnd)then Exit;
 if(GetWindowLongPtrW(Wnd,GWL_STYLE)and WS_CHILD)<>0 then Exit;
 if(GetWindowLongPtrW(Wnd,GWL_EXSTYLE)and WS_EX_TRANSPARENT)<>0 then Exit;
 Cloaked:=0;if Assigned(DwmAttribute)and(DwmAttribute(Wnd,14,@Cloaked,SizeOf(Cloaked))>=0)and(Cloaked<>0)then Exit;
 Affinity:=0;if NativeGetWindowDisplayAffinity(Wnd,Affinity)and(Affinity<>0)then Exit;
 Owner:=Wnd;N:=0;
 while(Owner<>0)and(N<32)do begin
  if(Owner=IgnoredWindow)or(GetPropW(Owner,'OffWorkCountdown.CaptureHelper')<>0)or(GetPropW(Owner,'OffWorkCountdown.CaptureEditOverlay')<>0)then Exit;
  // LCL's HWND property contains a process-local object pointer. A second LCL
  // application uses the same property name; never dereference its address.
  ProcessID:=0;GetWindowThreadProcessID(Owner,@ProcessID);Control:=nil;
  if ProcessID=GetCurrentProcessID then Control:=FindControl(Owner);
  if Control<>nil then begin
   ClassName:=Control.ClassName;
   if(ClassName='TRegionPicker')or(ClassName='TRegionAccessory')or(ClassName='TRecordOverlay')then Exit;
  end;
  Owner:=GetWindow(Owner,GW_OWNER);Inc(N);
 end;
 Result:=True;
end;
function SearchWindow(Wnd:HWND;Param:LPARAM):BOOL;stdcall;
var Search:PCaptureSearch;R,NativeBounds:TRect;Region:HRGN;Kind:Integer;Inside:Boolean;
begin
 Result:=True;Search:=PCaptureSearch(Param);
 if not CaptureWindowEligible(Wnd,Search^.Ignore)or not CaptureWindowBounds(Wnd,R)or not PtInRect(R,Search^.Point)then Exit;
 // Respect holes of non-rectangular tool windows rather than selecting their
 // bounding boxes over the real application underneath.
 Region:=CreateRectRgn(0,0,0,0);
 try
  Kind:=GetWindowRgn(Wnd,Region);Inside:=True;
  if Kind<>ERROR then begin GetWindowRect(Wnd,NativeBounds);Inside:=PtInRegion(Region,Search^.Point.X-NativeBounds.Left,Search^.Point.Y-NativeBounds.Top);end;
 finally DeleteObject(Region);end;
 if not Inside then Exit;
 Search^.Target.Window:=Wnd;Search^.Target.Bounds:=R;Result:=False;
end;
function FindCaptureWindowAt(const ScreenPoint:TPoint;IgnoredWindow:HWND):TCaptureWindowTarget;
var Search:TCaptureSearch;
begin
 FillChar(Search,SizeOf(Search),0);Search.Point:=ScreenPoint;Search.Ignore:=IgnoredWindow;
 // EnumWindows is safe against windows disappearing during enumeration.
 EnumWindows(@SearchWindow,LPARAM(@Search));Result:=Search.Target;
end;
initialization
 DwmModule:=LoadLibraryW('dwmapi.dll');
 if DwmModule<>0 then Pointer(DwmAttribute):=GetProcAddress(DwmModule,'DwmGetWindowAttribute');
finalization
 if DwmModule<>0 then FreeLibrary(DwmModule);
end.
