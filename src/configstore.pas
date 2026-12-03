unit ConfigStore;
{$mode objfpc}{$H+}{$codepage utf8}

interface

uses Classes,SysUtils,Windows,fpjson;

function UnifiedConfigFileName:string;
function PortableConfigMode:Boolean;
function LoadConfigValue(const Name:string):TJSONData;
function LoadConfigObject(const Name:string):TJSONObject;
procedure SaveConfigValue(const Name:string;Value:TJSONData);

type
  TJsonSettings=class
  private
    FRootSection:string;
    FData,FPending:TJSONObject;
    function GetValue(const Section,Key:string):TJSONData;
    procedure Put(const Section,Key:string;Data:TJSONData);
  public
    constructor Create(const RootSection:string);
    destructor Destroy;override;
    function ReadString(const Section,Key,Default:string):string;
    function ReadInteger(const Section,Key:string;Default:Integer):Integer;
    function ReadInt64(const Section,Key:string;Default:Int64):Int64;
    function ReadBool(const Section,Key:string;Default:Boolean):Boolean;
    procedure WriteString(const Section,Key,Value:string);
    procedure WriteInteger(const Section,Key:string;Value:Integer);
    procedure WriteInt64(const Section,Key:string;Value:Int64);
    procedure WriteBool(const Section,Key:string;Value:Boolean);
    procedure UpdateFile;
  end;

implementation

uses IniFiles,jsonparser;

function QueryFileSize(H:THandle;out Size:Int64):BOOL;stdcall;external 'kernel32.dll' name 'GetFileSizeEx';

function Wide(const S:string):UnicodeString;inline;
begin Result:=UTF8Decode(S);end;

function AppendUTF8(const A,B:RawByteString):string;
var Joined:UTF8String;
begin
  // Plain AnsiString '+' transcodes UTF-8 paths to the process ACP in an
  // otherwise ANSI console/DLL. Copy bytes and keep their explicit UTF-8 tag.
  SetLength(Joined,Length(A)+Length(B));
  if Length(A)>0 then Move(A[1],Joined[1],Length(A));
  if Length(B)>0 then Move(B[1],Joined[Length(A)+1],Length(B));
  Result:=Joined;
end;

function WithSlash(const Path:string):string;
begin Result:=Path;if(Result<>'')and not(Result[Length(Result)]in['\','/'])then Result:=AppendUTF8(Result,'\');end;

function AbsolutePath(const Path:string):string;
var W,U:UnicodeString;N:DWORD;Part:PWideChar;
begin
  W:=Wide(Path);Part:=nil;N:=GetFullPathNameW(PWideChar(W),0,nil,Part);if N=0 then RaiseLastOSError;
  SetLength(U,N);N:=GetFullPathNameW(PWideChar(W),Length(U),PWideChar(U),Part);
  if N=0 then RaiseLastOSError;SetLength(U,N);Result:=UTF8Encode(U);
end;

function ExeDirectory:string;
var W:UnicodeString;N:DWORD;
begin
  SetLength(W,32768);N:=GetModuleFileNameW(0,PWideChar(W),Length(W));
  if(N=0)or(N>=DWORD(Length(W)))then RaiseLastOSError;
  SetLength(W,N);Result:=ExtractFilePath(UTF8Encode(W));
end;

function Exists(const Path:string):Boolean;
var W:UnicodeString;A:DWORD;
begin W:=Wide(Path);A:=GetFileAttributesW(PWideChar(W));Result:=(A<>INVALID_FILE_ATTRIBUTES)and((A and FILE_ATTRIBUTE_DIRECTORY)=0);end;

function Environment(const Name:string):string;
var W,U:UnicodeString;N:DWORD;
begin
  W:=Wide(Name);N:=GetEnvironmentVariableW(PWideChar(W),nil,0);if N=0 then Exit('');
  SetLength(U,N);N:=GetEnvironmentVariableW(PWideChar(W),PWideChar(U),Length(U));SetLength(U,N);Result:=UTF8Encode(U);
end;

function PortableConfigMode:Boolean;
begin Result:=Exists(AppendUTF8(ExeDirectory,'portable.ini'));end;

function UnifiedConfigFileName:string;
var Base:string;
begin
  if PortableConfigMode then Base:=AppendUTF8(ExeDirectory,'data')
  else begin Base:=Environment('LOCALAPPDATA');if Base=''then Base:=GetAppConfigDir(False);Base:=AppendUTF8(WithSlash(Base),'OffWorkCountdown');end;
  Result:=AbsolutePath(AppendUTF8(WithSlash(Base),'config.json'));
end;

procedure Directory(const Path:string);
var W:UnicodeString;A,E:DWORD;Parent:string;
begin
  W:=Wide(ExcludeTrailingPathDelimiter(Path));A:=GetFileAttributesW(PWideChar(W));
  if(A<>INVALID_FILE_ATTRIBUTES)and((A and FILE_ATTRIBUTE_DIRECTORY)<>0)then Exit;
  Parent:=ExtractFileDir(Path);if(Parent<>'')and(Parent<>Path)then Directory(Parent);
  if not CreateDirectoryW(PWideChar(W),nil)then begin E:=GetLastError;
    A:=GetFileAttributesW(PWideChar(W));if(A=INVALID_FILE_ATTRIBUTES)or((A and FILE_ATTRIBUTE_DIRECTORY)=0)then RaiseLastOSError(E);
  end;
end;

function Hash(const Data:RawByteString):QWord;
var I:SizeInt;
begin Result:=QWord(14695981039346656037);for I:=1 to Length(Data)do Result:=(Result xor Byte(Data[I]))*QWord(1099511628211);end;

function Lock(const Path:string):THandle;
var W,Name:UnicodeString;Bytes:RawByteString;Wait:DWORD;
begin
  W:=Wide(AbsolutePath(Path));if W<>''then CharLowerBuffW(PWideChar(W),Length(W));
  SetLength(Bytes,Length(W)*SizeOf(WideChar));if Length(Bytes)>0 then Move(W[1],Bytes[1],Length(Bytes));
  Name:='Local\OffWorkCountdown.Config.'+UnicodeString(IntToHex(Hash(Bytes),16));
  Result:=CreateMutexW(nil,False,PWideChar(Name));if Result=0 then RaiseLastOSError;
  Wait:=WaitForSingleObject(Result,30000);
  if(Wait<>WAIT_OBJECT_0)and(Wait<>$80)then begin CloseHandle(Result);if Wait=WAIT_TIMEOUT then raise Exception.Create('配置文件正被其他进程使用，请稍后重试');RaiseLastOSError;end;
end;

procedure Unlock(Handle:THandle);
begin ReleaseMutex(Handle);CloseHandle(Handle);end;

function ReadBytes(const Path:string):RawByteString;
var W:UnicodeString;H:THandle;Size:Int64;Done:SizeInt;Got,Chunk:DWORD;
begin
  Result:='';W:=Wide(Path);H:=CreateFileW(PWideChar(W),GENERIC_READ,FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE,nil,OPEN_EXISTING,FILE_ATTRIBUTE_NORMAL,0);
  if H=INVALID_HANDLE_VALUE then RaiseLastOSError;
  try
    if not QueryFileSize(H,Size)then RaiseLastOSError;if(Size<0)or(QWord(Size)>QWord(High(SizeInt)))then raise EStreamError.Create('配置文件过大');
    SetLength(Result,SizeInt(Size));Done:=0;
    while Done<Length(Result)do begin Chunk:=DWORD(Length(Result)-Done);if Chunk>$1000000 then Chunk:=$1000000;
      if not ReadFile(H,Result[Done+1],Chunk,Got,nil)then RaiseLastOSError;if Got=0 then raise EReadError.Create('配置文件读取不完整');Inc(Done,Got);
    end;
  finally CloseHandle(H);end;
end;

function TextBytes(const Bytes:RawByteString):UTF8String;
var W:UnicodeString;I,N:Integer;
begin
  Result:=UTF8String(Bytes);
  if Copy(Bytes,1,3)=#$ef#$bb#$bf then Delete(Result,1,3)
  else if(Copy(Bytes,1,2)=#$ff#$fe)or(Copy(Bytes,1,2)=#$fe#$ff)then begin
    N:=(Length(Bytes)-2)div 2;SetLength(W,N);
    for I:=0 to N-1 do if Byte(Bytes[1])=$ff then W[I+1]:=WideChar(Byte(Bytes[3+I*2])or(Byte(Bytes[4+I*2])shl 8))
      else W[I+1]:=WideChar((Byte(Bytes[3+I*2])shl 8)or Byte(Bytes[4+I*2]));
    Result:=UTF8Encode(W);
  end;
end;

function TryJSON(const Path:string;ObjectOnly:Boolean):TJSONData;
var D:TJSONData;
begin
  Result:=nil;if not Exists(Path)then Exit;
  try D:=GetJSON(TextBytes(ReadBytes(Path)),True);if ObjectOnly and not(D is TJSONObject)then D.Free else Result:=D;
  except on Exception do ;end;
end;

function IndexOfCI(O:TJSONObject;const Name:string):Integer;
var I:Integer;
begin Result:=-1;for I:=0 to O.Count-1 do if SameText(O.Names[I],Name)then Exit(I);end;

function Find(O:TJSONObject;const Name:string):TJSONData;
var I:Integer;
begin I:=IndexOfCI(O,Name);if I<0 then Result:=nil else Result:=O.Items[I];end;

procedure SetMember(O:TJSONObject;const Name:string;Data:TJSONData);
var I:Integer;
begin I:=IndexOfCI(O,Name);if I<0 then O.Add(Name,Data)else O.Items[I]:=Data;end;

function ObjectMember(O:TJSONObject;const Name:string):TJSONObject;
var D:TJSONData;
begin D:=Find(O,Name);if D is TJSONObject then Exit(TJSONObject(D));Result:=TJSONObject.Create;SetMember(O,Name,Result);end;

function SectionName(const Name:string):string;
begin if SameText(Name,'media-library')or SameText(Name,'mediaLibrary')then Result:='mediaLibrary'else Result:=Name;end;

procedure PreserveCorrupt(const Path:string);
var Bytes:RawByteString;W,B:UnicodeString;
begin
  if not Exists(Path)then Exit;
  try Bytes:=ReadBytes(Path);W:=Wide(Path);B:=Wide(AppendUTF8(Path,'.corrupt-'+IntToHex(Hash(Bytes),16)));
    // If the directory is read-only, the invalid original remains untouched.
    CopyFileW(PWideChar(W),PWideChar(B),True);
  except on Exception do ;end;
end;

procedure AtomicSave(const Path:string;Root:TJSONObject);
var Data:UTF8String;H:THandle;Done:SizeInt;Written,Chunk:DWORD;W,T,B:UnicodeString;Old,Verify:TJSONData;
begin
  Directory(ExtractFileDir(Path));Data:=Root.FormatJSON;W:=Wide(Path);T:=Wide(AppendUTF8(Path,'.tmp'));B:=Wide(AppendUTF8(Path,'.bak'));
  H:=CreateFileW(PWideChar(T),GENERIC_WRITE,0,nil,CREATE_ALWAYS,FILE_ATTRIBUTE_NORMAL,0);if H=INVALID_HANDLE_VALUE then RaiseLastOSError;
  try
    Done:=0;while Done<Length(Data)do begin Chunk:=DWORD(Length(Data)-Done);if Chunk>$1000000 then Chunk:=$1000000;
      if not WriteFile(H,Data[Done+1],Chunk,Written,nil)then RaiseLastOSError;
      if Written=0 then raise EWriteError.Create('配置文件写入不完整');Inc(Done,Written);
    end;
    if not FlushFileBuffers(H)then RaiseLastOSError;CloseHandle(H);H:=INVALID_HANDLE_VALUE;
    Verify:=TryJSON(AppendUTF8(Path,'.tmp'),True);if Verify=nil then raise EWriteError.Create('配置写入验证失败');Verify.Free;
    Old:=TryJSON(Path,True);
    if Old<>nil then begin Old.Free;if not CopyFileW(PWideChar(W),PWideChar(B),False)then RaiseLastOSError;end
    else if Exists(Path)then PreserveCorrupt(Path);
    if not MoveFileExW(PWideChar(T),PWideChar(W),MOVEFILE_REPLACE_EXISTING or $8)then RaiseLastOSError;
    // The first committed document also gets a recovery copy. Never replace a
    // valid prior generation with an invalid primary during recovery.
    Verify:=TryJSON(AppendUTF8(Path,'.bak'),True);
    if Verify<>nil then Verify.Free
    else begin if Exists(AppendUTF8(Path,'.bak'))then PreserveCorrupt(AppendUTF8(Path,'.bak'));CopyFileW(PWideChar(W),PWideChar(B),False);end;
  finally if H<>INVALID_HANDLE_VALUE then CloseHandle(H);DeleteFileW(PWideChar(T));end;
end;

procedure AddPath(Paths:TStrings;const Path:string);
begin if Exists(Path)and(Paths.IndexOf(Path)<0)then Paths.Add(Path);end;

function ReadIni(const Path:string):TJSONObject;
var Ini:TMemIniFile;Lines,Sections,Keys:TStringList;I,J:Integer;Group:TJSONObject;
begin
  Result:=TJSONObject.Create;Ini:=TMemIniFile.Create('');Lines:=TStringList.Create;Sections:=TStringList.Create;Keys:=TStringList.Create;
  try
    Lines.Text:=TextBytes(ReadBytes(Path));Ini.SetStrings(Lines);Ini.ReadSections(Sections);
    for I:=0 to Sections.Count-1 do begin Group:=TJSONObject.Create;Ini.ReadSection(Sections[I],Keys);
      for J:=0 to Keys.Count-1 do SetMember(Group,Keys[J],TJSONString.Create(Ini.ReadString(Sections[I],Keys[J],'')));
      SetMember(Result,Sections[I],Group);
    end;
  except Result.Free;Result:=nil;end;
  Ini.Free;Lines.Free;Sections.Free;Keys.Free;
end;

procedure ArchiveLegacy(Paths:TStrings;const Base:string);
var Folder,Destination:string;I:Integer;W,D:UnicodeString;
begin
  if Paths.Count=0 then Exit;
  Folder:=AppendUTF8(WithSlash(Base),'legacy-config-'+FormatDateTime('yyyymmdd-hhnnss-zzz',Now)+'-'+IntToStr(GetCurrentProcessId));
  try Directory(Folder);except Exit;end;
  for I:=0 to Paths.Count-1 do begin Destination:=AppendUTF8(WithSlash(Folder),ExtractFileName(Paths[I]));W:=Wide(Paths[I]);D:=Wide(Destination);
    // A locked legacy original may stay in place; it will never be re-imported
    // once the complete unified file exists. No old value is deleted.
    MoveFileExW(PWideChar(W),PWideChar(D),$8);
  end;
end;

function Migrate(const Path:string):TJSONObject;
var Base,Candidate,Name,Pattern:string;Paths,Bases:TStringList;I:Integer;D:TJSONData;O:TJSONObject;
    Search:THandle;Info:TWIN32FindDataW;W:UnicodeString;
  procedure LegacyINI(const FileName,RootName:string);
  var P:string;Ini:TJSONObject;
  begin
    P:=AppendUTF8(WithSlash(Base),FileName);AddPath(Paths,P);AddPath(Paths,AppendUTF8(P,'.bak'));Ini:=nil;
    if Exists(P)then Ini:=ReadIni(P);if(Ini=nil)and Exists(AppendUTF8(P,'.bak'))then Ini:=ReadIni(AppendUTF8(P,'.bak'));
    if Ini<>nil then SetMember(Result,RootName,Ini);
  end;
begin
  Base:=ExtractFileDir(Path);Result:=TJSONObject.Create;Result.Add('schemaVersion',1);Paths:=TStringList.Create;Bases:=TStringList.Create;
  try
    LegacyINI('settings.ini','app');LegacyINI('tools.ini','tools');
    Pattern:=AppendUTF8(WithSlash(Base),'*.json*');W:=Wide(Pattern);Search:=FindFirstFileW(PWideChar(W),Info);
    if Search<>INVALID_HANDLE_VALUE then try repeat
      Name:=UTF8Encode(UnicodeString(PWideChar(@Info.cFileName[0])));
      if(Info.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY)<>0 then Continue;
      if SameText(ExtractFileExt(Name),'.bak')then Name:=Copy(Name,1,Length(Name)-4);
      if not SameText(ExtractFileExt(Name),'.json')or SameText(Name,'config.json')then Continue;
      if Bases.IndexOf(Name)<0 then Bases.Add(Name);
    until not FindNextFileW(Search,Info);finally Windows.FindClose(Search);end;
    for I:=0 to Bases.Count-1 do begin
      Candidate:=AppendUTF8(WithSlash(Base),Bases[I]);AddPath(Paths,Candidate);AddPath(Paths,AppendUTF8(Candidate,'.bak'));
      D:=TryJSON(Candidate,False);if D=nil then D:=TryJSON(AppendUTF8(Candidate,'.bak'),False);
      if D=nil then Continue;Name:=SectionName(ChangeFileExt(Bases[I],''));
      if Find(Result,Name)=nil then SetMember(Result,Name,D)
      else begin O:=ObjectMember(Result,'legacyFiles');SetMember(O,Bases[I],D);end;
    end;
    // A default read in a new profile is deliberately side-effect free.
    if Paths.Count>0 then begin AtomicSave(Path,Result);ArchiveLegacy(Paths,Base);end;
  finally Bases.Free;Paths.Free;end;
end;

function LoadRoot(const Path:string):TJSONObject;
var D:TJSONData;
begin
  D:=TryJSON(Path,True);if D<>nil then Exit(TJSONObject(D));
  if Exists(Path)then PreserveCorrupt(Path);
  D:=TryJSON(AppendUTF8(Path,'.bak'),True);if D<>nil then Exit(TJSONObject(D));
  if Exists(AppendUTF8(Path,'.bak'))then PreserveCorrupt(AppendUTF8(Path,'.bak'));
  // The presence of either unified file is the one-time migration boundary;
  // never resurrect stale INI/JSON after a damaged unified save.
  if Exists(Path)or Exists(AppendUTF8(Path,'.bak'))then begin Result:=TJSONObject.Create;Result.Add('schemaVersion',1);end
  else Result:=Migrate(Path);
end;

function LoadConfigValue(const Name:string):TJSONData;
var Path:string;Guard:THandle;Root:TJSONObject;D:TJSONData;
begin
  Path:=UnifiedConfigFileName;Guard:=Lock(Path);
  try Root:=LoadRoot(Path);try D:=Find(Root,SectionName(Name));if D=nil then Result:=nil else Result:=D.Clone;finally Root.Free;end;
  finally Unlock(Guard);end;
end;

function LoadConfigObject(const Name:string):TJSONObject;
var D:TJSONData;
begin D:=LoadConfigValue(Name);if D is TJSONObject then Result:=TJSONObject(D)else begin D.Free;Result:=TJSONObject.Create;end;end;

procedure SaveConfigValue(const Name:string;Value:TJSONData);
var Path:string;Guard:THandle;Root:TJSONObject;D:TJSONData;
begin
  Path:=UnifiedConfigFileName;Guard:=Lock(Path);
  try Root:=LoadRoot(Path);try if Value=nil then D:=TJSONNull.Create else D:=Value.Clone;
    SetMember(Root,SectionName(Name),D);if Find(Root,'schemaVersion')=nil then Root.Add('schemaVersion',1);AtomicSave(Path,Root);
  finally Root.Free;end;finally Unlock(Guard);end;
end;

constructor TJsonSettings.Create(const RootSection:string);
begin inherited Create;FRootSection:=RootSection;FData:=LoadConfigObject(RootSection);FPending:=TJSONObject.Create;end;
destructor TJsonSettings.Destroy;
begin FPending.Free;FData.Free;inherited;end;
function TJsonSettings.GetValue(const Section,Key:string):TJSONData;
var D:TJSONData;
begin D:=Find(FData,Section);if D is TJSONObject then Result:=Find(TJSONObject(D),Key)else Result:=nil;end;
function TJsonSettings.ReadString(const Section,Key,Default:string):string;
var D:TJSONData;
begin D:=GetValue(Section,Key);if(D=nil)or(D.JSONType=jtNull)then Result:=Default else Result:=D.AsString;end;
function TJsonSettings.ReadInt64(const Section,Key:string;Default:Int64):Int64;
var S:string;
begin S:=ReadString(Section,Key,'');if not TryStrToInt64(S,Result)then Result:=Default;end;
function TJsonSettings.ReadInteger(const Section,Key:string;Default:Integer):Integer;
var N:Int64;
begin N:=ReadInt64(Section,Key,Default);if(N<Low(Integer))or(N>High(Integer))then Result:=Default else Result:=N;end;
function TJsonSettings.ReadBool(const Section,Key:string;Default:Boolean):Boolean;
var S:string;
begin S:=LowerCase(Trim(ReadString(Section,Key,'')));if(S='true')or(S='1')or(S='yes')or(S='on')then Result:=True
  else if(S='false')or(S='0')or(S='no')or(S='off')then Result:=False else Result:=Default;end;
procedure TJsonSettings.Put(const Section,Key:string;Data:TJSONData);
begin SetMember(ObjectMember(FPending,Section),Key,Data.Clone);SetMember(ObjectMember(FData,Section),Key,Data);end;
procedure TJsonSettings.WriteString(const Section,Key,Value:string);
begin Put(Section,Key,TJSONString.Create(Value));end;
procedure TJsonSettings.WriteInteger(const Section,Key:string;Value:Integer);
begin WriteInt64(Section,Key,Value);end;
procedure TJsonSettings.WriteInt64(const Section,Key:string;Value:Int64);
begin Put(Section,Key,TJSONInt64Number.Create(Value));end;
procedure TJsonSettings.WriteBool(const Section,Key:string;Value:Boolean);
begin Put(Section,Key,TJSONBoolean.Create(Value));end;
procedure TJsonSettings.UpdateFile;
var Path:string;Guard:THandle;Root,Target,Group:TJSONObject;I,J:Integer;
begin
  if FPending.Count=0 then Exit;Path:=UnifiedConfigFileName;Guard:=Lock(Path);
  try Root:=LoadRoot(Path);try Target:=ObjectMember(Root,FRootSection);
    for I:=0 to FPending.Count-1 do begin Group:=ObjectMember(Target,FPending.Names[I]);
      for J:=0 to TJSONObject(FPending.Items[I]).Count-1 do
        SetMember(Group,TJSONObject(FPending.Items[I]).Names[J],TJSONObject(FPending.Items[I]).Items[J].Clone);
    end;
    AtomicSave(Path,Root);FPending.Clear;
  finally Root.Free;end;finally Unlock(Guard);end;
end;

end.
