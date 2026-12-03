program MediaLibraryConfigTests;
{$mode objfpc}{$H+}{$codepage utf8}
uses Classes,SysUtils,Windows,fpjson,jsonparser,AppConfig,ConfigStore,RecordingLibrary;

var Base,Folder,Movie,Shot,Other,LegacyPath,IndexPath,ArchivePath:string;LegacyText:RawByteString;
  L:TRecordingLibrary;Data:TJSONData;A:TJSONArray;O:TJSONObject;Checks,I:Integer;

procedure Check(OK:Boolean;const Name:string);
begin Inc(Checks);if not OK then raise Exception.Create('FAIL '+Name);WriteLn('PASS ',Name);end;

procedure Touch(const Path:string);
var S:TFileStream;
begin ForceDirectories(ExtractFileDir(Path));S:=TFileStream.Create(Path,fmCreate);S.Free;end;

function TextAt(const Path:string):string;
var S:TStringList;
begin S:=TStringList.Create;try S.LoadFromFile(Path);Result:=S.Text;finally S.Free;end;end;

function BytesAt(const Path:string):RawByteString;
var S:TFileStream;
begin S:=TFileStream.Create(Path,fmOpenRead or fmShareDenyWrite);try SetLength(Result,S.Size);if Length(Result)>0 then S.ReadBuffer(Result[1],Length(Result));finally S.Free;end;end;

procedure WriteText(const Path,Text:string);
var S:TStringList;
begin ForceDirectories(ExtractFileDir(Path));S:=TStringList.Create;try S.Text:=Text;S.SaveToFile(Path);finally S.Free;end;end;

function ArchivedLegacy:string;
var Search:TSearchRec;Candidate:string;
begin
 Result:='';
 if FindFirst(ExtractFilePath(LegacyPath)+'legacy-config-*',faDirectory,Search)<>0 then Exit;
 try repeat
  if(Search.Attr and faDirectory)=0 then Continue;
  Candidate:=ExtractFilePath(LegacyPath)+Search.Name+'\media-library.json';
  if FileExists(Candidate)then Exit(Candidate);
 until FindNext(Search)<>0;finally SysUtils.FindClose(Search);end;
end;

begin
 try
  SetMultiByteConversionCodePage(CP_UTF8);SetMultiByteRTLFileSystemCodePage(CP_UTF8);
  Base:=ExpandFileName('lib\tests\media-config-'+IntToStr(GetCurrentProcessId));
  ForceDirectories(Base);SetEnvironmentVariable('LOCALAPPDATA',PChar(Base));
  Check(not PortableConfigMode,'the profile test is isolated from portable settings');
  Folder:=Base+'\media';Movie:=Folder+'\first.mp4';Shot:=Folder+'\second.png';Other:=Base+'\generic.jpg';
  Touch(Movie);Touch(Shot);Touch(Other);
  LegacyPath:=ExtractFilePath(UnifiedConfigFileName)+'media-library.json';
  A:=TJSONArray.Create;
  try
   A.Add(TJSONObject.Create(['path',ExtractRelativePath(ExtractFilePath(LegacyPath),Movie),'durationMS',93000,'width',320,'height',180]));
   A.Add(TJSONObject.Create(['path',ExtractRelativePath(ExtractFilePath(LegacyPath),Movie),'durationMS',0,'width',0,'height',0]));
   WriteText(LegacyPath,A.AsJSON);
  finally A.Free;end;
  LegacyText:=BytesAt(LegacyPath);
  Check(ConfigFileName=UnifiedConfigFileName,'the media production entry point uses the unified configuration path');
  L:=TRecordingLibrary.Create(ConfigFileName);
  try
   Check((L.Count=1)and(L[0].FileName=Movie),'legacy relative media paths migrate and deduplicate after resolution');
   Check((L[0].DurationMS=93000)and(L[0].Width=320)and(L[0].Height=180),'legacy media metadata survives migration');
   Data:=LoadConfigValue('mediaLibrary');
   try Check((Data is TJSONArray)and(TJSONArray(Data).Count=2),'migration retains the original array-shaped mediaLibrary section');finally Data.Free;end;
   ArchivePath:=ArchivedLegacy;
   Check((ArchivePath<>'')and not FileExists(LegacyPath),'migration archives the old index instead of leaving a second active JSON file');
   O:=TJSONObject.Create(['keep','independent','number',42]);
   try SaveConfigValue('otherFeature',O);finally O.Free;end;
   L.Add(Shot,0,640,480);L.Add(Shot,0,640,480);
   Check(L.Count=2,'unified media saves deduplicate repeated completed files');
  finally L.Free;end;
  O:=LoadConfigObject('otherFeature');
  try Check((O.Get('keep','')='independent')and(O.Get('number',0)=42),'saving media preserves unrelated configuration sections');finally O.Free;end;
  Check(BytesAt(ArchivePath)=LegacyText,'the archived media-library.json remains byte-for-byte unchanged');
  Data:=GetJSON(TextAt(UnifiedConfigFileName));
  try Check((Data is TJSONObject)and(TJSONObject(Data).Find('mediaLibrary') is TJSONArray),'config.json retains its object root and array media section');finally Data.Free;end;
  L:=TRecordingLibrary.Create(ConfigFileName);
  try
   Check(L.Count=2,'unified media entries survive reopening the library');
   for I:=0 to L.Count-1 do if L[I].FileName=Movie then Check((L[I].DurationMS=93000)and(L[I].Width=320),'reopening preserves recording duration and dimensions');
   SysUtils.DeleteFile(Movie);L.Refresh(Folder,'');
   Check((L.Count=1)and(L[0].FileName=Shot)and(L[0].Width=640),'refresh removes missing media without losing surviving metadata');
  finally L.Free;end;
  IndexPath:=Base+'\independent-index.json';
  L:=TRecordingLibrary.Create(IndexPath);
  try L.Add(Other,0,12,13);Check((L.Count=1)and(L[0].FileName=Other),'explicit standalone indexes remain supported');finally L.Free;end;
  Data:=GetJSON(TextAt(IndexPath));
  try Check(Data is TJSONArray,'a standalone index keeps its original array format');finally Data.Free;end;
  Data:=LoadConfigValue('mediaLibrary');
  try Check((Data is TJSONArray)and(TJSONArray(Data).Count=1),'standalone indexes do not overwrite production media entries');finally Data.Free;end;
  Check(BytesAt(ArchivePath)=LegacyText,'subsequent refreshes still preserve the archived legacy index');
  WriteLn('PASS ',Checks,' media library configuration checks');
 except on E:Exception do begin WriteLn(E.Message);Halt(1);end;end;
end.
