unit V16Storage;
{$mode objfpc}{$H+}{$codepage utf8}
interface
uses Classes,SysUtils,Windows,fpjson,jsonparser,AppConfig;
function StatePath(const Name:string):string;
function LoadState(const Name:string):TJSONObject;
procedure SaveState(const Name:string; O:TJSONObject);
function RandomSecret:string;
function SavePortablePath(const Path:string):string;
function ReadPortablePath(const Path:string):string;
implementation
function SavePortablePath(const Path:string):string;
var Base:string;
begin Base:=ExtractFilePath(ExpandFileName(ParamStr(0)));Result:=Path;if IsPortableMode and SameText(Copy(Path,1,Length(Base)),Base)then Result:=ExtractRelativePath(Base,Path);end;
function ReadPortablePath(const Path:string):string;
begin Result:=Path;if IsPortableMode and(Path<>'')and(Copy(Path,2,1)<>':')and(Copy(Path,1,1)<>'\')then Result:=ExpandFileName(ExtractFilePath(ExpandFileName(ParamStr(0)))+Path);end;
function StatePath(const Name:string):string;
begin Result:=ExtractFilePath(ConfigFileName)+Name+'.json'; end;
function LoadState(const Name:string):TJSONObject;
var P,Backup:string;
  function ReadObject(const Path:string):TJSONObject;
  var S:TStringList;D:TJSONData;
  begin Result:=nil;if not FileExists(Path)then Exit;S:=TStringList.Create;try
    try S.LoadFromFile(Path);D:=GetJSON(S.Text);if D is TJSONObject then Result:=TJSONObject(D)else D.Free;except on Exception do ;end;
  finally S.Free;end;end;
begin
  P:=StatePath(Name);Result:=ReadObject(P);if Result<>nil then Exit;
  if FileExists(P)then begin Backup:=P+'.corrupt-'+FormatDateTime('yyyymmdd-hhnnss-zzz',Now);CopyFileW(PWideChar(UTF8Decode(P)),PWideChar(UTF8Decode(Backup)),True);end;
  Result:=ReadObject(P+'.bak');if Result=nil then Result:=TJSONObject.Create;
end;
procedure SaveState(const Name:string; O:TJSONObject);
var S:TStringList;P:string;D:TJSONData;Data:UTF8String;Handle:THandle;Written:DWORD;MadeTemp:Boolean;
begin
  P:=StatePath(Name);ForceDirectories(ExtractFileDir(P));Data:=O.FormatJSON;
  Handle:=INVALID_HANDLE_VALUE;MadeTemp:=False;
  try
    Handle:=CreateFileW(PWideChar(UTF8Decode(P+'.tmp')),GENERIC_WRITE,0,nil,CREATE_ALWAYS,FILE_ATTRIBUTE_NORMAL,0);
    if Handle=INVALID_HANDLE_VALUE then RaiseLastOSError;MadeTemp:=True;
    if(Length(Data)>0)then begin
      if not WriteFile(Handle,Data[1],Length(Data),Written,nil)then RaiseLastOSError;
      if Written<>DWORD(Length(Data))then raise Exception.Create('配置写入不完整');
    end;
    if not FlushFileBuffers(Handle)then RaiseLastOSError;CloseHandle(Handle);Handle:=INVALID_HANDLE_VALUE;
    // Only replace the recovery copy when the current document is valid.
    if FileExists(P)then begin S:=TStringList.Create;try try S.LoadFromFile(P);D:=GetJSON(S.Text);try if D is TJSONObject then CopyFileW(PWideChar(UTF8Decode(P)),PWideChar(UTF8Decode(P+'.bak')),False);finally D.Free;end;except on Exception do ;end;finally S.Free;end;end;
    if not MoveFileExW(PWideChar(UTF8Decode(P+'.tmp')),PWideChar(UTF8Decode(P)),MOVEFILE_REPLACE_EXISTING or $8)then RaiseLastOSError;
    MadeTemp:=False;
  finally
    if Handle<>INVALID_HANDLE_VALUE then CloseHandle(Handle);
    if MadeTemp then DeleteFileW(PWideChar(UTF8Decode(P+'.tmp')));
  end;
end;
function RandomSecret:string;
var G:TGUID;
begin
  if CreateGUID(G)<>0 then raise Exception.Create('无法生成访问令牌');
  Result:=LowerCase(GUIDToString(G)); Result:=StringReplace(Result,'-','',[rfReplaceAll]);
  Result:=Copy(Result,2,32);
end;
end.
