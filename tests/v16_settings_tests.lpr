program V16SettingsTests;

{$mode objfpc}{$H+}{$codepage utf8}
{$R ../app.res}

uses Interfaces,Forms,Classes,SysUtils,Types,Windows,Controls,Graphics,StdCtrls,ComCtrls,
  ExtCtrls,Spin,fpjson,LMessages,SettingsDialog,V16Pages,DesktopServices,WidgetModel,V16Storage,AppConfig;

type
  TDriver=class
    Cancelled:Integer;
    procedure Cancel(Sender:TObject);
  end;

var F:TClockSettingsForm;Clock:TClockPage;Cursor:TCursorPage;Nav:TListBox;Pages:TPageControl;
    Filter,Instances,CursorFilter,Roles:TComboBox;Grid,ConfigGrid,CursorGrid:TScrollBox;
    NameEdit:TEdit;HotX,HotY:TSpinEdit;SaveButton,CancelButton,CopyButton,DeleteButton:TButton;
    C,D,CopyModel:TClockInstance;Driver:TDriver;I,J,PPI,Checks,X,Y,OldX,OldY,OldCount:Integer;
    Base,OldBase,Before,After,OldName:string;Bitmap:TBitmap;NewList:TClockCollection;Temporary:TClockInstance;AdjustButton:TButton;

procedure Check(OK:Boolean;const S:string);
begin Inc(Checks);if not OK then raise Exception.Create(S);WriteLn('PASS ',S);end;

procedure TDriver.Cancel(Sender:TObject);
begin Inc(Cancelled);end;

function Owned(Owner:TComponent;Kind:TClass;const Caption:string=''):TComponent;
var K:Integer;O:TComponent;Text:string;
begin
  Result:=nil;
  for K:=0 to Owner.ComponentCount-1 do begin
    O:=Owner.Components[K];if not O.InheritsFrom(Kind)then Continue;Text:='';
    if O is TButton then Text:=TButton(O).Caption;
    if(Caption='')or(Text=Caption)then Exit(O);
  end;
end;

procedure Handles(P:TWinControl);
var K:Integer;
begin P.HandleNeeded;for K:=0 to P.ControlCount-1 do if P.Controls[K]is TWinControl then Handles(TWinControl(P.Controls[K]));end;

function SelectedModel:TClockInstance;
begin Result:=TClockInstance(Instances.Items.Objects[Instances.ItemIndex]);end;

procedure ClockFilter(Index:Integer);
begin Filter.ItemIndex:=Index;Filter.OnChange(Filter);end;

procedure CheckGridDPI(const S:string);
var K,N:Integer;P:TPaintBox;
begin
  N:=0;
  for K:=0 to Grid.ControlCount-1 do if Grid.Controls[K]is TPaintBox then begin
    P:=TPaintBox(Grid.Controls[K]);
    Check(Abs(P.Width-MulDiv(102,PPI,96))<=1,S+' preview width '+IntToStr(N));
    Check(Abs(P.Left-MulDiv((N mod 3)*110,PPI,96))<=1,S+' preview column '+IntToStr(N));
    Check(Abs(P.Top-MulDiv((N div 3)*112,PPI,96))<=1,S+' preview row '+IntToStr(N));Inc(N);
  end;
  Check(N>0,S+' has previews');
end;

procedure CheckConfigDPI;
var K:Integer;P:TPanel;
begin
  for K:=0 to Clock.ComponentCount-1 do if(Clock.Components[K]is TPanel)and not(Clock.Components[K]is TScrollBox)then begin
    P:=TPanel(Clock.Components[K]);
    if(P.Parent=ConfigGrid)and P.Visible and(P.ControlCount>3)then
      Check(Abs(P.Top-MulDiv(754,PPI,96))<=1,'selected work/world config remains aligned at '+IntToStr(PPI));
  end;
end;

procedure PreviewWithoutCommit;
var K:Integer;P:TPaintBox;
begin
  for K:=0 to Clock.ComponentCount-1 do if Clock.Components[K]is TPaintBox then begin P:=TPaintBox(Clock.Components[K]);if P.Parent=ConfigGrid then begin P.OnPaint(P);Exit;end;end;
end;

function CursorInkWidth:Integer;
var Preview:TPaintBox;K,XX,YY,Leftmost,Rightmost:Integer;Background:TColor;
begin
  Preview:=TPaintBox(Owned(Cursor,TPaintBox));
  Bitmap.SetSize(Preview.Width,Preview.Height);Preview.Perform(LM_PAINT,Bitmap.Canvas.Handle,0);
  Background:=Bitmap.Canvas.Pixels[Preview.Width-1,0];Leftmost:=Preview.Width;Rightmost:=-1;
  // Exclude the theme caption; measure the picture and hotspot marker only.
  for YY:=0 to MulDiv(87,Preview.Height,110)do for XX:=0 to Preview.Width-1 do
    if Bitmap.Canvas.Pixels[XX,YY]<>Background then begin Leftmost:=Min(Leftmost,XX);Rightmost:=Max(Rightmost,XX);end;
  Result:=Rightmost-Leftmost+1;
end;

begin
  Application.Initialize;OldBase:=SysUtils.GetEnvironmentVariable('LOCALAPPDATA');
  Base:=ExpandFileName('lib\tests\v16-settings-'+IntToStr(GetCurrentProcessId));ForceDirectories(Base);SetEnvironmentVariable('LOCALAPPDATA',PChar(Base));
  Driver:=TDriver.Create;Bitmap:=TBitmap.Create;F:=nil;
  try
    try
      C:=Services.Clocks.Collection.Add(12);C.Name:='first';C.Enabled:=False;
      D:=Services.Clocks.Collection.Add(20);D.Name:='second';D.Enabled:=False;
      F:=TClockSettingsForm.CreateSettings(nil,LoadConfig);F.OnCancel:=@Driver.Cancel;
      Nav:=TListBox(Owned(F,TListBox));Pages:=TPageControl(Owned(F,TPageControl));Clock:=TClockPage(Owned(F,TClockPage));Cursor:=TCursorPage(Owned(F,TCursorPage));
      SaveButton:=TButton(Owned(F,TButton,'保存'));CancelButton:=TButton(Owned(F,TButton,'取消'));
      Check((Nav<>nil)and(Nav.Items.Count=10)and(Pages.PageCount=9),'ten navigation destinations share nine native panes');
      Check((F.ClientWidth*96 div F.PixelsPerInch=720)and(F.ClientHeight*96 div F.PixelsPerInch=540),'720x540 logical native window');
      for I:=0 to 9 do begin F.SelectToolPage(I);Check((Nav.ItemIndex=I)and((I<2)or(Pages.ActivePageIndex=I-1)),'navigation '+IntToStr(I));end;
      F.SelectClock(C);
      Filter:=nil;Instances:=nil;Grid:=nil;ConfigGrid:=nil;NameEdit:=nil;
      for I:=0 to Clock.ComponentCount-1 do begin
        if Clock.Components[I]is TComboBox then with TComboBox(Clock.Components[I])do begin if(Items.Count=7)and(Items[0]='已启用')then Filter:=TComboBox(Clock.Components[I]);if(Items.Count>0)and(Items.Objects[0]<>nil)then Instances:=TComboBox(Clock.Components[I]);end;
        if Clock.Components[I]is TScrollBox then begin if TScrollBox(Clock.Components[I]).Left=0 then Grid:=TScrollBox(Clock.Components[I])else ConfigGrid:=TScrollBox(Clock.Components[I]);end;
        if(Clock.Components[I]is TEdit)and(TEdit(Clock.Components[I]).TextHint='实例名称')then NameEdit:=TEdit(Clock.Components[I]);
      end;
      Check(Assigned(Filter)and Assigned(Instances)and Assigned(Grid)and Assigned(ConfigGrid)and Assigned(NameEdit),'clock editor and native instance/filter controls available');
      F.Position:=poDesigned;F.ShowInTaskbar:=stNever;Handles(F);F.SetBounds(10000,10000,F.Width,F.Height);SetWindowLongPtr(F.Handle,GWL_EXSTYLE,GetWindowLongPtr(F.Handle,GWL_EXSTYLE)or WS_EX_NOACTIVATE or WS_EX_TOOLWINDOW);F.Scaled:=False;
      for J:=0 to 2 do begin
        PPI:=96+J*48;F.AutoAdjustLayout(lapAutoAdjustForDPI,F.PixelsPerInch,PPI,1,1);
        Check((Abs(F.ClientWidth-MulDiv(720,PPI,96))<=1)and(Abs(F.ClientHeight-MulDiv(540,PPI,96))<=1),'window scales to '+IntToStr(PPI));
        ClockFilter(4);CheckGridDPI('DPI '+IntToStr(PPI));Clock.SelectInstance(C);CheckConfigDPI;
        Clock.SelectInstance(D);CheckConfigDPI;ClockFilter(3);CheckGridDPI('dynamic filter '+IntToStr(PPI));
        Check(SaveButton.Top+SaveButton.Height<=F.ClientHeight,'save button remains inside window at '+IntToStr(PPI));
      end;
      F.AutoAdjustLayout(lapAutoAdjustForDPI,F.PixelsPerInch,96,1,1);PPI:=96;Clock.SelectInstance(C);
      Before:=C.JSON.AsJSON;OldName:=C.Name;NameEdit.Text:='uncommitted edit';PreviewWithoutCommit;
      After:=C.JSON.AsJSON;Check(Before=After,'live preview does not mutate actual clock model');
      Clock.SelectInstance(D);Clock.SelectInstance(C);Check(C.Name=OldName,'switching instance does not implicitly save edits');
      NameEdit.Text:='cancelled edit';CancelButton.Click;Check((Driver.Cancelled=1)and(C.Name=OldName),'cancel leaves the collection unchanged');
      Clock.SelectInstance(C);NameEdit.Text:='saved first';F.SelectClock(C);NameEdit.Text:='saved first';SaveButton.Click;
      Check(C.Name='saved first','explicit save applies clock fields');NewList:=TClockCollection.Create;try Check((NewList.Count=2)and(NewList.Item(0).Name='saved first'),'saved independent clock configuration survives reload');finally NewList.Free;end;
      CopyButton:=TButton(Owned(Clock,TButton,'增加同款实例'));DeleteButton:=TButton(Owned(Clock,TButton,'删除当前实例'));OldCount:=Services.Clocks.Collection.Count;CopyButton.Click;CopyModel:=SelectedModel;
      CopyModel.Enabled:=False;Services.Clocks.Refresh;
      Check((Services.Clocks.Collection.Count=OldCount+1)and(CopyModel.ID<>C.ID)and(CopyModel.TemplateIndex=C.TemplateIndex),'same-style duplicate has an independent identifier');
      DeleteButton.Click;Check(Services.Clocks.Collection.Count=OldCount,'delete removes only the selected duplicate');Check(C.Name='saved first','deleting duplicate preserves original');
      F.SelectToolPage(6);Roles:=nil;CursorFilter:=nil;HotX:=nil;HotY:=nil;CursorGrid:=nil;
      for I:=0 to Cursor.ComponentCount-1 do begin
        if Cursor.Components[I]is TComboBox then begin if TComboBox(Cursor.Components[I]).Items.Count=17 then Roles:=TComboBox(Cursor.Components[I]);if TComboBox(Cursor.Components[I]).Items.Count=4 then CursorFilter:=TComboBox(Cursor.Components[I]);end;
        if(Cursor.Components[I]is TSpinEdit)and(TSpinEdit(Cursor.Components[I]).MaxValue=39)then if HotX=nil then HotX:=TSpinEdit(Cursor.Components[I])else HotY:=TSpinEdit(Cursor.Components[I]);
        if(Cursor.Components[I]is TScrollBox)and(TScrollBox(Cursor.Components[I]).Left=0)then CursorGrid:=TScrollBox(Cursor.Components[I]);
      end;
      Check(Assigned(Roles)and Assigned(HotX)and Assigned(HotY),'all 17 cursor roles have editable hotspot controls');
      Check((Services.Cursors.Count=25)and(Services.Cursors.Theme(0).Name='爱坤'),'25 cursor themes place Aikun first');
      Roles.ItemIndex:=0;Roles.OnChange(Roles);OldX:=CursorInkWidth;Check(OldX>40,'cursor picture has visible ink in native offscreen paint');
      for J:=1 to 2 do begin
        PPI:=96+J*48;F.AutoAdjustLayout(lapAutoAdjustForDPI,F.PixelsPerInch,PPI,1,1);X:=CursorInkWidth;
        Check(Abs(X*96-OldX*PPI)<=5*PPI,'cursor preview picture scales proportionally at '+IntToStr(PPI));
        CursorFilter.ItemIndex:=1;CursorFilter.OnChange(CursorFilter);
        for I:=0 to CursorGrid.ControlCount-1 do if CursorGrid.Controls[I]is TPanel then begin
          Check(Abs(CursorGrid.Controls[I].Width-MulDiv(102,PPI,96))<=1,'rebuilt cursor tile width at '+IntToStr(PPI));Break;
        end;
      end;
      F.AutoAdjustLayout(lapAutoAdjustForDPI,F.PixelsPerInch,96,1,1);PPI:=96;
      for I:=0 to 16 do begin Roles.ItemIndex:=I;Roles.OnChange(Roles);Services.Cursors.GetHotspot(I,X,Y);Check((HotX.Value=X)and(HotY.Value=Y),'cursor role '+IntToStr(I)+' loads its hotspot');OldX:=X;OldY:=Y;HotX.Value:=(X+1)mod 40;HotY.Value:=(Y+2)mod 40;Services.Cursors.GetHotspot(I,X,Y);Check((X=HotX.Value)and(Y=HotY.Value),'cursor role '+IntToStr(I)+' updates only its hotspot');HotX.Value:=OldX;HotY.Value:=OldY;end;
      Check(not Services.Cursors.Enabled,'cursor UI testing never applies a global system scheme');
      F.SelectToolPage(7);AdjustButton:=TButton(Owned(Clock,TButton,'调整位置'));
      for I:=14 to 19 do begin
        Temporary:=TClockInstance.Create(I);
        try Clock.SelectInstance(Temporary);Check(AdjustButton.Visible,'timer style '+IntToStr(I)+' retains an adjust-position entry');
          Check(AdjustButton.Top>MulDiv(164,F.PixelsPerInch,96),'timer adjustment does not cover start and reset controls');
        finally Clock.SelectInstance(C);Temporary.Free;end;
      end;
      WriteLn('PASS ',Checks,' V16 settings checks');
    except on E:Exception do begin WriteLn('FAIL ',E.ClassName,': ',E.Message);Halt(1);end;end;
  finally F.Free;Bitmap.Free;Driver.Free;StopServices;SetEnvironmentVariable('LOCALAPPDATA',PChar(OldBase));end;
end.
