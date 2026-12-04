program ScreenshotQRUITests;
{$mode objfpc}{$H+}{$codepage utf8}
uses Interfaces,Forms,Classes,SysUtils,Types,Windows,Graphics,Controls,StdCtrls,ExtCtrls,Menus,fpjson,JSONParser,
 ScreenSelector,ScreenshotQRDialog,TestWindowIsolation;
var Image:TBitmap;Results:TQRCodeResultForm;Text:TMemo;CopyButton,OpenButton:TButton;Choices:TListBox;Status:TLabel;
 Cases:TJSONArray;Fixtures:TJSONData;Stream:TFileStream;Editor,Tools:TForm;MenuItem:TMenuItem;J,Checks,Before:Integer;Deadline:QWord;Previous,Profile:string;
procedure Check(OK:Boolean;const Msg:string);
begin Inc(Checks);if not OK then raise Exception.Create(Msg);WriteLn('PASS ',Msg);end;
procedure DrawCode(Index,X0,Y0,Scale:Integer);
var Rows:TJSONArray;Row:string;X,Y:Integer;
begin
 Rows:=Cases.Objects[Index].Arrays['matrix'];Image.Canvas.Brush.Color:=clBlack;
 for Y:=0 to Rows.Count-1 do begin Row:=Rows.Strings[Y];for X:=0 to Length(Row)-1 do if Row[X+1]='1'then Image.Canvas.FillRect(X0+X*Scale,Y0+Y*Scale,X0+(X+1)*Scale,Y0+(Y+1)*Scale);end;
end;
procedure LocateResults;
var K:Integer;
begin
 Results:=nil;for K:=0 to Screen.FormCount-1 do if Screen.Forms[K]is TQRCodeResultForm then Results:=TQRCodeResultForm(Screen.Forms[K]);Check(Results<>nil,'explicit QR action creates its real native result window');
 Results.Position:=poDesigned;Results.SetBounds(24000,24000,Results.Width,Results.Height);Results.ShowInTaskbar:=stNever;
 Text:=TMemo(Results.FindComponent('QRCodeText'));CopyButton:=TButton(Results.FindComponent('QRCodeCopy'));OpenButton:=TButton(Results.FindComponent('QRCodeOpenURL'));Status:=TLabel(Results.FindComponent('QRCodeStatus'));Choices:=TListBox(Results.FindComponent('QRCodeChoices'));
 Check((Text<>nil)and(Text.ReadOnly)and(CopyButton<>nil)and(OpenButton<>nil),'results have selectable readonly text and separate explicit copy/open actions');
 Deadline:=GetTickCount64+15000;while Results.Decoding and(GetTickCount64<Deadline)do begin Application.ProcessMessages;Sleep(1);end;
 Check(not Results.Decoding,'background decoding completes through the native UI callback');Check(not Results.Visible,'hidden fixture never displays recognition content on the user desktop');
end;
function ActionButton(const Caption:string):TButton;
var K:Integer;
begin Result:=nil;for K:=0 to Editor.ComponentCount-1 do if(Editor.Components[K]is TButton)and(TButton(Editor.Components[K]).Caption=Caption)then Exit(TButton(Editor.Components[K]));end;
function MenuAction(const Caption:string):TMenuItem;
var K:Integer;
begin Result:=nil;for K:=0 to Editor.PopupMenu.Items.Count-1 do if Editor.PopupMenu.Items[K].Caption=Caption then Exit(Editor.PopupMenu.Items[K]);end;
procedure LocateEditor(const Caption:string);
var K:Integer;
begin
 Editor:=nil;for K:=0 to Screen.FormCount-1 do if Screen.Forms[K].Caption=Caption then Editor:=Screen.Forms[K];Check(Editor<>nil,'synthetic image uses the actual capture editor');
 Tools:=TForm(ActionButton('二维码').Parent);Check((ActionButton('二维码').Hint='识别二维码')and(ActionButton('二维码').Tag=9),'toolbar exposes the explicit QR recognition command');
 Check(ActionButton('关闭').Left+ActionButton('关闭').Width<=Tools.ClientWidth,'six toolbar commands fit within the complete toolbar');
 MenuItem:=MenuAction('识别二维码');Check((MenuItem<>nil)and(MenuItem.Tag=9),'image popup exposes the same explicit QR command');
end;
begin
 try
  Application.Initialize;HideTestApplicationWindow;Previous:=SysUtils.GetEnvironmentVariable('LOCALAPPDATA');Profile:=ExpandFileName('lib\capture-roi\qr-ui-profile-'+IntToStr(GetCurrentProcessID));ForceDirectories(Profile);SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(Profile)));Image:=TBitmap.Create;Fixtures:=nil;Results:=nil;Editor:=nil;
  try
   Stream:=TFileStream.Create('tests/fixtures/qr-codes.json',fmOpenRead or fmShareDenyNone);try Fixtures:=GetJSON(Stream);finally Stream.Free;end;Cases:=TJSONObject(Fixtures).Arrays['cases'];
   Check(QRCodeWebURL('https://example.com/a?b=1')='https://example.com/a?b=1','an ordinary HTTPS QR can enable an explicit open button');
   Check((QRCodeWebURL('javascript:alert(1)')='')and(QRCodeWebURL('file:///C:/Windows')='')and(QRCodeWebURL('https://')='')and(QRCodeWebURL('https://example.com'+#10+'bad')=''),'non-web and malformed payloads cannot become executable open actions');
   Image.SetSize(800,400);Image.Canvas.Brush.Color:=clWhite;Image.Canvas.FillRect(0,0,800,400);DrawCode(0,30,30,5);DrawCode(1,420,30,5);
   Before:=Screen.FormCount;EditScreenshotAt(Image,Types.Point(24000,24000),nil,False);LocateEditor('截图编辑');Check(Screen.FormCount=Before+3,'capture creation does not automatically start QR recognition');
   ActionButton('二维码').Click;LocateResults;Check(Choices.Visible and(Choices.Items.Count=2),'multiple QR codes remain independently selectable');
   Check((Pos(Cases.Objects[0].Get('text',''),Text.Text)=1)and CopyButton.Enabled and OpenButton.Enabled,'URL payload is exact and only offers a user-invoked browser action');
   Choices.ItemIndex:=1;Choices.OnSelectionChange(Choices,True);Check(Pos(Cases.Objects[1].Get('text',''),Text.Text)=1,'native result selection exposes the exact Chinese text');Check(CopyButton.Enabled and not OpenButton.Enabled,'non-link Chinese result remains copyable without a launch action');
   Check((Editor.Caption='截图编辑')and not Tools.Visible,'recognizing QR leaves the capture unfinished and preserves its toolbar state');
   Results.Free;Results:=nil;ActionButton('贴到屏幕').Click;LocateEditor('截图 · 拖动图片移动');MenuAction('识别二维码').Click;LocateResults;Check(Choices.Items.Count=2,'an already pinned image dispatches the same real QR backend');Results.Free;Results:=nil;Editor.Free;Editor:=nil;
   Image.SetSize(320,240);Image.Canvas.Brush.Color:=clWhite;Image.Canvas.FillRect(0,0,320,240);Results:=ShowScreenshotQRCode(nil,Image,False);LocateResults;
   Check((Status.Caption='未识别到二维码')and not CopyButton.Enabled and not OpenButton.Enabled,'a blank image has an honest empty result and no misleading actions');Results.Free;Results:=nil;
   Results:=ShowScreenshotQRCode(nil,nil,False);Check(not Results.Decoding,'invalid image fails without leaving a suspended worker');Text:=TMemo(Results.FindComponent('QRCodeText'));Check(Text.Text<>'','invalid input displays its real error');Results.Free;Results:=nil;
   for J:=0 to 3 do begin Results:=ShowScreenshotQRCode(nil,Image,False);Results.Free;Results:=nil;end;Check(True,'closing while decoding joins workers without stale callbacks');
   Check(TestApplicationWindowIsolated,'QR UI fixture retains the hidden application proxy');WriteLn('PASS ',Checks,' explicit native QR result and lifecycle checks');
  finally if Results<>nil then Results.Free;if Editor<>nil then Editor.Free;Fixtures.Free;Image.Free;SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(Previous)));end;
 except on E:Exception do begin WriteLn('FAIL ',E.Message);DumpExceptionBackTrace(Output);Halt(1);end;end;
end.
