program EditorShortcutsUITests;
{$mode objfpc}{$H+}{$codepage utf8}
{$R ../app.res}
uses Interfaces,Forms,Classes,SysUtils,Types,Windows,Graphics,Controls,StdCtrls,ExtCtrls,
  Menus,LMessages,SettingsDialog,AppConfig,ToolsConfig,ActionShortcuts,ConfigStore,DesktopServices,ScreenSelector,fpjson,TestWindowIsolation;
type
  TDriver=class
    Count,Cancelled:Integer;Last:TCaptureAction;
    procedure Command(Action:TCaptureAction;Image:TBitmap);
    procedure Cancel(Sender:TObject);
  end;
  TFormAccess=class(TForm)
    procedure SyncMenuKeys;
  end;
var F:TClockSettingsForm;Driver:TDriver;Draft:TActionShortcuts;B:TBitmap;Pin:TForm;Selector:TScreenSelector;
  CopyBox,SaveBox,HoldBox,FormatBox,UndoBox,RedoBox:TComboBox;SaveButton,CancelButton,ResetButton:TButton;
  Picture:TPaintBox;MenuItem:TMenuItem;I,Before,Checks:Integer;Key:Word;Previous,Base:string;Tools:TDesktopToolsConfig;Data:TJSONData;
  BindingAction:TEditorAction;PPI:Integer;ImageWork:TRect;ImageTools,Editing:TForm;
procedure Check(OK:Boolean;const S:string);
begin Inc(Checks);if not OK then raise Exception.Create(S);WriteLn('PASS ',S);end;
procedure TDriver.Command(Action:TCaptureAction;Image:TBitmap);
begin Inc(Count);Last:=Action;end;
procedure TDriver.Cancel(Sender:TObject);begin Inc(Cancelled);end;
procedure TFormAccess.SyncMenuKeys;
var Message:TLMKey;
begin FillChar(Message,SizeOf(Message),0);Message.Msg:=LM_KEYDOWN;IsShortCut(Message);end;
function Button(const Caption:string):TButton;
var K:Integer;
begin Result:=nil;for K:=0 to F.ComponentCount-1 do if(F.Components[K]is TButton)and(TButton(F.Components[K]).Caption=Caption)then Exit(TButton(F.Components[K]));end;
function Box(Action:TEditorAction):TComboBox;
begin Result:=TComboBox(F.FindComponent('EditorShortcut_'+EditorActionName(Action)));end;
function GlobalField(const Value:string):TComboBox;
var K:Integer;E:TComboBox;
begin
  Result:=nil;for K:=0 to F.ComponentCount-1 do if(F.Components[K]is TComboBox)and(Pos('GlobalHotkey_',F.Components[K].Name)=1)then begin
    E:=TComboBox(F.Components[K]);if GlobalHotkeyChoiceValue(E.Text)=Value then Exit(E);
  end;
end;
procedure SetGlobalKey(const OldValue,Value:string);
var Combo:TComboBox;
begin Combo:=GlobalField(OldValue);Check(Combo<>nil,'configured global choice exists');Combo.ItemIndex:=Combo.Items.IndexOf(GlobalHotkeyChoiceCaption(Value));Check(Combo.ItemIndex>=0,'new global choice exists');Combo.OnChange(Combo);end;
procedure SelectChoice(Action:TEditorAction;const Choice:string);
var K:Integer;Combo:TComboBox;
begin Combo:=Box(Action);for K:=0 to Combo.Items.Count-1 do if EditorChoiceID(Action,K)=Choice then begin Combo.ItemIndex:=K;Combo.OnChange(Combo);Exit;end;raise Exception.Create('Choice not found: '+Choice);end;
function ImageWindow:TForm;
var K:Integer;
begin Result:=nil;for K:=0 to Screen.FormCount-1 do if Screen.Forms[K].Caption='截图 · 拖动图片移动'then Exit(Screen.Forms[K]);end;
function ImageToolbar(Image:TForm):TForm;
var K:Integer;
begin Result:=nil;for K:=0 to Screen.FormCount-1 do if(Screen.Forms[K].Caption=UTF8String('截图工具'))and(Screen.Forms[K].PopupParent=Image)then Exit(Screen.Forms[K]);end;
function FindMenu(Parent:TMenuItem;const Caption:string):TMenuItem;
var K:Integer;
begin Result:=nil;for K:=0 to Parent.Count-1 do begin if Parent[K].Caption=Caption then Exit(Parent[K]);Result:=FindMenu(Parent[K],Caption);if Result<>nil then Exit;end;end;
procedure OpenSettings;
begin
  F:=TClockSettingsForm.CreateSettings(nil,LoadConfig);F.OnCancel:=@Driver.Cancel;F.Position:=poDesigned;F.SetBounds(20000,20000,F.Width,F.Height);F.ShowInTaskbar:=stNever;
  F.SelectToolPage(8);SaveButton:=Button('保存');CancelButton:=Button('取消');ResetButton:=Button('恢复默认');
end;
begin
  Application.Initialize;Previous:=SysUtils.GetEnvironmentVariable('LOCALAPPDATA');Base:=ExpandFileName('lib\tests\editor-shortcut-ui-'+IntToStr(GetCurrentProcessId));ForceDirectories(Base);SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(Base)));
  Tools:=LoadToolsConfig;Tools.ScreenshotDir:=Base+'\screenshots';Tools.RecordDir:=Base+'\recordings';ForceDirectories(Tools.ScreenshotDir);ForceDirectories(Tools.RecordDir);SaveToolsConfig(Tools);
  InitializeTestDesktopServices;HideTestApplicationWindow;
  Driver:=TDriver.Create;F:=nil;Pin:=nil;Selector:=nil;B:=TBitmap.Create;
  try
    try
      OpenSettings;
      for I:=Ord(Low(TEditorAction))to Ord(High(TEditorAction))do Check((Box(TEditorAction(I))<>nil)and(Box(TEditorAction(I)).Style=csDropDownList),'editable action is a real native dropdown '+EditorActionName(TEditorAction(I)));
      for I:=0 to 2 do begin
        PPI:=96+I*48;F.AutoAdjustLayout(lapAutoAdjustForDPI,F.PixelsPerInch,PPI,1,1);
        for BindingAction:=Low(TEditorAction)to High(TEditorAction)do begin
          Check((Abs(Box(BindingAction).Left-MulDiv(324,PPI,96))<=1)and(Abs(Box(BindingAction).Width-MulDiv(220,PPI,96))<=1),'local dropdown width/alignment at '+IntToStr(PPI)+' '+EditorActionName(BindingAction));
          Check(Abs(Box(BindingAction).Top-MulDiv(36+Ord(BindingAction)*38,PPI,96))<=1,'local dropdown row spacing at '+IntToStr(PPI)+' '+EditorActionName(BindingAction));
        end;
      end;
      F.AutoAdjustLayout(lapAutoAdjustForDPI,F.PixelsPerInch,96,1,1);
      CopyBox:=Box(eaCopy);SaveBox:=Box(eaSave);HoldBox:=Box(eaInspectorHold);FormatBox:=Box(eaColorFormat);UndoBox:=Box(eaUndo);RedoBox:=Box(eaRedo);
      Check(not F.EditingHotkey,'local dropdowns do not suspend global shortcut registration');
      SelectChoice(eaCopy,'Ctrl+Shift+C');Check(EditorShortcutMatches(eaCopy,Ord('C'),[ssCtrl]),'dropdown editing does not change runtime before Save');
      CancelButton.Click;Check(CopyBox.ItemIndex=0,'Cancel restores the saved dropdown selection');Data:=LoadConfigValue('actionShortcuts');try Check(Data=nil,'cancelled local changes create no shortcuts section');finally Data.Free;end;
      SelectChoice(eaUndo,'Ctrl+Shift+Z');SelectChoice(eaRedo,'Ctrl+Shift+Z');Check(not SaveButton.Enabled,'a real conflict disables Save');
      ResetButton.Click;Check(SaveButton.Enabled and(UndoBox.ItemIndex=0)and(RedoBox.ItemIndex=0),'restore defaults resolves the draft conflict');
      SelectChoice(eaOCR,'F8');SetGlobalKey('F1','F8');Check(not SaveButton.Enabled,'a user-selected global key cannot steal a local dropdown action');
      SetGlobalKey('F8','F1');Check(SaveButton.Enabled,'resolving the global conflict immediately re-enables Save');CancelButton.Click;
      SelectChoice(eaInspectorHold,'None');Check(not FormatBox.Enabled and not Box(eaColorCopy).Enabled,'stopping the inspector disables its dependent subkey dropdowns');CancelButton.Click;
      SelectChoice(eaInspectorHold,'Ctrl+Alt');Check(Pos('Ctrl+Alt+',FormatBox.Items[0])=1,'hold choice updates dependent visible combinations');
      CancelButton.Click;Check(EditorShortcutCaption(eaInspectorHold)='Alt','cancelling hold changes preserves active inspector behavior');
      SelectChoice(eaSave,'Ctrl+Shift+S');SelectChoice(eaOCR,'Ctrl+O');SaveButton.Click;
      Check(EditorShortcutMatches(eaSave,Ord('S'),[ssCtrl,ssShift])and not EditorShortcutMatches(eaSave,Ord('S'),[ssCtrl]),'Save activates the selected real runtime key');
      F.SelectToolPage(2);SetGlobalKey('F1','Ctrl+C');Check(not SaveButton.Enabled,'screenshot-page global edits are validated against active local keys too');
      SetGlobalKey('Ctrl+C','F1');Check(SaveButton.Enabled,'fixing the feature-page global key clears its conflict');F.SelectToolPage(8);
      F.Free;F:=nil;OpenSettings;Check(Box(eaSave).ItemIndex=1,'new settings window restores the saved key selection');
      SelectChoice(eaSave,'Alt+S');F.Close;F.Free;F:=nil;OpenSettings;Check(Box(eaSave).ItemIndex=1,'window close discards an unsaved dropdown change');
      B.SetSize(200,140);B.Canvas.Brush.Color:=clWhite;B.Canvas.FillRect(0,0,200,140);ShowScreenshotAt(B,Types.Point(20000,20000),@Driver.Command,False);Pin:=ImageWindow;
      Check(Pin<>nil,'hidden screenshot fixture uses the real pinned-image editor');
      ImageWork:=Screen.PrimaryMonitor.WorkareaRect;Pin.SetBounds(ImageWork.Left+64,ImageWork.Top+64,200,140);ImageTools:=ImageToolbar(Pin);
      Check((ImageTools<>nil)and(ImageTools.Top>=Pin.Top+Pin.Height+MulDiv(8,Screen.PrimaryMonitor.PixelsPerInch,96)),'pinned-image toolbar is entirely below the image when space permits');
      Pin.SetBounds(ImageWork.Left+64,ImageWork.Bottom-148,200,140);
      Application.ProcessMessages;
      Check(ImageTools.Top+ImageTools.Height<=Pin.Top-MulDiv(8,Screen.PrimaryMonitor.PixelsPerInch,96),Format('pinned-image toolbar flips above at the bottom edge (image %d..%d, toolbar %d..%d)',[Pin.Top,Pin.Top+Pin.Height,ImageTools.Top,ImageTools.Top+ImageTools.Height]));
      EditScreenshotAt(B,Types.Point(ImageWork.Left+64,ImageWork.Top+64),@Driver.Command,False);Editing:=nil;
      for I:=0 to Screen.FormCount-1 do if Screen.Forms[I].Caption=UTF8String('截图编辑')then Editing:=Screen.Forms[I];
      Check(Editing<>nil,'temporary screenshot editor fixture exists');
      Check(ImageToolbar(Editing).Top>=Editing.Top+Editing.Height+MulDiv(8,Screen.PrimaryMonitor.PixelsPerInch,96),'temporary screenshot editor also keeps the toolbar outside its content');Editing.Free;
      Before:=Driver.Count;Key:=Ord('S');Pin.OnKeyDown(Pin,Key,[ssCtrl]);Check((Driver.Count=Before)and(Key=Ord('S')),'old save key stops invoking the screenshot action');
      Key:=Ord('S');Pin.OnKeyDown(Pin,Key,[ssCtrl,ssShift]);Check((Driver.Count=Before+1)and(Driver.Last=caSave)and(Key=0),'chosen key invokes the actual screenshot save command');
      Key:=Ord('O');Pin.OnKeyDown(Pin,Key,[ssCtrl]);Check(Driver.Last=caOcr,'chosen OCR key invokes only the explicit text-extraction command');
      SelectChoice(eaCopy,'None');SaveButton.Click;TFormAccess(Pin).SyncMenuKeys;
      MenuItem:=FindMenu(Pin.PopupMenu.Items,'复制图像');Check((MenuItem<>nil)and(MenuItem.ShortCut=0),'disabling copy updates an already open native popup accelerator');
      Before:=Driver.Count;Key:=Ord('C');Pin.OnKeyDown(Pin,Key,[ssCtrl]);Check((Driver.Count=Before)and(Key=Ord('C')),'disabled copy keyboard shortcut does not dispatch');
      Picture:=nil;for I:=0 to Pin.ComponentCount-1 do if Pin.Components[I]is TPaintBox then Picture:=TPaintBox(Pin.Components[I]);Check(Picture<>nil,'screenshot exposes its real image gesture surface');
      Picture.OnDblClick(Picture);Check((Driver.Count=Before+1)and(Driver.Last=caCopy),'double click still copies through the independent mouse gesture');
      SelectChoice(eaCopy,'Ctrl+Shift+C');SaveButton.Click;TFormAccess(Pin).SyncMenuKeys;
      Check(MenuItem.ShortCut=EditorShortcutMenuKey(eaCopy),'open screenshot menu switches to the newly saved key');
      SelectChoice(eaCancel,'Ctrl+Q');SaveButton.Click;Selector:=TScreenSelector.CreateSelector(smScreenshot,B);
      Check((Selector.PopupMode=pmExplicit)and(Selector.PopupParent=nil),'capture cancellation has an explicit isolated popup owner');
      Key:=VK_ESCAPE;Selector.OnKeyDown(Selector,Key,[]);Check((Key=VK_ESCAPE)and(Selector.ModalResult=mrNone),'old cancel key is inactive after reassignment');
      Key:=Ord('Q');Selector.OnKeyDown(Selector,Key,[ssCtrl]);Check((Key=0)and(Selector.ModalResult=mrCancel),'selected cancel key is consumed by the screenshot selector');
      WriteLn('PASS ',Checks,' native editor shortcut UI and dispatch checks');
    except on E:Exception do begin WriteLn('FAIL ',E.ClassName,': ',E.Message);DumpExceptionBackTrace(Output);ExitCode:=1;end;end;
  finally Selector.Free;Pin.Free;F.Free;B.Free;Driver.Free;StopServices;ReloadEditorShortcuts;SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(Previous)));end;
end.
