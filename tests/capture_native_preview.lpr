program CaptureNativePreview;
{$mode objfpc}{$H+}{$codepage utf8}
uses Interfaces,Forms,Classes,SysUtils,Types,Windows,Graphics,Controls,StdCtrls,ExtCtrls,fpjson,JSONParser,
 ScreenSelector,ScreenshotQRDialog,TestWindowIsolation;
type TGraphicAccess=class(TGraphicControl)procedure Render(DC:HDC);end;
 TControlAccess=class(TControl)public property Color;end;
procedure TGraphicAccess.Render(DC:HDC);
begin Canvas.Handle:=DC;try Canvas.Font.Assign(Font);Paint;finally Canvas.Handle:=0;end;end;
var Desktop,Crop,Scene,ResultImage:TBitmap;PNG:TPortableNetworkGraphic;Editor,Tools,Mask:TForm;QR:TQRCodeResultForm;
 Fixtures:TJSONData;Cases:TJSONArray;Stream:TFileStream;K:Integer;Deadline:QWord;OldProfile,Profile,Output:string;ActivationHook:HHOOK;
function NoActivate(Code:Integer;WP:WPARAM;LP:LPARAM):LRESULT;stdcall;
begin if Code=HCBT_ACTIVATE then Exit(1);Result:=CallNextHookEx(ActivationHook,Code,WP,LP);end;
procedure ShowOffscreen(Form:TForm);
var R,Overlap:TRect;I:Integer;
begin
 Form.Position:=poDesigned;Form.HandleNeeded;Form.ShowInTaskbar:=stNever;
 SetWindowLongPtrW(Form.Handle,GWL_EXSTYLE,(GetWindowLongPtrW(Form.Handle,GWL_EXSTYLE)and not WS_EX_APPWINDOW)or WS_EX_TOOLWINDOW or WS_EX_NOACTIVATE);
 Form.Visible:=True;ShowWindow(Form.Handle,SW_SHOWNOACTIVATE);HideTestApplicationWindow;Form.Realign;
 GetWindowRect(Form.Handle,R);for I:=0 to Screen.MonitorCount-1 do if IntersectRect(Overlap,R,Screen.Monitors[I].BoundsRect)then raise Exception.Create('Preview window intersects a physical monitor');
end;
procedure PaintTree(Control:TControl;Dest:TBitmap;X,Y:Integer);
var Tile:TBitmap;Child:Integer;
begin
 if not Control.Visible or(Control.Width<1)or(Control.Height<1)then Exit;
 Tile:=TBitmap.Create;
 try
  Tile.SetSize(Control.Width,Control.Height);if Control.Parent<>nil then Tile.Canvas.Brush.Color:=TControlAccess(Control.Parent).Color else Tile.Canvas.Brush.Color:=clWhite;Tile.Canvas.FillRect(0,0,Tile.Width,Tile.Height);
  if Control is TGraphicControl then TGraphicAccess(Control).Render(Tile.Canvas.Handle)
  else if Control is TWinControl then begin
   TWinControl(Control).HandleNeeded;
   SendMessageW(TWinControl(Control).Handle,WM_ERASEBKGND,WPARAM(Tile.Canvas.Handle),0);
   SendMessageW(TWinControl(Control).Handle,WM_PRINTCLIENT,WPARAM(Tile.Canvas.Handle),PRF_CLIENT or PRF_ERASEBKGND);
  end;
  Dest.Canvas.Draw(X,Y,Tile);
 finally Tile.Free;end;
 if Control is TWinControl then for Child:=0 to TWinControl(Control).ControlCount-1 do
  PaintTree(TWinControl(Control).Controls[Child],Dest,X+TWinControl(Control).Controls[Child].Left,Y+TWinControl(Control).Controls[Child].Top);
end;
procedure PaintFormClient(Form:TForm;Dest:TBitmap);
var I:Integer;
begin
 Form.HandleNeeded;Form.Realign;
 Dest.SetSize(Form.ClientWidth,Form.ClientHeight);Dest.Canvas.Brush.Color:=Form.Color;Dest.Canvas.FillRect(0,0,Dest.Width,Dest.Height);
 for I:=0 to Form.ControlCount-1 do PaintTree(Form.Controls[I],Dest,Form.Controls[I].Left,Form.Controls[I].Top);
end;
procedure DrawCode(Index,X0,Y0,Scale:Integer);
var Rows:TJSONArray;Row:string;X,Y:Integer;
begin
 Rows:=Cases.Objects[Index].Arrays['matrix'];Desktop.Canvas.Brush.Color:=clBlack;
 for Y:=0 to Rows.Count-1 do begin Row:=Rows.Strings[Y];for X:=0 to Length(Row)-1 do if Row[X+1]='1'then Desktop.Canvas.FillRect(X0+X*Scale,Y0+Y*Scale,X0+(X+1)*Scale,Y0+(Y+1)*Scale);end;
end;
begin
 Application.Initialize;HideTestApplicationWindow;OldProfile:=SysUtils.GetEnvironmentVariable('LOCALAPPDATA');
 ActivationHook:=SetWindowsHookExW(WH_CBT,@NoActivate,0,GetCurrentThreadID);if ActivationHook=0 then RaiseLastOSError;
 Profile:=ExpandFileName('lib\capture-roi\preview-profile-'+IntToStr(GetCurrentProcessID));ForceDirectories(Profile);SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(Profile)));
 Output:=ExpandFileName('lib\capture-roi\previews');ForceDirectories(Output);Desktop:=TBitmap.Create;Crop:=TBitmap.Create;Scene:=TBitmap.Create;ResultImage:=TBitmap.Create;PNG:=TPortableNetworkGraphic.Create;Fixtures:=nil;Editor:=nil;QR:=nil;
 try
  Stream:=TFileStream.Create('tests/fixtures/qr-codes.json',fmOpenRead or fmShareDenyNone);try Fixtures:=GetJSON(Stream);finally Stream.Free;end;Cases:=TJSONObject(Fixtures).Arrays['cases'];
  Desktop.SetSize(840,600);Desktop.Canvas.Brush.Color:=$00E9E4DF;Desktop.Canvas.FillRect(0,0,840,600);
  Desktop.Canvas.Brush.Color:=clWhite;Desktop.Canvas.FillRect(130,100,730,410);Desktop.Canvas.Font.Name:='Microsoft YaHei UI';Desktop.Canvas.Font.Height:=-18;Desktop.Canvas.Font.Color:=$005F5043;Desktop.Canvas.TextOut(150,116,'示例截图 · 合成图像');DrawCode(0,165,165,5);DrawCode(1,465,165,5);
  Crop.SetSize(600,310);Crop.Canvas.CopyRect(Types.Rect(0,0,600,310),Desktop.Canvas,Types.Rect(130,100,730,410));EditScreenshotAt(Crop,Types.Point(24130,24100),nil,False,Desktop,Types.Point(24000,24000));
  for K:=0 to Screen.FormCount-1 do begin if Screen.Forms[K].Caption='截图编辑'then Editor:=Screen.Forms[K];if Screen.Forms[K].Name='CaptureEditOverlay'then Mask:=Screen.Forms[K];end;
  if(Editor=nil)or(Mask=nil)then raise Exception.Create('Synthetic editor missing');Tools:=nil;
  for K:=0 to Editor.ComponentCount-1 do if(Editor.Components[K]is TButton)and(TButton(Editor.Components[K]).Caption='贴到屏幕')then Tools:=TForm(TButton(Editor.Components[K]).Parent);
  if Tools=nil then raise Exception.Create('Real toolbar missing');
  ShowOffscreen(Editor);Tools.SetBounds(24130,24418,Tools.Width,Tools.Height);ShowOffscreen(Tools);ShowOffscreen(Mask);
  Scene.SetSize(840,600);Mask.Canvas.Handle:=Scene.Canvas.Handle;try Mask.OnPaint(Mask);finally Mask.Canvas.Handle:=0;end;
  for K:=0 to Editor.ControlCount-1 do PaintTree(Editor.Controls[K],Scene,Editor.Left-24000+Editor.Controls[K].Left,Editor.Top-24000+Editor.Controls[K].Top);
  PaintFormClient(Tools,ResultImage);Scene.Canvas.Draw(Tools.Left-24000,Tools.Top-24000,ResultImage);PNG.Assign(Scene);PNG.SaveToFile(Output+'\capture-roi-native.png');
  QR:=ShowScreenshotQRCode(Editor,Crop,False);Deadline:=GetTickCount64+15000;while QR.Decoding and(GetTickCount64<Deadline)do begin Application.ProcessMessages;Sleep(1);end;
  if QR.Decoding then raise Exception.Create('QR callback timeout');QR.Position:=poDesigned;QR.SetBounds(24000,24000,QR.Width,QR.Height);ShowOffscreen(QR);PaintFormClient(QR,ResultImage);PNG.Assign(ResultImage);PNG.SaveToFile(Output+'\qr-results-native.png');
  with TListBox(QR.FindComponent('QRCodeChoices'))do begin ItemIndex:=1;OnSelectionChange(QR.FindComponent('QRCodeChoices'),True);end;
  PaintFormClient(QR,ResultImage);PNG.Assign(ResultImage);PNG.SaveToFile(Output+'\qr-results-chinese-native.png');
  WriteLn('PASS actual production Canvas/native-control compositions, synthetic sources, all native windows verified outside physical monitors, activation denied');WriteLn(Output);
 finally QR.Free;Editor.Free;Fixtures.Free;PNG.Free;ResultImage.Free;Scene.Free;Crop.Free;Desktop.Free;UnhookWindowsHookEx(ActivationHook);SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(OldProfile)));end;
end.
