program NativeSettingsControlsTests;
{$mode objfpc}{$H+}{$codepage utf8}
{$R ../app.res}
uses Interfaces,Forms,Classes,SysUtils,Types,Windows,Controls,StdCtrls,
  SettingsDialog,AppConfig,V16Style,DesktopServices;
var F:TClockSettingsForm;Base:string;Checks,I,J,N,ButtonCount,PPI:Integer;O:TComponent;
  Button:TButton;Number:TV16NumberEdit;Failed:Boolean;Saved:string;
procedure Check(OK:Boolean;const S:string);
begin Inc(Checks);if not OK then raise Exception.Create(S);WriteLn('PASS ',S);end;
begin
  Application.Initialize;
  Base:=ExpandFileName('lib\tests\native-settings-controls-'+IntToStr(GetCurrentProcessId));ForceDirectories(Base);
  SetEnvironmentVariable('LOCALAPPDATA',PChar(Base));F:=nil;
  try
    try
      F:=TClockSettingsForm.CreateSettings(nil,LoadConfig);F.Position:=poDesigned;F.ShowInTaskbar:=stNever;F.SetBounds(20000,20000,F.Width,F.Height);
      F.HandleNeeded;SetWindowLongPtrW(F.Handle,GWL_EXSTYLE,GetWindowLongPtrW(F.Handle,GWL_EXSTYLE)or WS_EX_NOACTIVATE or WS_EX_TOOLWINDOW);
      F.Visible:=True;ShowWindow(F.Handle,SW_SHOWNOACTIVATE);Application.ProcessMessages;
      for J:=0 to 2 do begin
        PPI:=96+J*48;F.AutoAdjustLayout(lapAutoAdjustForDPI,F.PixelsPerInch,PPI,1,1);N:=0;ButtonCount:=0;
        for I:=0 to F.ComponentCount-1 do begin O:=F.Components[I];
          if(O is TButton)and(TButton(O).Caption=UTF8String('安装 / 修复组件'))then begin
            Button:=TButton(O);Inc(ButtonCount);
            Check(Abs(Button.Parent.ClientWidth-Button.Left-Button.Width-MulDiv(13,PPI,96))<=1,'component button stays 13px inside its actual card at '+IntToStr(PPI));
            Check((Abs(Button.Top-MulDiv(43,PPI,96))<=1)and(Abs(Button.Width-MulDiv(110,PPI,96))<=1),'component actions share size and vertical alignment at '+IntToStr(PPI));
          end;
          if O is TV16NumberEdit then begin
            Inc(N);Number:=TV16NumberEdit(O);Number.HandleNeeded;
            Check(FindWindowExW(Number.Parent.Handle,0,'msctls_updown32',nil)=0,'live numeric field has no spinner child at '+IntToStr(PPI));
            Check(Number.Left+Number.Width<=Number.Parent.ClientWidth,'live numeric text stays inside its input frame');
          end;
        end;
        Check((ButtonCount=3)and(N=4),'three consistent component actions and four plain numeric fields');
      end;
      Number:=nil;for I:=0 to F.ComponentCount-1 do if F.Components[I]is TV16NumberEdit then begin Number:=TV16NumberEdit(F.Components[I]);Break;end;
      Saved:=Number.Text;Number.Text:='18080';Check(Number.Value=18080,'numeric entry accepts a valid port exactly');
      Number.Text:='70000';Failed:=False;try N:=Number.Value;except on EConvertError do Failed:=True;end;Check(Failed,'out-of-range input is rejected instead of silently saved');
      Number.Text:='';Failed:=False;try N:=Number.Value;except on EConvertError do Failed:=True;end;Check(Failed,'empty numeric input is rejected');Number.Text:=Saved;
      WriteLn('PASS ',Checks,' native settings control checks');
    finally F.Free;StopServices;end;
  except on E:Exception do begin WriteLn('FAIL ',E.Message);Halt(1);end;end;
end.
