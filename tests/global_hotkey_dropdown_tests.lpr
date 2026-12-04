program GlobalHotkeyDropdownTests;
{$mode objfpc}{$H+}{$codepage utf8}
{$R ../app.res}
uses Interfaces,Forms,Classes,SysUtils,Windows,Controls,StdCtrls,CommCtrl,
 SettingsDialog,ToolsConfig,AppConfig,V16Style,TestWindowIsolation,WorkspaceWindowIsolation;
var F:TClockSettingsForm;Config,Loaded:TDesktopToolsConfig;Choices:TStringList;
 Boxes:array[0..11]of TComboBox;SaveButton,CancelButton:TButton;Nav:TListBox;
 Base,Previous,Legacy:string;I,J,PPI,N,Checks:Integer;M,K:UINT;Info:Windows.TComboBoxInfo;Bounds:Windows.TRect;
procedure Check(OK:Boolean;const S:string);
begin Inc(Checks);if not OK then raise Exception.Create('FAIL '+S);WriteLn('PASS ',S);end;
procedure SelectKey(Index:Integer;const Value:string);
var At:Integer;
begin At:=Boxes[Index].Items.IndexOf(GlobalHotkeyChoiceCaption(Value));Check(At>=0,'requested choice is offered '+Value);Boxes[Index].ItemIndex:=At;Boxes[Index].OnChange(Boxes[Index]);end;
procedure OpenSettings;
var J:Integer;
begin
 F:=TClockSettingsForm.CreateSettings(nil,LoadConfig);F.ShowInTaskbar:=stNever;F.Position:=poDesigned;F.SetBounds(20000,20000,F.Width,F.Height);
 F.SelectToolPage(8);SaveButton:=nil;CancelButton:=nil;Nav:=nil;
 for J:=0 to 11 do Boxes[J]:=TComboBox(F.FindComponent('GlobalHotkey_'+IntToStr(J)));
 for J:=0 to F.ComponentCount-1 do begin
  if F.Components[J]is TButton then begin if TButton(F.Components[J]).Caption='保存'then SaveButton:=TButton(F.Components[J]);if TButton(F.Components[J]).Caption='取消'then CancelButton:=TButton(F.Components[J]);end;
  if F.Components[J]is TListBox then Nav:=TListBox(F.Components[J]);
 end;
end;
begin
 try
  Application.Initialize;Previous:=SysUtils.GetEnvironmentVariable('LOCALAPPDATA');
  Base:=ExpandFileName('lib\hotkey-dropdowns\profile-'+IntToStr(GetCurrentProcessId)+'-'+IntToStr(GetTickCount64));ForceDirectories(Base);SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(Base)));
  InitializeTestDesktopServices;HideTestApplicationWindow;InstallWorkspaceWindowIsolation;F:=nil;Choices:=TStringList.Create;
  try
   GlobalHotkeyChoices(Choices);Check(Choices[0]='停用','disabled is a distinct visible choice');Check(GlobalHotkeyChoiceValue(Choices[0])='','disabled maps to an empty persisted chord');
   for I:=1 to Choices.Count-1 do Check(ParseHotkey(Choices[I],M,K),'candidate is supported by actual global parser '+Choices[I]);
   Check(Choices.IndexOf('F12')<0,'reserved F12 is never an offered candidate');
   for I:=1 to 24 do if I<>12 then Check(Choices.IndexOf('F'+IntToStr(I))>=0,'function key is offered F'+IntToStr(I));
   Legacy:='Win+Alt+Shift+Q';N:=Choices.Count;GlobalHotkeyChoices(Choices,Legacy);Check((Choices.Count=N+1)and(Choices[Choices.Count-1]=Legacy),'valid custom Win chord is appended without normalization loss');
   GlobalHotkeyChoices(Choices);Check((Choices.Count=N)and(Choices.IndexOf(Legacy)<0),'custom chord does not contaminate cached base candidates');
   Config:=LoadToolsConfig;Config.ScreenshotDir:=Base+'\shots';Config.RecordDir:=Base+'\movies';Config.ScreenshotKey:=Legacy;
   Config.RecordKey:='Alt+F17';Config.RecordStopKey:='Alt+F18';Config.RecordPauseKey:='Alt+F19';Config.LiveKey:='Alt+F20';Config.LiveStopKey:='Alt+F21';SaveToolsConfig(Config);
   OpenSettings;
   Check((Nav<>nil)and(Nav.Items[5]='IM文件共享'),'native navigation uses the requested sharing name');
   Check((SaveButton<>nil)and(CancelButton<>nil),'real save and cancel commands exist');
   Check((Boxes[0].Text=Legacy)and(Boxes[6].Text=Legacy),'both selectors preserve the old custom key');
   Check(F.ToolsValue.ScreenshotKey=Legacy,'opening settings does not replace a custom key with a default');
   SaveButton.Click;Check(LoadToolsConfig.ScreenshotKey=Legacy,'Save preserves the exact previously customized key');
   for I:=0 to 11 do begin
    Check((Boxes[I]is TV16Combo)and(Boxes[I].Style=csDropDownList),'global field is a real readonly native dropdown '+IntToStr(I));
    Check(Assigned(Boxes[I].OnChange)and Assigned(Boxes[I].OnEnter)and Assigned(Boxes[I].OnExit)and Assigned(Boxes[I].OnDropDown)and Assigned(Boxes[I].OnCloseUp),'global field retains complete choice/focus lifecycle '+IntToStr(I));
   end;
   for I:=0 to 5 do begin SelectKey(I,'Ctrl+Alt+F'+IntToStr(13+I));Check(Boxes[I].Text=Boxes[I+6].Text,'feature choice updates its central peer '+IntToStr(I));SelectKey(I+6,'Shift+F'+IntToStr(13+I));Check(Boxes[I].Text=Boxes[I+6].Text,'central choice updates its feature peer '+IntToStr(I));end;
   for J:=0 to 2 do begin
    PPI:=96+J*48;F.AutoAdjustLayout(lapAutoAdjustForDPI,F.PixelsPerInch,PPI,1,1);
    for I:=0 to 11 do begin
     Check(Abs(Boxes[I].Width-MulDiv(150,PPI,96))<=1,'global dropdown retains logical width at '+IntToStr(PPI)+' field '+IntToStr(I));
     Boxes[I].HandleNeeded;N:=Boxes[I].ItemIndex;SendMessageW(Boxes[I].Handle,WM_MOUSEWHEEL,WPARAM(Word(SmallInt(-120)))shl 16,0);
     if I=0 then begin Windows.GetWindowRect(Boxes[I].Handle,Bounds);WriteLn('INFO global combo dpi=',PPI,' LCLHeight=',Boxes[I].Height,' nativeHeight=',Bounds.Bottom-Bounds.Top,' selectionHeight=',SendMessageW(Boxes[I].Handle,CB_GETITEMHEIGHT,WPARAM(-1),0));end;
     Windows.GetWindowRect(Boxes[I].Handle,Bounds);Check((Abs(Boxes[I].Height-MulDiv(31,PPI,96))<=1)and(Abs((Bounds.Bottom-Bounds.Top)-Boxes[I].Height)<=1),'logical and native dropdown heights match at '+IntToStr(PPI));
     Check(Boxes[I].ItemIndex=N,'wheel cannot modify a closed hotkey selection at '+IntToStr(PPI)+' field '+IntToStr(I));
     FillChar(Info,SizeOf(Info),0);Info.cbSize:=SizeOf(Info);Check(Windows.GetComboBoxInfo(Boxes[I].Handle,@Info),'global combo owns a native dropdown list');
     SendMessageW(Info.hwndList,WM_MOUSEWHEEL,WPARAM(Word(SmallInt(-120)))shl 16,0);Check(Boxes[I].ItemIndex=N,'wheel cannot modify the native list choice');
    end;
   end;
   for J:=0 to 2 do begin
    N:=96+J*48;Boxes[0].Font.Height:=-MulDiv(13,N,96);TV16Combo(Boxes[0]).LayoutDPI:=N;Windows.GetWindowRect(Boxes[0].Handle,Bounds);
    Check((Boxes[0].Height=MulDiv(31,N,96))and(Bounds.Bottom-Bounds.Top=Boxes[0].Height),Format('manual monitor DPI %d, layoutDPI=%d LCL=%d native=%d font=%d',[N,TV16Combo(Boxes[0]).LayoutDPI,Boxes[0].Height,Bounds.Bottom-Bounds.Top,Boxes[0].Font.Height]));
   end;
   Boxes[0].ParentFont:=True;TV16Combo(Boxes[0]).LayoutDPI:=PPI;
   for I:=0 to 5 do SelectKey(I,'');Check(F.LiveValue.LiveKey='','live action also consumes disabled as empty');Check(SaveButton.Enabled,'six disabled actions remain a valid savable configuration');SaveButton.Click;
   Loaded:=LoadToolsConfig;Check((Loaded.ScreenshotKey='')and(Loaded.RecordKey='')and(Loaded.RecordStopKey='')and(Loaded.RecordPauseKey='')and(Loaded.LiveKey='')and(Loaded.LiveStopKey=''),'Save persists all six disabled actions as empty strings');
   F.Free;F:=nil;OpenSettings;for I:=0 to 11 do Check((Boxes[I].ItemIndex=0)and(Boxes[I].Text='停用'),'new settings restores disabled selection '+IntToStr(I));
   SelectKey(0,'Ctrl+Alt+F13');CancelButton.Click;Check(LoadToolsConfig.ScreenshotKey='','Cancel never persists an unsaved chosen global key');
   F.Free;F:=nil;OpenSettings;Check(Boxes[0].Text='停用','reopen after Cancel restores the saved choice');
   SelectKey(0,'Ctrl+Alt+F13');
   SaveButton.Click;Loaded:=LoadToolsConfig;Check(Loaded.ScreenshotKey='Ctrl+Alt+F13','the chosen chord is saved through the actual settings action');
   F.Free;F:=nil;OpenSettings;Check((Boxes[0].Text='Ctrl+Alt+F13')and(Boxes[6].Text='Ctrl+Alt+F13'),'reopening restores the chosen chord in both locations');
   Check(TestApplicationWindowIsolated,'the fixture never exposes an application taskbar proxy');Check(TestDesktopWidgetsMatch,'all potential clock windows stay under the isolated test host');
   WriteLn('PASS ',Checks,' native global hotkey dropdown checks');
  finally F.Free;Choices.Free;UninstallWorkspaceWindowIsolation;SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(Previous)));end;
 except on E:Exception do begin WriteLn(E.Message);Halt(1);end;end;
end.
