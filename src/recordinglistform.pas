unit RecordingListForm;
{$mode objfpc}{$H+}{$codepage utf8}
interface
uses Classes, SysUtils, Forms, Controls, Graphics, StdCtrls, ExtCtrls, ComCtrls,
  LCLIntf, Windows, ShellAPI, Dialogs, RecordingLibrary, MediaMetadata, Types, LCLType, LMessages, V16Style;
type
  TRecordingListForm=class(TForm)
  private
    FLibrary:TRecordingLibrary;
    FList:TListView;
    FFolder,FExcluded:string;
    FSubtitle,FEmpty:TLabel;
    FPlay,FShowFile:TButton;
    FTabs:TTabControl;
    FHeader:TPanel;
    FBottom:TPanel;FRefresh:TButton;FTableHeader:TPaintBox;FRowImages:TImageList;
    FCountCaption:string;FOnCountChanged:TNotifyEvent;
    FReloadCount,FScanCount:Integer;
    FLayoutColumns:Boolean;
    FColumnsClientWidth,FColumnsPPI:Integer;
    procedure EnsureColumns(Sender:TObject);
    procedure LayoutColumns(Sender:TObject);
    procedure PaintTableHeader(Sender:TObject);
    procedure DrawRow(Sender:TCustomListView;Item:TListItem;R:TRect;State:TOwnerDrawState);
  private
    FSearch:TEdit;FSearchPanel:TPanel;FMeta:TMetadataThread;FMetaTimer:TTimer;
    procedure SearchChanged(Sender:TObject);
    procedure MetadataReady(Sender:TObject);
    procedure RefreshClicked(Sender:TObject);
    procedure PlayClicked(Sender:TObject);
    procedure ShowFileClicked(Sender:TObject);
    procedure SelectionChanged(Sender:TObject; Item:TListItem; Selected:Boolean);
    procedure CloseList(Sender:TObject; var CloseAction:TCloseAction);
    procedure TabChanged(Sender:TObject);
    function SelectedFile:string;
  public
    constructor CreateList(AOwner:TComponent=nil);
    destructor Destroy; override;
    procedure Reload(const Folder,ExcludedFile,SelectedPath:string);
    procedure AddCompleted(const Path:string; DurationMS:QWord; ImageWidth,ImageHeight:Integer);
    procedure SelectKind(Kind:TMediaKind);
    procedure EmbedIn(Host:TWinControl);
    procedure AttachChrome(Head,Footer:TWinControl);
    procedure ShowChrome(Value:Boolean);
    procedure RefreshViewport;
    property CountCaption:string read FCountCaption;
    property OnCountChanged:TNotifyEvent read FOnCountChanged write FOnCountChanged;
    property CurrentFile:string read SelectedFile;
    property ReloadCount:Integer read FReloadCount;
    property ScanCount:Integer read FScanCount;
  end;
implementation
uses AppConfig, ToolsConfig;
type
  TMediaListView=class(TV16ListView)
  public OnViewportReady:TNotifyEvent;
  protected procedure WndProc(var M:TLMessage);override;
  end;
procedure TMediaListView.WndProc(var M:TLMessage);
begin
  if(M.Msg=LM_PAINT)and Assigned(OnViewportReady)then OnViewportReady(Self);
  inherited WndProc(M);
end;
constructor TRecordingListForm.CreateList(AOwner:TComponent);
var L:TLabel; Panel:TPanel; B:TButton;
  procedure Column(const Caption:string; Width:Integer);
  var C:TListColumn;
  begin C:=FList.Columns.Add; C.Caption:=Caption; C.Width:=Width; end;
begin
  inherited CreateNew(AOwner); Caption:='截图与录像'; Position:=poScreenCenter;
  ClientWidth:=840; ClientHeight:=520; Color:=V16Background; Font.Name:='Microsoft YaHei UI'; Font.Size:=10;
  Constraints.MinWidth:=720; Constraints.MinHeight:=400; OnClose:=@CloseList;
  FLibrary:=TRecordingLibrary.Create(ConfigFileName);
  Panel:=TPanel.Create(Self); Panel.Parent:=Self; Panel.Align:=alTop; Panel.Height:=100; Panel.BevelOuter:=bvNone;
  FHeader:=Panel;
  L:=TLabel.Create(Self); L.Parent:=Panel; L.Caption:='截图与录像'; L.Font.Size:=20; L.Font.Style:=[fsBold]; L.SetBounds(24,16,280,32);
  FSubtitle:=TLabel.Create(Self); FSubtitle.Parent:=Panel; FSubtitle.SetBounds(24,60,680,24); FSubtitle.Font.Color:=$00675B51; FSubtitle.AutoSize:=False;
  FSearchPanel:=TPanel.Create(Self);FSearchPanel.Parent:=Self;FSearchPanel.Align:=alTop;FSearchPanel.Height:=38;FSearchPanel.BevelOuter:=bvNone;
  FSearch:=V16Edit(Self,FSearchPanel,'',8,4,290);FSearch.TextHint:='搜索文件名';FSearch.OnChange:=@SearchChanged;
  Panel:=TPanel.Create(Self); Panel.Parent:=Self; Panel.Align:=alBottom; Panel.Height:=48; Panel.BevelOuter:=bvNone;FBottom:=Panel;Panel.Color:=clWhite;
  FPlay:=TV16Button.Create(Self); FPlay.Parent:=Panel; FPlay.Caption:='播放录像'; FPlay.SetBounds(510,9,72,31); FPlay.OnClick:=@PlayClicked;TV16Button(FPlay).Primary:=True;
  FShowFile:=TV16Button.Create(Self); FShowFile.Parent:=Panel; FShowFile.Caption:='在文件夹中显示'; FShowFile.SetBounds(393,9,111,31); FShowFile.OnClick:=@ShowFileClicked;
  B:=TV16Button.Create(Self); B.Parent:=Panel; B.Caption:='刷新'; B.SetBounds(258,10,51,31); B.OnClick:=@RefreshClicked;FRefresh:=B;
  FTabs:=TTabControl.Create(Self); FTabs.Parent:=Self; FTabs.Align:=alTop; FTabs.Height:=38;
  FTabs.Tabs.Add('截图'); FTabs.Tabs.Add('录像'); FTabs.TabIndex:=0; FTabs.OnChange:=@TabChanged;
  FList:=TMediaListView.Create(Self); FList.Parent:=Self; FList.Align:=alClient; FList.BorderSpacing.Around:=0;FList.Color:=V16Background;FList.BorderStyle:=bsNone;FList.Font.Name:='Microsoft YaHei UI';FList.Font.Height:=-12;
  FList.ShowColumnHeaders:=False;FList.OwnerDraw:=True;FList.OnDrawItem:=@DrawRow;
  FRowImages:=TImageList.Create(Self);FRowImages.Width:=1;FRowImages.Height:=34;FList.SmallImages:=FRowImages;
  FTableHeader:=TPaintBox.Create(Self);FTableHeader.Parent:=Self;FTableHeader.Align:=alTop;FTableHeader.Height:=35;FTableHeader.OnPaint:=@PaintTableHeader;
  FList.ViewStyle:=vsReport; FList.RowSelect:=True; FList.ReadOnly:=True; FList.HideSelection:=False;
  FList.OnDblClick:=@PlayClicked; FList.OnSelectItem:=@SelectionChanged;
  Column('文件名',285);Column('保存时间',118);Column('大小',78);Column('画面',85);FList.OnResize:=@EnsureColumns;
  TMediaListView(FList).OnViewportReady:=@EnsureColumns;
  FEmpty:=TLabel.Create(Self); FEmpty.Parent:=FList;
  FEmpty.SetBounds(24,72,600,30); FEmpty.Font.Color:=$00675B51;
  FMetaTimer:=TTimer.Create(Self);FMetaTimer.Interval:=250;FMetaTimer.OnTimer:=@MetadataReady;
end;
procedure TRecordingListForm.EnsureColumns(Sender:TObject);
var R:TRect;I,Total,N:Integer;
begin
  if FLayoutColumns or(FList=nil)or(csDestroying in ComponentState)or not FList.HandleAllocated then Exit;
  if not Windows.GetClientRect(FList.Handle,R)or(R.Right<=1)then Exit;
  N:=4+Ord(FTabs.TabIndex=1);Total:=0;
  for I:=0 to FList.Columns.Count-1 do Inc(Total,FList.Columns[I].Width);
  // LCL OnResize can run before Win32 has applied its final child bounds.
  // Reconcile again after native sizing and before painting, without a reload.
  if(FColumnsClientWidth<>R.Right)or(FColumnsPPI<>PixelsPerInch)or(FList.Columns.Count<>N)or(Abs(Total-(R.Right-1))>1)then LayoutColumns(nil);
end;
procedure TRecordingListForm.LayoutColumns(Sender:TObject);
var R:TRect;I,W,Fixed,NameWidth,N:Integer;Widths:array[0..4]of Integer;Recording:Boolean;
  procedure Column(const Caption:string);
  begin FList.Columns.Add.Caption:=Caption;end;
begin
  if FLayoutColumns or(FList=nil)then Exit;FLayoutColumns:=True;
  try
    if FRowImages.Height<>Scale96ToForm(34)then FRowImages.Height:=Scale96ToForm(34);
    Recording:=FTabs.TabIndex=1;N:=4+Ord(Recording);
    FList.Columns.BeginUpdate;
    try
      if FList.Columns.Count<>N then begin
        FList.Columns.Clear;Column('文件名');Column('保存时间');if Recording then Column('时长');Column('大小');Column('画面');
      end;
      W:=FList.ClientWidth;if FList.HandleAllocated and Windows.GetClientRect(FList.Handle,R)then W:=R.Right-R.Left;
      FColumnsClientWidth:=W;FColumnsPPI:=PixelsPerInch;
      W:=Max(1,W-1);Widths[1]:=Scale96ToForm(118);
      if Recording then begin Widths[2]:=Scale96ToForm(59);Widths[3]:=Scale96ToForm(78);Widths[4]:=Scale96ToForm(85);end
      else begin Widths[2]:=Scale96ToForm(78);Widths[3]:=Scale96ToForm(85);end;
      Fixed:=0;for I:=1 to N-1 do Inc(Fixed,Widths[I]);NameWidth:=Max(1,W-Fixed);
      if NameWidth<Scale96ToForm(100)then begin
        NameWidth:=Min(W,Scale96ToForm(100));for I:=1 to N-1 do Widths[I]:=Max(0,Int64(Widths[I])*(W-NameWidth)div Max(1,Fixed));
      end;
      FList.Columns[0].Width:=NameWidth;for I:=1 to N-1 do FList.Columns[I].Width:=Widths[I];
    finally FList.Columns.EndUpdate;end;
    if FTableHeader<>nil then FTableHeader.Invalidate;
  finally FLayoutColumns:=False;end;
end;
procedure TRecordingListForm.AttachChrome(Head,Footer:TWinControl);
begin
  FSearchPanel.Parent:=Head;FSearchPanel.Align:=alClient;FSearchPanel.Color:=V16Background;
  FSearch.Parent.SetBounds(0,0,Scale96ToForm(125),Scale96ToForm(31));FSearch.SetBounds(Scale96ToForm(9),Scale96ToForm(6),Scale96ToForm(107),Scale96ToForm(19));FSearch.Font.Name:='Microsoft YaHei UI';FSearch.Font.Height:=-Scale96ToForm(13);
  FRefresh.Parent:=FSearchPanel;FRefresh.SetBounds(Scale96ToForm(131),0,Scale96ToForm(51),Scale96ToForm(31));FRefresh.Font.Assign(FSearch.Font);
  FBottom.Parent:=Footer;FBottom.Align:=alClient;Font.Name:='Microsoft YaHei UI';Font.Height:=-Scale96ToForm(13);
  FBottom.SendToBack;
end;
procedure TRecordingListForm.ShowChrome(Value:Boolean);
begin FBottom.Visible:=Value;end;
procedure TRecordingListForm.RefreshViewport;
begin Realign;EnsureColumns(nil);end;
procedure TRecordingListForm.PaintTableHeader(Sender:TObject);
var I,X,W:Integer;R:TRect;C:TCanvas;
begin
  EnsureColumns(nil);
  C:=FTableHeader.Canvas;C.Brush.Color:=$FCF9F8;C.FillRect(FTableHeader.ClientRect);C.Font.Name:='Microsoft YaHei UI';C.Font.Height:=-Scale96ToForm(12);C.Font.Color:=$978377;X:=0;
  for I:=0 to FList.ColumnCount-1 do begin W:=FList.Column[I].Width;R:=Types.Rect(X+Scale96ToForm(10),0,X+W-5,FTableHeader.Height);V16TextOut(C,FList.Column[I].Caption,R,DT_LEFT or DT_VCENTER or DT_SINGLELINE);Inc(X,W);end;
  C.Pen.Color:=$F5F0ED;C.Line(0,FTableHeader.Height-1,FTableHeader.Width,FTableHeader.Height-1);
end;
procedure TRecordingListForm.DrawRow(Sender:TCustomListView;Item:TListItem;R:TRect;State:TOwnerDrawState);
var C:TCanvas;X,W,I,IconSize,IconY:Integer;CellText:string;TextR:TRect;
begin
  C:=FList.Canvas;C.Brush.Color:=clWhite;if Item.Selected then C.Brush.Color:=$FFF3ED;C.FillRect(R);C.Font.Assign(FList.Font);C.Font.Height:=FList.Font.Height;C.Font.Color:=V16Text;X:=0;
  for I:=0 to FList.ColumnCount-1 do begin
    W:=FList.Column[I].Width;TextR:=Types.Rect(X+Scale96ToForm(10),R.Top,X+W-Scale96ToForm(8),R.Bottom);
    if I=0 then begin CellText:=Item.Caption;IconSize:=Min(Scale96ToForm(16),Max(1,R.Bottom-R.Top-4));IconY:=R.Top+(R.Bottom-R.Top-IconSize)div 2;
      DrawV16Icon(C,Types.Rect(TextR.Left,IconY,TextR.Left+IconSize,IconY+IconSize),Ord(FTabs.TabIndex=0),V16Blue);Inc(TextR.Left,Scale96ToForm(24));end
    else if I-1<Item.SubItems.Count then CellText:=Item.SubItems[I-1]else CellText:='';
    V16TextOut(C,CellText,TextR,DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_END_ELLIPSIS or DT_NOPREFIX);Inc(X,W);
  end;C.Pen.Color:=$F5F0ED;C.Line(0,R.Bottom-1,FList.Width,R.Bottom-1);
end;
destructor TRecordingListForm.Destroy;
begin if FMeta<>nil then begin FMeta.Terminate;FMeta.WaitFor;FMeta.Free;end;FList.OnSelectItem:=nil; FList.Items.Clear; FLibrary.Free; inherited Destroy; end;
procedure TRecordingListForm.EmbedIn(Host:TWinControl);
begin
  BorderStyle:=bsNone; Constraints.MinWidth:=0; Constraints.MinHeight:=0;
  Position:=poDesigned; Parent:=Host; Align:=alClient; ShowInTaskbar:=stNever;
  FHeader.Hide; FTabs.Hide; Show;
end;
function TRecordingListForm.SelectedFile:string;
begin Result:=''; if FList.Selected<>nil then Result:=TRecordingEntry(FList.Selected.Data).FileName; end;
procedure TRecordingListForm.SelectionChanged(Sender:TObject; Item:TListItem; Selected:Boolean);
begin FPlay.Enabled:=SelectedFile<>''; FShowFile.Enabled:=FPlay.Enabled; end;
procedure TRecordingListForm.CloseList(Sender:TObject; var CloseAction:TCloseAction);
begin CloseAction:=caHide; end;
procedure TRecordingListForm.AddCompleted(const Path:string; DurationMS:QWord; ImageWidth,ImageHeight:Integer);
begin FLibrary.Add(Path,DurationMS,ImageWidth,ImageHeight); end;
procedure TRecordingListForm.SelectKind(Kind:TMediaKind);
begin FTabs.OnChange:=nil; FTabs.TabIndex:=Ord(Kind); FTabs.OnChange:=@TabChanged;LayoutColumns(nil);end;
procedure TRecordingListForm.TabChanged(Sender:TObject);
begin if FFolder<>'' then Reload(FFolder,FExcluded,''); end;
procedure TRecordingListForm.Reload(const Folder,ExcludedFile,SelectedPath:string);
var I:Integer; E:TRecordingEntry; Item:TListItem; Seconds:QWord; Config:TDesktopToolsConfig;Selection:string;
begin
  FList.HandleNeeded;
  Inc(FReloadCount);Selection:=SelectedPath;if Selection=''then Selection:=SelectedFile;
  FFolder:=Folder; FExcluded:=ExcludedFile;
  FList.Items.BeginUpdate;
  FList.OnSelectItem:=nil;
  try
    // Clear only after redraw is suspended, before Refresh can remove entries
    // that the previous native rows referenced through Data.
    FList.Items.Clear;
    Inc(FScanCount);FLibrary.Refresh(Folder,ExcludedFile);
    Config:=LoadToolsConfig;
    if not SameText(ExcludeTrailingPathDelimiter(ExpandFileName(Folder)),ExcludeTrailingPathDelimiter(ExpandFileName(Config.ScreenshotDir)))then begin
      Inc(FScanCount);FLibrary.Refresh(Config.ScreenshotDir,ExcludedFile);
    end;
    for I:=0 to FLibrary.Count-1 do
    begin
      E:=FLibrary[I];if Ord(E.Kind)<>FTabs.TabIndex then Continue;
      if(FSearch.Text<>'')and(Pos(LowerCase(FSearch.Text),LowerCase(ExtractFileName(E.FileName)))=0)then Continue;
      Item:=FList.Items.Add; Item.Caption:=ExtractFileName(E.FileName); Item.Data:=E;
      Item.SubItems.Add(FormatDateTime('mm-dd hh:nn',E.Modified)); Seconds:=E.DurationMS div 1000;
      if E.Kind=mkRecording then begin if E.DurationMS>0 then Item.SubItems.Add(Format('%.2d:%.2d',[Seconds div 60,Seconds mod 60]))else Item.SubItems.Add('—');end;
      Item.SubItems.Add(FormatFloat('0.0',E.Size/1024/1024)+' MB');
      if E.Width>0 then Item.SubItems.Add(Format('%d × %d',[E.Width,E.Height])) else Item.SubItems.Add('—');
      if SameText(E.FileName,Selection) then Item.Selected:=True;
    end;
    if (FList.Selected=nil)and(FList.Items.Count>0) then FList.Items[0].Selected:=True;
  if FTabs.TabIndex=0 then
  begin FEmpty.Caption:='暂无截屏文件'; FPlay.Caption:='打开图片'; FSubtitle.Caption:=Format('%d 张截图  ·  %s',[FList.Items.Count,Config.ScreenshotDir]); end
  else begin FEmpty.Caption:='暂无录像文件'; FPlay.Caption:='播放录像'; FSubtitle.Caption:=Format('%d 个录像  ·  %s',[FList.Items.Count,Folder]); end;
  FCountCaption:=IntToStr(FList.Items.Count)+' 个文件';if Assigned(FOnCountChanged)then FOnCountChanged(Self);
  FEmpty.Visible:=FList.Items.Count=0; FPlay.Enabled:=SelectedFile<>''; FShowFile.Enabled:=FPlay.Enabled;
  finally FList.OnSelectItem:=@SelectionChanged;FList.Items.EndUpdate;LayoutColumns(nil);end;
  if FMeta=nil then begin
    FMeta:=TMetadataThread.Create;
    for I:=0 to FLibrary.Count-1 do if(FLibrary[I].Width=0)and(FLibrary[I].Size>100)then begin
      SetLength(FMeta.Items,Length(FMeta.Items)+1);FMeta.Items[High(FMeta.Items)].Path:=FLibrary[I].FileName;
    end;
    if Length(FMeta.Items)=0 then FreeAndNil(FMeta)else FMeta.Start;
  end;
end;
procedure TRecordingListForm.SearchChanged(Sender:TObject);
begin if FFolder<>'' then Reload(FFolder,FExcluded,CurrentFile);end;
procedure TRecordingListForm.MetadataReady(Sender:TObject);
var I:Integer;HasData:Boolean;Path:string;
begin
  if(FMeta=nil)or not FMeta.Finished then Exit;HasData:=False;Path:=CurrentFile;
  for I:=0 to High(FMeta.Items)do with FMeta.Items[I]do if Width>0 then begin FLibrary.Add(Path,Duration,Width,Height);HasData:=True;end;
  FreeAndNil(FMeta);if HasData then Reload(FFolder,FExcluded,Path);
end;
procedure TRecordingListForm.RefreshClicked(Sender:TObject);
begin Reload(FFolder,FExcluded,SelectedFile); end;
procedure TRecordingListForm.PlayClicked(Sender:TObject);
begin if SelectedFile<>'' then if not OpenDocument(SelectedFile) then MessageDlg('无法打开录像，请检查文件是否存在及播放器设置。',mtError,[mbOK],0); end;
procedure TRecordingListForm.ShowFileClicked(Sender:TObject);
var P:UnicodeString;
begin
  if SelectedFile='' then Exit; P:=UTF8Decode('/select,"'+SelectedFile+'"');
  ShellExecuteW(Handle,'open','explorer.exe',PWideChar(P),nil,SW_SHOWNORMAL);
end;
end.
