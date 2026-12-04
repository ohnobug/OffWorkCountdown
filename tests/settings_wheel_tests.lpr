program SettingsWheelTests;
{$mode objfpc}{$H+}{$codepage utf8}
{$R ../app.res}
uses Interfaces,Forms,Classes,SysUtils,Types,Windows,Controls,StdCtrls,ExtCtrls,Spin,CommCtrl,
  V16Style,V16ScrollBox,TestWindowIsolation;
var F:TForm;Scroll:TV16ScrollBox;Combo:TV16Combo;SpinEdit:TSpinEdit;Slider:TV16Slider;
  Tail:TPanel;Info:Windows.TComboBoxInfo;Checks:Integer;Arrow:HWND;
procedure Check(OK:Boolean;const S:string);
begin Inc(Checks);if not OK then raise Exception.Create(S);WriteLn('PASS ',S);end;
procedure Wheel(Handle:HWND);
begin SendMessageW(Handle,WM_MOUSEWHEEL,WPARAM(Word(SmallInt(-120)))shl 16,0);end;
begin
  Application.Initialize;HideTestApplicationWindow;F:=TForm.CreateNew(nil);
  try
    try
      F.Position:=poDesigned;F.ShowInTaskbar:=stNever;F.SetBounds(20000,20000,420,300);
      Scroll:=TV16ScrollBox.Create(F);Scroll.Parent:=F;Scroll.Align:=alClient;Scroll.BorderStyle:=bsNone;
      Combo:=TV16Combo.Create(F);Combo.Parent:=Scroll;Combo.SetBounds(10,10,200,30);Combo.Items.CommaText:='first,second,third';Combo.ItemIndex:=1;
      SpinEdit:=V16Spin(F,Scroll,50,0,100,10,60,200);
      Slider:=TV16Slider.Create(F);Slider.Parent:=Scroll;Slider.SetBounds(10,110,200,30);Slider.Position:=50;
      Tail:=TPanel.Create(F);Tail.Parent:=Scroll;Tail.SetBounds(0,600,100,30);
      F.HandleNeeded;SetWindowLongPtrW(F.Handle,GWL_EXSTYLE,GetWindowLongPtrW(F.Handle,GWL_EXSTYLE)or WS_EX_NOACTIVATE or WS_EX_TOOLWINDOW);
      F.Visible:=True;ShowWindow(F.Handle,SW_SHOWNOACTIVATE);Application.ProcessMessages;Scroll.RefreshScrollMetrics;
      Wheel(Combo.Handle);Check(Combo.ItemIndex=1,'wheel over a closed dropdown preserves its selection');Check(Scroll.VertScrollBar.Position>0,'dropdown wheel scrolls its surrounding page');
      FillChar(Info,SizeOf(Info),0);Info.cbSize:=SizeOf(Info);Check(Windows.GetComboBoxInfo(Combo.Handle,@Info),'native dropdown list exists');
      Wheel(Info.hwndList);Check(Combo.ItemIndex=1,'wheel sent to the popup list cannot change selection');
      Scroll.VertScrollBar.Position:=0;Wheel(SpinEdit.Handle);Check(SpinEdit.Value=50,'wheel over numeric edit preserves value');Check(Scroll.VertScrollBar.Position>0,'numeric edit wheel scrolls the page');
      Arrow:=FindWindowExW(SpinEdit.Parent.Handle,0,'msctls_updown32',nil);Check(Arrow<>0,'test covers the native numeric arrow window');
      Scroll.VertScrollBar.Position:=0;Wheel(Arrow);Check(SpinEdit.Value=50,'wheel over numeric arrows preserves value');Check(Scroll.VertScrollBar.Position>0,'native arrow wheel reaches the page');
      Scroll.VertScrollBar.Position:=0;Wheel(Slider.Handle);Check(Slider.Position=50,'wheel over slider preserves value');Check(Scroll.VertScrollBar.Position>0,'slider wheel reaches the page');
      Combo.ItemIndex:=2;Check(Combo.ItemIndex=2,'deliberate dropdown selection remains available');SpinEdit.Value:=75;Check(SpinEdit.Value=75,'deliberate numeric entry remains available');Slider.Position:=75;Check(Slider.Position=75,'deliberate slider adjustment remains available');
      WriteLn('PASS ',Checks,' settings wheel isolation checks');
    finally F.Free;end;
  except on E:Exception do begin WriteLn('FAIL ',E.Message);Halt(1);end;end;
end.
