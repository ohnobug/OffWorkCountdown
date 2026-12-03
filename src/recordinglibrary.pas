unit RecordingLibrary;
{$mode objfpc}{$H+}{$codepage utf8}
interface
uses Classes, SysUtils, Math, Windows, Contnrs, fpjson, jsonparser;
type
  TMediaKind=(mkScreenshot,mkRecording);
  TRecordingEntry=class
    FileName:string;
    Modified:TDateTime;
    Size:Int64;
    DurationMS:QWord;
    Width,Height:Integer;
    Kind:TMediaKind;
  end;
  TRecordingLibrary=class
  private
    FPath:string;
    FItems:TObjectList;
    procedure Load;
    procedure Save;
    function GetEntry(Index:Integer):TRecordingEntry;
    function Find(const Path:string):TRecordingEntry;
  public
    constructor Create(const IndexPath:string);
    destructor Destroy; override;
    procedure Add(const Path:string; DurationMS:QWord=0; Width:Integer=0; Height:Integer=0);
    procedure Refresh(const Folder,ExcludedFile:string);
    function Count:Integer;
    property Entries[Index:Integer]:TRecordingEntry read GetEntry; default;
  end;
implementation
uses AppConfig;
function IsMedia(const Path:string):Boolean;
var Ext:string;
begin Ext:=LowerCase(ExtractFileExt(Path)); Result:=(Ext='.mp4')or(Ext='.png')or(Ext='.jpg')or(Ext='.jpeg')or(Ext='.bmp'); end;
function KindOfFile(const Path:string):TMediaKind;
begin if SameText(ExtractFileExt(Path),'.mp4') then Result:=mkRecording else Result:=mkScreenshot; end;
constructor TRecordingLibrary.Create(const IndexPath:string);
begin inherited Create; FPath:=IndexPath; FItems:=TObjectList.Create(True); Load; end;
destructor TRecordingLibrary.Destroy;
begin FItems.Free; inherited Destroy; end;
function TRecordingLibrary.Count:Integer;
begin Result:=FItems.Count; end;
function TRecordingLibrary.GetEntry(Index:Integer):TRecordingEntry;
begin Result:=TRecordingEntry(FItems[Index]); end;
function TRecordingLibrary.Find(const Path:string):TRecordingEntry;
var I:Integer;
begin Result:=nil; for I:=0 to Count-1 do if SameText(Entries[I].FileName,Path) then Exit(Entries[I]); end;
procedure TRecordingLibrary.Load;
var Lines:TStringList; Data:TJSONData; A:TJSONArray; O:TJSONObject; I:Integer; E:TRecordingEntry;
begin
  if not FileExists(FPath) then Exit; Lines:=TStringList.Create; Data:=nil;
  try
    try
      Lines.LoadFromFile(FPath); Data:=GetJSON(Lines.Text);
      if not(Data is TJSONArray) then Exit; A:=TJSONArray(Data);
      for I:=0 to Min(A.Count,2000)-1 do
      begin
        if not(A[I] is TJSONObject) then Continue; O:=TJSONObject(A[I]);
        if not IsMedia(O.Get('path',''))or Assigned(Find(O.Get('path',''))) then Continue;
        E:=TRecordingEntry.Create; E.FileName:=O.Get('path','');
        if (Copy(E.FileName,2,1)<>':')and(Copy(E.FileName,1,1)<>'\') then E.FileName:=ExpandFileName(ExtractFilePath(FPath)+E.FileName);
        E.Kind:=KindOfFile(E.FileName); E.DurationMS:=O.Get('durationMS',Int64(0));
        E.Width:=O.Get('width',0); E.Height:=O.Get('height',0); FItems.Add(E);
      end;
    except
      on Exception do begin FItems.Clear; end;
    end;
  finally Data.Free; Lines.Free; end;
end;
procedure TRecordingLibrary.Save;
var A:TJSONArray; O:TJSONObject; Lines:TStringList; I:Integer; SavedPath,PortableRoot:string;
begin
  A:=TJSONArray.Create; Lines:=TStringList.Create;
  try
    for I:=0 to Min(Count,2000)-1 do
    begin
      SavedPath:=Entries[I].FileName; PortableRoot:=ExtractFilePath(ExpandFileName(ParamStr(0)));
      if IsPortableMode and SameText(Copy(SavedPath,1,Length(PortableRoot)),PortableRoot) then SavedPath:=ExtractRelativePath(ExtractFilePath(FPath),SavedPath);
      O:=TJSONObject.Create; O.Add('path',SavedPath); O.Add('durationMS',Int64(Entries[I].DurationMS));
      O.Add('width',Entries[I].Width); O.Add('height',Entries[I].Height); A.Add(O);
    end;
    ForceDirectories(ExtractFilePath(FPath)); Lines.Text:=A.AsJSON; Lines.SaveToFile(FPath+'.tmp');
    if not MoveFileExW(PWideChar(UTF8Decode(FPath+'.tmp')),PWideChar(UTF8Decode(FPath)),MOVEFILE_REPLACE_EXISTING or $8) then
      raise Exception.Create('无法保存录像列表。');
  finally Lines.Free; A.Free; end;
end;
procedure TRecordingLibrary.Add(const Path:string; DurationMS:QWord; Width,Height:Integer);
var E:TRecordingEntry;
begin
  if not FileExists(Path)or not IsMedia(Path) then Exit;
  E:=Find(ExpandFileName(Path));
  if E=nil then begin E:=TRecordingEntry.Create; E.FileName:=ExpandFileName(Path); FItems.Insert(0,E); end;
  E.Kind:=KindOfFile(Path); E.DurationMS:=DurationMS; E.Width:=Width; E.Height:=Height; Save;
end;
function CompareEntries(A,B:Pointer):Integer;
var EA,EB:TRecordingEntry;
begin
  EA:=TRecordingEntry(A); EB:=TRecordingEntry(B);
  if EA.Modified>EB.Modified then Result:=-1 else if EA.Modified<EB.Modified then Result:=1
  else Result:=CompareText(EA.FileName,EB.FileName);
end;
procedure TRecordingLibrary.Refresh(const Folder,ExcludedFile:string);
var Search:TSearchRec; I:Integer; E:TRecordingEntry; P:string;
begin
  if FindFirst(IncludeTrailingPathDelimiter(Folder)+'*',faAnyFile,Search)=0 then
  try
    repeat
      P:=ExpandFileName(IncludeTrailingPathDelimiter(Folder)+Search.Name);
      if ((Search.Attr and faDirectory)<>0)or not IsMedia(P)or SameText(P,ExcludedFile)or Assigned(Find(P)) then Continue;
      E:=TRecordingEntry.Create; E.FileName:=P; E.Kind:=KindOfFile(P); FItems.Add(E);
    until FindNext(Search)<>0;
  finally SysUtils.FindClose(Search); end;
  for I:=Count-1 downto 0 do
  begin
    E:=Entries[I];
    if SameText(E.FileName,ExcludedFile)or(FindFirst(E.FileName,faAnyFile,Search)<>0) then begin FItems.Delete(I); Continue; end;
    try E.Size:=Search.Size; E.Modified:=FileDateToDateTime(Search.Time); finally SysUtils.FindClose(Search); end;
  end;
  FItems.Sort(@CompareEntries); Save;
end;
end.
