program SelectorTests;
{$mode objfpc}{$H+}{$codepage utf8}
uses Interfaces, Forms, Classes, SysUtils, Types, Windows, Graphics, Controls, StdCtrls, ExtCtrls, Buttons, Menus, FPImage, IntfGraphics, ScreenSelector;
type
  TSyntheticSelector=class(TScreenSelector)
    function ShowModal:Integer;override;
  end;
  TDriver=class
    Selector:TScreenSelector;
    Timer:TTimer;
    Mode:TSelectMode;
    CommandCount:Integer;
    LastAction:TCaptureAction;
    LastWidth:Integer;
    LastPixel:TColor;
    procedure Tick(Sender:TObject);
    procedure Command(Action:TCaptureAction; Image:Graphics.TBitmap);
  end;
var Driver:TDriver; R:TRect; B:Graphics.TBitmap; A:TCaptureAction; I,J,Count:Integer;
    Window:TForm; ExtractButton:TButton; Menu:TPopupMenu; Picture:TPaintBox; PenButton:TSpeedButton; Key:Word;
    PNG:TPortableNetworkGraphic; Pixels:TLazIntfImage; Stream:TMemoryStream; Shade,Source:Graphics.TBitmap;
procedure Check(Value:Boolean; const Name:string);
begin Inc(Count); if not Value then begin WriteLn('FAIL: '+Name); Flush(Output); Halt(1); end; WriteLn('PASS: '+Name); end;
procedure TDriver.Command(Action:TCaptureAction; Image:Graphics.TBitmap);
begin Inc(CommandCount); LastAction:=Action; LastWidth:=Image.Width; LastPixel:=Image.Canvas.Pixels[30,30]; end;
function FindMenu(Parent:TMenuItem; const Caption:string):TMenuItem;
var K:Integer;
begin
  Result:=nil;
  for K:=0 to Parent.Count-1 do
  begin
    if Parent[K].Caption=Caption then Exit(Parent[K]);
    Result:=FindMenu(Parent[K],Caption); if Assigned(Result) then Exit;
  end;
end;
procedure TDriver.Tick(Sender:TObject);
var I:Integer; B:TButton;
begin
  Timer.Enabled:=False;
  Selector.OnMouseDown(Selector,mbLeft,[],100,100);
  Selector.OnMouseMove(Selector,[ssLeft],300,240);
  Selector.OnMouseUp(Selector,mbLeft,[],300,240);
  if Mode=smLive then
  begin
    Check(Selector.ModalResult=mrOK,'F3 releases frozen desktop after initial selection');
  end;
end;
function TSyntheticSelector.ShowModal:Integer;
begin Driver.Tick(nil);Result:=ModalResult;end;
begin
  Application.Initialize;SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(ExpandFileName('lib\tests\selector-'+IntToStr(GetCurrentProcessId)))));Driver:=TDriver.Create;
  B:=Graphics.TBitmap.Create;
  try
    B.SetSize(20,20); B.Canvas.Brush.Color:=clWhite; B.Canvas.FillRect(0,0,20,20);
    Shade:=CreateSelectionShade(B);
    try
      Check(B.Canvas.Pixels[10,10]=clWhite,'selection shade must not darken source image');
      Check(Shade.Canvas.Pixels[10,10]<>clWhite,'selection overlay is dimmed separately');
    finally Shade.Free; end;
  finally B.Free; end;
  Driver.Timer:=TTimer.Create(nil); Driver.Timer.Enabled:=False;
  Driver.Timer.Interval:=50; Driver.Timer.OnTimer:=@Driver.Tick;
  Source:=Graphics.TBitmap.Create;Source.SetSize(640,480);Source.Canvas.Brush.Color:=clWhite;Source.Canvas.FillRect(0,0,640,480);
  try
    for I:=0 to 2 do
    begin
      Driver.Mode:=TSelectMode(I); Driver.Selector:=TSyntheticSelector.CreateSelector(Driver.Mode,Source);
      try
        A:=Driver.Selector.Execute(R,B);
        if Driver.Mode=smScreenshot then
        begin
          Check((A=caEdit)and Assigned(B),'F1 returns a temporary editable capture rather than a fixed pin');
          Check((B.Width=200)and(B.Height=140),'screenshot preserves selected dimensions');
          PNG:=TPortableNetworkGraphic.Create; Stream:=TMemoryStream.Create;
          try
            PNG.Assign(B); PNG.SaveToStream(Stream); Stream.Position:=0; PNG.LoadFromStream(Stream);
            Pixels:=PNG.CreateIntfImage;
            try Check(Pixels.Colors[50,50].Alpha=$FFFF,'saved screenshot pixels are opaque without shadow'); finally Pixels.Free; end;
          finally Stream.Free; PNG.Free; end;
          ShowScreenshotAt(B,Types.Point(R.Left,R.Top),@Driver.Command,False);Application.ProcessMessages;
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
          Check((Driver.LastAction=caOcr)and(Driver.LastWidth=200),'extract button passes captured bitmap');
          Menu:=Window.PopupMenu; Check(Assigned(Menu),'right click has a context menu');
          Picture:=nil; PenButton:=nil;
          for J:=0 to Window.ComponentCount-1 do
          begin
            if Window.Components[J] is TPaintBox then Picture:=TPaintBox(Window.Components[J]);
            if (Window.Components[J] is TSpeedButton)and(TSpeedButton(Window.Components[J]).Hint='画笔') then PenButton:=TSpeedButton(Window.Components[J]);
          end;
          Picture.OnMouseDown(Picture,mbRight,[],30,30);
          Check(IsWindow(Window.Handle),'right click keeps the hidden screenshot fixture available');
          Picture.OnDblClick(Picture);
          Check((Driver.LastAction=caCopy)and(Driver.CommandCount=2),'double click copies screenshot once');
          Check(Assigned(PenButton),'annotation toolbar exposes pen'); PenButton.Click;
          Picture.OnMouseDown(Picture,mbLeft,[],10,30); Picture.OnMouseMove(Picture,[ssLeft],80,30);
          Picture.OnMouseUp(Picture,mbLeft,[],80,30);
          Check(Driver.CommandCount=2,'annotating image does not invoke OCR');
          FindMenu(Menu.Items,'复制图像').Click;
          Check((Driver.LastAction=caCopy)and(Driver.LastPixel=$00284DFF),'copy uses annotated pixels');
          Key:=Ord('Z'); Window.OnKeyDown(Window,Key,[ssCtrl]); FindMenu(Menu.Items,'复制图像').Click;
          Check(Driver.LastPixel<>$00284DFF,'Ctrl+Z restores source before copy');
          FindMenu(Menu.Items,'200%').Click;
          Check((Window.Width=400)and(Window.Height=280),'zoom changes display dimensions');
          FindMenu(Menu.Items,'复制图像').Click; Check(Driver.LastWidth=200,'zoom leaves exported source size unchanged');
          FindMenu(Menu.Items,'100%').Click; FindMenu(Menu.Items,'窗口阴影').Click;
          Check((Window.Left=R.Left)and(Window.Top=R.Top),'shadow and zoom preserve image origin');
          FindMenu(Menu.Items,'显示工具栏').Click; Menu.OnPopup(Menu);
          Check(not FindMenu(Menu.Items,'显示工具栏').Checked,'resting screenshot can hide toolbar');
          FindMenu(Menu.Items,'显示工具栏').Click; FindMenu(Menu.Items,'锁定位置').Click; Menu.OnPopup(Menu);
          Check(FindMenu(Menu.Items,'锁定位置').Checked,'context menu can lock screenshot position');
          Window.Free;
        end
        else Check((A=caRegion)and(B=nil),'recording/live returns region without OCR image');
        B.Free;
      finally Driver.Selector.Free; end;
    end;
  finally Source.Free;Driver.Timer.Free;Driver.Free;end;
  WriteLn('PASS: ',Count,' native screenshot/region workflow checks');
end.
