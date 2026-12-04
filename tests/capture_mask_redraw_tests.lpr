program CaptureMaskRedrawTests;
{$mode objfpc}{$H+}
uses Interfaces,Forms,Classes,SysUtils,Types,Windows,Graphics,Controls,CaptureEditOverlay,TestWindowIsolation;
var Editor:TForm;Mask:TCaptureEditOverlay;Source,Surface,Dimmed:TBitmap;Original:WNDPROC;Paints,Checks:Integer;ErasePixel:TColor;Pending:BOOL;R:TRect;EraseResult:LRESULT;
function TraceMask(Wnd:HWND;Msg:UINT;WP:WPARAM;LP:LPARAM):LRESULT;stdcall;
begin if Msg=WM_PAINT then Inc(Paints);Result:=CallWindowProcW(Original,Wnd,Msg,WP,LP);end;
procedure Check(OK:Boolean;const S:string);
begin Inc(Checks);if not OK then raise Exception.Create(S);WriteLn('PASS ',S);end;
begin
 try
  Application.Initialize;HideTestApplicationWindow;Source:=TBitmap.Create;Surface:=TBitmap.Create;Editor:=TForm.CreateNew(nil);Mask:=nil;Dimmed:=nil;
  try
   Source.SetSize(240,180);Source.Canvas.Brush.Color:=RGB(180,150,120);Source.Canvas.FillRect(0,0,240,180);Surface.SetSize(240,180);
   Editor.BorderStyle:=bsNone;Editor.Position:=poDesigned;Editor.ShowInTaskbar:=stNever;Editor.SetBounds(22050,22050,80,60);Editor.HandleNeeded;
   SetWindowLongPtrW(Editor.Handle,GWL_EXSTYLE,GetWindowLongPtrW(Editor.Handle,GWL_EXSTYLE)or WS_EX_TOOLWINDOW or WS_EX_NOACTIVATE);
   Mask:=TCaptureEditOverlay.CreateOverlay(Editor,Source,Types.Rect(22000,22000,22240,22180));Mask.UpdateExclusions(Types.Rect(22050,22050,22130,22110),Types.Rect(0,0,0,0),False);
   Surface.Canvas.Brush.Color:=clFuchsia;Surface.Canvas.FillRect(0,0,240,180);EraseResult:=SendMessageW(Mask.Handle,WM_ERASEBKGND,WPARAM(Surface.Canvas.Handle),0);ErasePixel:=ColorToRGB(Surface.Canvas.Pixels[10,10]);
   Original:=WNDPROC(SetWindowLongPtrW(Mask.Handle,GWLP_WNDPROC,PtrInt(@TraceMask)));ShowWindow(Mask.Handle,SW_SHOWNOACTIVATE);HideTestApplicationWindow;UpdateWindow(Mask.Handle);ValidateRect(Mask.Handle,nil);Paints:=0;
   Mask.UpdateExclusions(Types.Rect(22060,22058,22140,22118),Types.Rect(0,0,0,0),False);Pending:=GetUpdateRect(Mask.Handle,R,False);
   WriteLn('INFO ERASE result=',EraseResult,' pixel=',IntToHex(ErasePixel,8),' magenta=',IntToHex(ColorToRGB(clFuchsia),8),' synchronous paint messages=',Paints,' pending=',Pending);
   if FindCmdLineSwitch('baseline')or(ParamStr(1)='--baseline')then Exit;
   Dimmed:=DimScreenshotBackdrop(Source);Check((EraseResult<>0)and(ErasePixel=ColorToRGB(Dimmed.Canvas.Pixels[10,10])),'native erase phase directly restores the frozen dimmed surface instead of a black phase');
   Check(Paints>0,'newly shaded bands paint synchronously before movement returns');Check(not Pending,'movement leaves no unpainted region for a later black frame');
   GetWindowRect(Mask.Handle,R);Check((R.Left>=22000)and(R.Top>=22000),'native redraw fixture remains outside every physical display');Check(TestApplicationWindowIsolated,'redraw fixture retains a hidden application proxy');
   WriteLn('PASS ',Checks,' native frozen mask erase and update-phase checks');
  finally if(Mask<>nil)and(Original<>nil)then SetWindowLongPtrW(Mask.Handle,GWLP_WNDPROC,PtrInt(Original));Mask.Free;Editor.Free;Dimmed.Free;Surface.Free;Source.Free;end;
 except on E:Exception do begin WriteLn('FAIL ',E.Message);Halt(1);end;end;
end.
