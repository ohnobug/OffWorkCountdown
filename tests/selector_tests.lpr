program SelectorTests;
{$mode objfpc}{$H+}{$codepage utf8}
uses Interfaces, Forms, Classes, SysUtils, Types, Windows, Graphics, Controls, StdCtrls, ExtCtrls, ScreenSelector;
type
  TDriver=class
    Selector:TScreenSelector;
    Timer:TTimer;
    Mode:TSelectMode;
    CommandCount:Integer;
    procedure Tick(Sender:TObject);
    procedure Command(Action:TCaptureAction; Image:Graphics.TBitmap);
  end;
var Driver:TDriver; R:TRect; B:Graphics.TBitmap; A:TCaptureAction; I,J,Count:Integer;
    Window:TForm; ExtractButton:TButton;
procedure Check(Value:Boolean; const Name:string);
begin Inc(Count); if not Value then raise Exception.Create('FAIL: '+Name); WriteLn('PASS: '+Name); end;
procedure TDriver.Command(Action:TCaptureAction; Image:Graphics.TBitmap);
begin Inc(CommandCount); Check((Action=caOcr)and(Image.Width=200),'extract button passes captured bitmap'); end;
procedure TDriver.Tick(Sender:TObject);
var I:Integer; B:TButton;
begin
  Timer.Enabled:=False;
  Selector.OnMouseDown(Selector,mbLeft,[],100,100);
  Selector.OnMouseMove(Selector,[ssLeft],300,240);
  Selector.OnMouseUp(Selector,mbLeft,[],300,240);
  if Mode=smLive then
  begin
    Check(Selector.ModalResult=mrNone,'F3 selection does not automatically start streaming');
    for I:=0 to Selector.ControlCount-1 do
      if (Selector.Controls[I] is TButton) and (TButton(Selector.Controls[I]).Caption='开始推流') then
      begin
        B:=TButton(Selector.Controls[I]);
        Check(B.Visible and (B.Left>=100) and (B.Top>=100) and
          (B.Left+B.Width<=300)and(B.Top+B.Height<=240),'start-stream button is inside selected region');
        B.Click; Exit;
      end;
    raise Exception.Create('Missing start-stream button');
  end;
end;
begin
  Application.Initialize; Driver:=TDriver.Create;
  Driver.Timer:=TTimer.Create(nil); Driver.Timer.Enabled:=False;
  Driver.Timer.Interval:=50; Driver.Timer.OnTimer:=@Driver.Tick;
  try
    for I:=0 to 2 do
    begin
      Driver.Mode:=TSelectMode(I); Driver.Selector:=TScreenSelector.CreateSelector(Driver.Mode);
      try
        Driver.Timer.Enabled:=True; A:=Driver.Selector.Execute(R,B);
        if Driver.Mode=smScreenshot then
        begin
          Check((A=caPin)and Assigned(B),'F1 opens draggable screenshot before OCR');
          Check((B.Width=200)and(B.Height=140),'screenshot preserves selected dimensions');
          ShowScreenshotAt(B,Types.Point(R.Left,R.Top),@Driver.Command); Application.ProcessMessages;
          Check(Driver.CommandCount=0,'opening screenshot does not invoke OCR');
          ExtractButton:=nil; Window:=nil;
          for J:=0 to Screen.FormCount-1 do
            if Screen.Forms[J].Caption='截图 · 拖动图片移动' then Window:=Screen.Forms[J];
          Check(Assigned(Window),'screenshot window is available');
          Check((Window.Left=R.Left)and(Window.Top=R.Top),'screenshot remains at original selection position');
          Check((Window.ClientWidth=B.Width)and(Window.ClientHeight=B.Height),'toolbar does not displace or resize captured image');
          for J:=0 to Window.ComponentCount-1 do
            if (Window.Components[J] is TButton)and(TButton(Window.Components[J]).Caption='提取文本') then
              ExtractButton:=TButton(Window.Components[J]);
          Check(Assigned(ExtractButton),'screenshot has explicit extract-text button');
          ExtractButton.Click; Check(Driver.CommandCount=1,'OCR command occurs only after explicit click');
          Window.Free;
        end
        else Check((A=caRegion)and(B=nil),'recording/live returns region without OCR image');
        B.Free;
      finally Driver.Selector.Free; end;
    end;
  finally Driver.Timer.Free; Driver.Free; end;
  WriteLn('PASS: ',Count,' native screenshot/region workflow checks');
end.
