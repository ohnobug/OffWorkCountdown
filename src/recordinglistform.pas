unit RecordingListForm;
{$mode objfpc}{$H+}{$codepage utf8}
interface
uses Classes, SysUtils, Forms, Controls, Graphics, StdCtrls, ExtCtrls, ComCtrls,
  LCLIntf, Windows, ShellAPI, Dialogs, RecordingLibrary, MediaMetadata;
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
    property CurrentFile:string read SelectedFile;
  end;
implementation
uses AppConfig, ToolsConfig;
constructor TRecordingListForm.CreateList(AOwner:TComponent);
var L:TLabel; Panel:TPanel; B:TButton;
  procedure Column(const Caption:string; Width:Integer);
  var C:TListColumn;
  begin C:=FList.Columns.Add; C.Caption:=Caption; C.Width:=Width; end;
begin
  inherited CreateNew(AOwner); Caption:='截图与录像'; Position:=poScreenCenter;
  ClientWidth:=840; ClientHeight:=520; Color:=$00F8F7F4; Font.Name:='Microsoft YaHei UI'; Font.Size:=10;
  Constraints.MinWidth:=720; Constraints.MinHeight:=400; OnClose:=@CloseList;
  FLibrary:=TRecordingLibrary.Create(ExtractFilePath(ConfigFileName)+'media-library.json');
  Panel:=TPanel.Create(Self); Panel.Parent:=Self; Panel.Align:=alTop; Panel.Height:=100; Panel.BevelOuter:=bvNone;
  FHeader:=Panel;
  L:=TLabel.Create(Self); L.Parent:=Panel; L.Caption:='截图与录像'; L.Font.Size:=20; L.Font.Style:=[fsBold]; L.SetBounds(24,16,280,32);
  FSubtitle:=TLabel.Create(Self); FSubtitle.Parent:=Panel; FSubtitle.SetBounds(24,60,680,24); FSubtitle.Font.Color:=$00675B51; FSubtitle.AutoSize:=False;
  FSearchPanel:=TPanel.Create(Self);FSearchPanel.Parent:=Self;FSearchPanel.Align:=alTop;FSearchPanel.Height:=38;FSearchPanel.BevelOuter:=bvNone;
  FSearch:=TEdit.Create(Self);FSearch.Parent:=FSearchPanel;FSearch.SetBounds(8,4,290,26);FSearch.TextHint:='搜索文件名';FSearch.OnChange:=@SearchChanged;
  Panel:=TPanel.Create(Self); Panel.Parent:=Self; Panel.Align:=alBottom; Panel.Height:=48; Panel.BevelOuter:=bvNone;
  FPlay:=TButton.Create(Self); FPlay.Parent:=Panel; FPlay.Caption:='播放'; FPlay.SetBounds(8,10,90,28); FPlay.OnClick:=@PlayClicked;
  FShowFile:=TButton.Create(Self); FShowFile.Parent:=Panel; FShowFile.Caption:='在文件夹中显示'; FShowFile.SetBounds(110,10,136,28); FShowFile.OnClick:=@ShowFileClicked;
  B:=TButton.Create(Self); B.Parent:=Panel; B.Caption:='刷新'; B.SetBounds(258,10,90,28); B.OnClick:=@RefreshClicked;
  FTabs:=TTabControl.Create(Self); FTabs.Parent:=Self; FTabs.Align:=alTop; FTabs.Height:=38;
  FTabs.Tabs.Add('截图'); FTabs.Tabs.Add('录像'); FTabs.TabIndex:=0; FTabs.OnChange:=@TabChanged;
  FList:=TListView.Create(Self); FList.Parent:=Self; FList.Align:=alClient; FList.BorderSpacing.Around:=8;
  FList.ViewStyle:=vsReport; FList.RowSelect:=True; FList.ReadOnly:=True; FList.HideSelection:=False;
  FList.OnDblClick:=@PlayClicked; FList.OnSelectItem:=@SelectionChanged;
  Column('文件名',190); Column('保存时间',125); Column('时长',60); Column('大小',68); Column('画面',85);
  FEmpty:=TLabel.Create(Self); FEmpty.Parent:=FList;
  FEmpty.SetBounds(24,72,600,30); FEmpty.Font.Color:=$00675B51;
  FMetaTimer:=TTimer.Create(Self);FMetaTimer.Interval:=250;FMetaTimer.OnTimer:=@MetadataReady;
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
begin FTabs.OnChange:=nil; FTabs.TabIndex:=Ord(Kind); FTabs.OnChange:=@TabChanged; end;
procedure TRecordingListForm.TabChanged(Sender:TObject);
begin if FFolder<>'' then Reload(FFolder,FExcluded,''); end;
procedure TRecordingListForm.Reload(const Folder,ExcludedFile,SelectedPath:string);
var I:Integer; E:TRecordingEntry; Item:TListItem; Seconds:QWord; Config:TDesktopToolsConfig;
begin
  FList.HandleNeeded;
  FFolder:=Folder; FExcluded:=ExcludedFile; FList.Items.Clear; FLibrary.Refresh(Folder,ExcludedFile);
  Config:=LoadToolsConfig; FLibrary.Refresh(Config.ScreenshotDir,ExcludedFile);
  FList.Items.BeginUpdate;
  try
    for I:=0 to FLibrary.Count-1 do
    begin
      E:=FLibrary[I]; Item:=FList.Items.Add; Item.Caption:=ExtractFileName(E.FileName); Item.Data:=E;
      if Ord(E.Kind)<>FTabs.TabIndex then begin Item.Delete; Continue; end;
      if(FSearch.Text<>'')and(Pos(LowerCase(FSearch.Text),LowerCase(Item.Caption))=0)then begin Item.Delete;Continue;end;
      Item.SubItems.Add(FormatDateTime('yyyy-mm-dd hh:nn',E.Modified)); Seconds:=E.DurationMS div 1000;
      if E.DurationMS>0 then Item.SubItems.Add(Format('%.2d:%.2d',[Seconds div 60,Seconds mod 60])) else Item.SubItems.Add('—');
      Item.SubItems.Add(FormatFloat('0.0',E.Size/1024/1024)+' MB');
      if E.Width>0 then Item.SubItems.Add(Format('%d × %d',[E.Width,E.Height])) else Item.SubItems.Add('—');
      if SameText(E.FileName,SelectedPath) then Item.Selected:=True;
    end;
    if (FList.Selected=nil)and(FList.Items.Count>0) then FList.Items[0].Selected:=True;
  finally FList.Items.EndUpdate; end;
  if FTabs.TabIndex=0 then
  begin FEmpty.Caption:='暂无截屏文件'; FPlay.Caption:='打开图片'; FSubtitle.Caption:=Format('%d 张截图  ·  %s',[FList.Items.Count,Config.ScreenshotDir]); end
  else begin FEmpty.Caption:='暂无录像文件'; FPlay.Caption:='播放'; FSubtitle.Caption:=Format('%d 个录像  ·  %s',[FList.Items.Count,Folder]); end;
  FEmpty.Visible:=FList.Items.Count=0; FPlay.Enabled:=SelectedFile<>''; FShowFile.Enabled:=FPlay.Enabled;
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
