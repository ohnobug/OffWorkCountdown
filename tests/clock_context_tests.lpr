program ClockContextTests;
{$mode objfpc}{$H+}{$codepage utf8}
{$R ../app.res}
uses Interfaces,Forms,Classes,SysUtils,Types,Windows,Controls,StdCtrls,ExtCtrls,Spin,Menus,
  fpjson,ComCtrls,V16Style,WidgetModel,ClockLayoutSession,V16DesktopPreview,ClockDraftDialog,WorkClock,V16Storage,TestWindowIsolation;
type TDialogDriver=class
  Timer:TTimer;Cancel:Boolean;Error:string;Ran:Boolean;
  constructor Create;destructor Destroy;override;procedure Tick(Sender:TObject);
  procedure Invoke(Item:TMenuItem;CancelDialog:Boolean);
end;
var Checks:Integer;Messages,Activation:HHOOK;DialogWindow:HWND;DialogProc:WNDPROC;
    Driver:TDialogDriver;List,Loaded:TClockCollection;A,B,External,Draft,CopyModel:TClockInstance;
    Stage:TClockLayoutStage;Menu:TPopupMenu;Wall:TPaintBox;R:TRect;Dialog:TClockDraftDialog;
    Data:TJSONObject;OldBase,Base,Before,AID,BID:string;I,Kind:Integer;Shift:TShiftInfo;Schedule:TWorkSchedule;
procedure Check(OK:Boolean;const Name:string);
begin Inc(Checks);if not OK then raise Exception.Create(Name);WriteLn('PASS ',Name);end;
function OnDialog(Wnd:HWND;Msg:UINT;WP:WPARAM;LP:LPARAM):LRESULT;stdcall;
var P:PWindowPos;
begin Result:=CallWindowProcW(DialogProc,Wnd,Msg,WP,LP);if Msg=WM_WINDOWPOSCHANGING then begin P:=PWindowPos(LP);P^.x:=20000;P^.y:=20000;P^.flags:=P^.flags and not SWP_NOMOVE;end;if Msg=WM_NCDESTROY then begin DialogWindow:=0;DialogProc:=nil;end;end;
function DialogMessages(Code:Integer;WP:WPARAM;LP:LPARAM):LRESULT;stdcall;
var M:PCWPSTRUCT;C:TWinControl;
begin
  if Code>=0 then begin M:=PCWPSTRUCT(LP);C:=FindControl(M^.hwnd);if(C<>nil)and(C.Name='ClockDraftDialog')and(DialogWindow=0)then begin
    DialogWindow:=M^.hwnd;DialogProc:=WNDPROC(SetWindowLongPtrW(DialogWindow,GWLP_WNDPROC,PtrInt(@OnDialog)));
    SetWindowLongPtrW(DialogWindow,GWL_EXSTYLE,(GetWindowLongPtrW(DialogWindow,GWL_EXSTYLE)and not WS_EX_APPWINDOW)or WS_EX_NOACTIVATE or WS_EX_TOOLWINDOW);
  end;end;Result:=CallNextHookEx(Messages,Code,WP,LP);
end;
function DialogActivation(Code:Integer;WP:WPARAM;LP:LPARAM):LRESULT;stdcall;
var C:TWinControl;
begin if Code=HCBT_ACTIVATE then begin C:=FindControl(HWND(WP));if(C<>nil)and(C.Name='ClockDraftDialog')then Exit(1);end;Result:=CallNextHookEx(Activation,Code,WP,LP);end;
constructor TDialogDriver.Create;
begin inherited;Timer:=TTimer.Create(nil);Timer.Enabled:=False;Timer.Interval:=20;Timer.OnTimer:=@Tick;end;
destructor TDialogDriver.Destroy;begin Timer.Free;inherited;end;
procedure TDialogDriver.Tick(Sender:TObject);
var K,BeforeCount:Integer;F:TForm;Rect:TRect;Button:TButton;Field:TEdit;
begin
  F:=nil;for K:=0 to Screen.FormCount-1 do if(Screen.Forms[K].Name='ClockDraftDialog')and Screen.Forms[K].Visible then F:=Screen.Forms[K];
  if F=nil then Exit;Timer.Enabled:=False;
  try
    GetWindowRect(F.Handle,Rect);Check((Rect.Left>=9000)and(Rect.Top>=9000),'actual configure menu opens an offscreen native dialog');
    Check(TestApplicationWindowIsolated,'application proxy remains taskbar-isolated during the actual configure modal');
    Field:=TEdit(F.FindComponent('ClockDraftName'));Field.Text:='edited in stage';Field.SelStart:=0;Field.SelLength:=1;BeforeCount:=Stage.Session.Count;
    SendMessageW(Field.Handle,WM_KEYDOWN,VK_DELETE,0);SendMessageW(Field.Handle,WM_KEYUP,VK_DELETE,0);
    Check((Field.Text<>'edited in stage')and(Stage.Session.Count=BeforeCount)and(Stage.SelectedClock<>nil),'Delete in native configuration text edits text without deleting the stage clock');
    Field.Text:='edited in stage';TSpinEdit(F.FindComponent('ClockDraftScale')).Value:=150;
    if Cancel then Button:=TButton(F.FindComponent('ClockDraftCancel'))else Button:=TButton(F.FindComponent('ClockDraftApply'));
    SendMessageW(Button.Handle,BM_CLICK,0,0);Ran:=True;
  except on E:Exception do begin Error:=E.Message;F.ModalResult:=mrCancel;end;end;
end;
procedure TDialogDriver.Invoke(Item:TMenuItem;CancelDialog:Boolean);
begin Cancel:=CancelDialog;Error:='';Ran:=False;Timer.Enabled:=True;try Item.Click;finally Timer.Enabled:=False;end;if Error<>''then raise Exception.Create(Error);Check(Ran,'configure menu executes its real native apply/cancel action');end;
function DiskState:string;
var O:TJSONObject;
begin O:=LoadState('widgets');try Result:=O.AsJSON;finally O.Free;end;end;
function MenuFor(M:TClockInstance):TPopupMenu;
begin R:=Stage.WidgetRect(M);Result:=Stage.ContextMenuAt(R.Left+20,R.Top+20);end;
begin
  Application.Initialize;HideTestApplicationWindow;OldBase:=SysUtils.GetEnvironmentVariable('LOCALAPPDATA');Base:=ExpandFileName('lib/clock-context/profile-'+IntToStr(GetCurrentProcessId));ForceDirectories(Base);SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(Base)));
  List:=nil;Stage:=nil;Dialog:=nil;Driver:=nil;Messages:=0;Activation:=0;
  try
    try
      List:=TClockCollection.Create;while List.Count>0 do List.Remove(List.Item(0));A:=List.Add(24);B:=List.Add(14);
      R:=Screen.Monitors[0].WorkareaRect;A.X:=R.Left+80;A.Y:=R.Top+180;A.Enabled:=True;A.Name:='original A';AID:=A.ID;
      B.X:=R.Left+340;B.Y:=R.Top+180;B.Enabled:=True;B.Name:='original B';B.AccumulatedMS:=4567;BID:=B.ID;List.Save;Before:=DiskState;
      Stage:=TClockLayoutStage.CreateEditor(nil,List,A.ID);Stage.SetBounds(20000,20000,Stage.Width,Stage.Height);Wall:=TPaintBox(Stage.FindComponent('ClockLayoutCanvas'));
      R:=Stage.WidgetRect(Stage.Session.Find(B.ID));Wall.OnMouseDown(Wall,mbLeft,[],R.Left+20,R.Top+20);Wall.OnMouseUp(Wall,mbLeft,[],R.Left+20,R.Top+20);
      Check(Stage.SelectedClock=Stage.Session.Find(B.ID),'click selects only the clicked instance');
      Wall.OnMouseDown(Wall,mbLeft,[],4,Stage.ClientHeight-4);Check(Stage.SelectedClock=nil,'empty desktop click clears the resize selection');
      Menu:=MenuFor(Stage.Session.Find(A.ID));Check((Menu<>nil)and(Menu.Items.Count=5),'clock right-click offers actions and display selection');
      Check((Menu.Items[0].Caption='配置此时钟')and(Menu.Items[1].Caption='锁定位置')and(Menu.Items[2].Caption='鼠标穿透')and(Menu.Items[3].Caption='删除'),'context labels match configuration, lock, click-through and real deletion');
      Check((Menu.Items[4].Caption='移动到显示器')and(Menu.Items[4].Count=Screen.MonitorCount)and Menu.Items[4].Items[0].Checked,'monitor submenu lists actual displays and current location');
      Menu.Items[1].Click;Menu.Items[2].Click;Draft:=Stage.Session.Find(A.ID);
      Check(Draft.Locked and Draft.ClickThrough and not A.Locked and not A.ClickThrough,'context switches change only the stage draft');
      Menu:=MenuFor(Draft);Check(Menu.Items[1].Checked and Menu.Items[2].Checked,'context checkmarks reflect the selected draft');
      Messages:=SetWindowsHookExW(WH_CALLWNDPROC,@DialogMessages,0,GetCurrentThreadID);Activation:=SetWindowsHookExW(WH_CBT,@DialogActivation,0,GetCurrentThreadID);Driver:=TDialogDriver.Create;
      Check((Messages<>0)and(Activation<>0),'configure regression isolates its native modal from user focus');
      Driver.Invoke(Menu.Items[0],True);Check((Draft.Name='original A')and(Draft.Scale=100),'nested Cancel discards configuration edits');
      Driver.Invoke(Menu.Items[0],False);Check((Draft.Name='edited in stage')and(Draft.Scale=150)and(A.Name='original A')and(A.Scale=100),'nested Apply changes the stage draft rather than the formal instance');
      MenuFor(Draft).Items[3].Click;Check((Stage.SelectedClock=nil)and(Stage.Session.Find(AID)=nil)and(List.Count=2),'Delete removes only the draft and clears selection');
      Check(DiskState=Before,'menu configuration, switches and deletion never save early');Stage.Free;Stage:=nil;
      Check((List.Count=2)and(A.Name='original A')and not A.Locked and not A.ClickThrough,'outer Cancel preserves all original instances and settings');
      Stage:=TClockLayoutStage.CreateEditor(nil,List,A.ID);Stage.SetBounds(20000,20000,Stage.Width,Stage.Height);
      MenuFor(Stage.Session.Find(AID)).Items[3].Click;Menu:=MenuFor(Stage.Session.Find(BID));Driver.Invoke(Menu.Items[0],False);
      B.ToggleTimer;External:=List.Add(0);External.Name:='created outside stage';Stage.Session.Commit;
      Check((List.Count=2)and(Stage.Session.Find(AID)=nil)and(B.Name='edited in stage')and(B.Scale=150),'Save matches configuration to stable IDs after deleting an earlier draft');
      Check(B.Running and(B.AccumulatedMS=4567),'configuration Save preserves formal timer runtime');
      Check(External.Name='created outside stage','Save preserves instances created outside the open stage');
      List.Save;Loaded:=TClockCollection.Create;try Check((Loaded.Count=2)and(Loaded.FirstOf(24)=nil),'confirmed deletion is persisted instead of hiding the old instance');finally Loaded.Free;end;
      Stage.Free;Stage:=nil;
      for Kind:=8 to 13 do begin
        Draft:=TClockInstance.Create(Kind);Draft.Schedule.StartMinute:=540;Draft.Schedule.EndMinute:=1080;Draft.Schedule.MorningMinutes:=180;Draft.Schedule.AfternoonMinutes:=300;Draft.Schedule.DailyPayCents:=123456;Draft.Schedule.WorkDaysMask:=127;
        Dialog:=TClockDraftDialog.CreateForClock(nil,Draft,'test');
        Check((TEdit(Dialog.FindComponent('ClockDraftName')).Text='')and(TLabel(Dialog.FindComponent('ClockDraftError')).Caption=''),'blank fields do not expose internal component names');
        TV16Segments(Dialog.FindComponent('ClockDraftSections')).ItemIndex:=1;
        Check(TPageControl(Dialog.FindComponent('ClockDraftTabs')).ActivePageIndex=1,'native configuration sections switch the actual pane');
        Check((TCheckGroup(Dialog.FindComponent('ClockDraftDays')).Items[0]='周一')and(TCheckGroup(Dialog.FindComponent('ClockDraftDays')).Items[6]='周日'),'all seven workday names display correctly');
        Check((Dialog.FindComponent('ClockDraftLunchAt')<>nil)=(Kind in[9,11,12]),'break fields follow work-time needs for style '+IntToStr(Kind));
        Check((Dialog.FindComponent('ClockDraftPay')<>nil)=(Kind in[11,12]),'pay field follows income needs for style '+IntToStr(Kind));
        Check(Dialog.FindComponent('ClockDraftDays')<>nil,'workday selection remains available for style '+IntToStr(Kind));
        if Kind in[8,10,13]then begin
          TEdit(Dialog.FindComponent('ClockDraftStart')).Text:='14:00';TEdit(Dialog.FindComponent('ClockDraftEnd')).Text:='15:00';TButton(Dialog.FindComponent('ClockDraftApply')).Click;
          Check((Dialog.ModalResult=mrOK)and(Draft.Schedule.StartMinute=840)and(Draft.Schedule.EndMinute=900),'shortened pure countdown ignores obsolete hidden paid-hour constraints');
          Check((Draft.Schedule.MorningMinutes=180)and(Draft.Schedule.AfternoonMinutes=300)and(Draft.Schedule.DailyPayCents=123456),'pure countdown preserves stored lunch and pay values');
          Data:=Draft.JSON;CopyModel:=TClockInstance.Create(Kind);try CopyModel.Load(Data);Check((CopyModel.Schedule.StartMinute=840)and(CopyModel.Schedule.EndMinute=900)and(CopyModel.Schedule.DailyPayCents=123456),'model reload keeps shortened times without falling back to defaults');finally CopyModel.Free;Data.Free;end;
          Schedule:=CountdownSchedule(Draft.Schedule);Shift:=CalculateSchedule(EncodeDate(2026,12,4)+EncodeTime(14,30,0,0),Schedule);
          Check((Shift.RemainingMilliseconds=1800000)and(Abs(Shift.Progress-0.5)<0.000001),'pure countdown text and ring measure actual time to the deadline');
        end;
        Dialog.Free;Dialog:=nil;Draft.Free;
      end;
      Schedule.StartMinute:=540;Schedule.EndMinute:=1080;Schedule.MorningMinutes:=180;Schedule.AfternoonMinutes:=300;Schedule.DailyPayCents:=123456;Schedule.WorkDaysMask:=127;
      Shift:=CalculateSchedule(EncodeDate(2026,12,4)+EncodeTime(12,30,0,0),CountdownSchedule(Schedule));
      Check((Shift.RemainingMilliseconds=19800000)and(Abs(Shift.Progress-3.5/9)<0.000001),'pure countdown continues through the stored lunch break');
      Shift:=CalculateSchedule(EncodeDate(2026,12,4)+EncodeTime(12,30,0,0),Schedule);Check((Shift.State=ssBreak)and(Shift.IncomeCents=123456*180 div 480),'income styles retain unpaid-lunch accounting');
      WriteLn('PASS ',Checks,' clock context, configuration, deletion and countdown checks');
    except on E:Exception do begin WriteLn('FAIL ',E.ClassName,': ',E.Message);DumpExceptionBackTrace(Output);ExitCode:=1;end;end;
  finally Dialog.Free;Stage.Free;Driver.Free;if Activation<>0 then UnhookWindowsHookEx(Activation);if Messages<>0 then UnhookWindowsHookEx(Messages);List.Free;SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(OldBase)));end;
end.
