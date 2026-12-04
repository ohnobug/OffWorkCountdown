program StartupTests;
{$mode objfpc}{$H+}{$codepage utf8}
uses Classes,SysUtils,Windows,StartupManager,ConfigStore;
type
 TTrackedRegistration=class(TStartupRegistration)
   Attempts,Writes:Integer;FailBefore,FailAfter:Boolean;
   procedure WriteSnapshot(const Value:TStartupValueSnapshot);override;
 end;
 TMemoryWriter=class(TStartupPreferenceWriter)
   Stored:Boolean;Attempts,Writes:Integer;FailBefore,FailAfter:Boolean;
   function ReadValue:Boolean;override;
   procedure WriteValue(Value:Boolean);override;
 end;
var R,Other:TStartupRegistration;KeyPath,Command,UnicodePath:string;Checks:Integer;Failed:Boolean;
procedure Check(Value:Boolean;const Msg:string);
begin Inc(Checks);if not Value then raise Exception.Create(Msg);WriteLn('PASS ',Msg);end;
procedure TTrackedRegistration.WriteSnapshot(const Value:TStartupValueSnapshot);
begin
 Inc(Attempts);if FailBefore then begin FailBefore:=False;raise Exception.Create('registry write denied');end;
 inherited WriteSnapshot(Value);Inc(Writes);
 if FailAfter then begin FailAfter:=False;raise Exception.Create('registry post-write failed');end;
end;
function TMemoryWriter.ReadValue:Boolean;
begin Result:=Stored;end;
procedure TMemoryWriter.WriteValue(Value:Boolean);
begin
 Inc(Attempts);if FailBefore then begin FailBefore:=False;raise Exception.Create('preference write failed');end;
 Stored:=Value;Inc(Writes);if FailAfter then begin FailAfter:=False;raise Exception.Create('preference post-write failed');end;
end;
function Same(const A,B:TStartupValueSnapshot):Boolean;
begin
 Result:=A.Exists=B.Exists;if not Result or not A.Exists then Exit;
 Result:=(A.Kind=B.Kind)and(Length(A.Bytes)=Length(B.Bytes));
 if Result and(Length(A.Bytes)>0)then Result:=CompareMem(@A.Bytes[0],@B.Bytes[0],Length(A.Bytes));
end;
function EmptySnapshot:TStartupValueSnapshot;
begin Result.Exists:=False;Result.Kind:=0;SetLength(Result.Bytes,0);end;
function WideSnapshot(Kind:DWORD;const Value:UnicodeString):TStartupValueSnapshot;
begin
 Result.Exists:=True;Result.Kind:=Kind;SetLength(Result.Bytes,(Length(Value)+1)*2);
 if Length(Value)>0 then Move(Value[1],Result.Bytes[0],Length(Value)*2);
 Result.Bytes[Length(Result.Bytes)-2]:=0;Result.Bytes[Length(Result.Bytes)-1]:=0;
end;
function RawSnapshot(Kind:DWORD;const Value:array of Byte):TStartupValueSnapshot;
var I:Integer;
begin Result.Exists:=True;Result.Kind:=Kind;SetLength(Result.Bytes,Length(Value));for I:=0 to High(Value)do Result.Bytes[I]:=Value[I];end;
function TextFile(const Path:string):string;
var S:TFileStream;
begin S:=TFileStream.Create(Path,fmOpenRead or fmShareDenyNone);try SetLength(Result,S.Size);if S.Size>0 then S.ReadBuffer(Result[1],S.Size);finally S.Free;end;end;
function LastWrite(const Path:string):QWord;
var H:THandle;T:TFileTime;
begin H:=CreateFileW(PWideChar(UTF8Decode(Path)),FILE_READ_ATTRIBUTES,FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE,nil,OPEN_EXISTING,0,0);if H=INVALID_HANDLE_VALUE then RaiseLastOSError;
 try if not GetFileTime(H,nil,nil,@T)then RaiseLastOSError;Result:=(QWord(T.dwHighDateTime)shl 32)or T.dwLowDateTime;finally CloseHandle(H);end;end;
procedure TransactionTests;
var Reg:TTrackedRegistration;Writer:TMemoryWriter;Snapshots:array[0..6]of TStartupValueSnapshot;
 I,J,BeforeReg,BeforePref:Integer;Before,Target:TStartupValueSnapshot;Rejected,Enable:Boolean;
 Path,OriginalEnv,OriginalDisk,ConfigPath:string;Settings:TJsonSettings;Stamp:QWord;
begin
 Reg:=TTrackedRegistration.Create(KeyPath,'transaction');Writer:=TMemoryWriter.Create;
 try
  BeforeReg:=Reg.Writes;
  Check(ApplicationAutoStartNeedsUpdate(Reg,UnicodePath)and(Reg.Writes=BeforeReg),'missing startup registration is detected by a read-only injected comparison');
  SaveApplicationAutoStart(True,Reg,UnicodePath,Writer);
  Check((Reg.ReadCommand=Command)and Writer.Stored and(Reg.Writes=1)and(Writer.Writes=1),'enabling commits exact Unicode registration and its preference');
  Target:=Reg.ReadSnapshot;Check(Target.Exists and(Target.Kind=REG_SZ)and(Length(Target.Bytes)>2),'enabled registration is a native terminated REG_SZ value');
  BeforeReg:=Reg.Writes;BeforePref:=Writer.Writes;SaveApplicationAutoStart(True,Reg,UnicodePath,Writer);
  Check((Reg.Writes=BeforeReg)and(Writer.Writes=BeforePref)and not ApplicationAutoStartNeedsUpdate(Reg,UnicodePath),'repeated same-state save performs no registry or preference writes');
  Check(ApplicationAutoStartNeedsUpdate(Reg,'D:\moved tools\new.exe'),'a moved portable executable is detected without changing the old registration');
  SaveApplicationAutoStart(True,Reg,'D:\moved tools\new.exe',Writer);
  Check((Reg.ReadCommand=StartupCommand('D:\moved tools\new.exe'))and(Writer.Writes=BeforePref),'repairing the moved path leaves an unchanged enabled preference unwritten');
  SaveApplicationAutoStart(False,Reg,UnicodePath,Writer);BeforeReg:=Reg.Writes;BeforePref:=Writer.Writes;
  Check(not Reg.ReadSnapshot.Exists and not Writer.Stored,'cancelling startup removes only the owned entry and saves the disabled preference');
  SaveApplicationAutoStart(False,Reg,UnicodePath,Writer);
  Check((Reg.Writes=BeforeReg)and(Writer.Writes=BeforePref),'repeated disabled saves perform no registry or preference writes');

  Snapshots[0]:=EmptySnapshot;
  Snapshots[1]:=WideSnapshot(REG_SZ,UTF8Decode(StartupCommand('D:\previous.exe')));
  Snapshots[2]:=WideSnapshot(REG_EXPAND_SZ,'"%USERPROFILE%\便携工具.exe" -startup');
  Snapshots[3]:=RawSnapshot(REG_BINARY,[$00,$FF,$42,$00,$11]);
  Snapshots[4]:=RawSnapshot(REG_NONE,[]);
  Snapshots[5]:=RawSnapshot(REG_SZ,[$41,$00,$00]);
  Snapshots[6]:=RawSnapshot(REG_DWORD,[$78,$56,$34,$12]);
  for I:=0 to High(Snapshots)do begin
    Reg.WriteSnapshot(Snapshots[I]);Check(Same(Reg.ReadSnapshot,Snapshots[I]),'raw snapshot preserves existence, kind and all bytes for case '+IntToStr(I));
    Check(ApplicationAutoStartNeedsUpdate(Reg,UnicodePath),'nonmatching or non-REG_SZ raw registration requires repair for case '+IntToStr(I));
    for J:=0 to 1 do begin
      Enable:=J=0;Writer.Stored:=not Enable;Writer.FailBefore:=True;Rejected:=False;
      try SaveApplicationAutoStart(Enable,Reg,UnicodePath,Writer);except on E:Exception do Rejected:=Pos('preference write failed',E.Message)>0;end;
      Check(Rejected and Same(Reg.ReadSnapshot,Snapshots[I])and(Writer.Stored=not Enable),'failed preference save restores exact raw registration and prior intent, case '+IntToStr(I)+' action '+IntToStr(J));
    end;
  end;
  Reg.WriteSnapshot(EmptySnapshot);Writer.Stored:=False;BeforePref:=Writer.Attempts;Reg.FailBefore:=True;Rejected:=False;
  try SaveApplicationAutoStart(True,Reg,UnicodePath,Writer);except on E:Exception do Rejected:=Pos('registry write denied',E.Message)>0;end;
  Check(Rejected and not Reg.ReadSnapshot.Exists and not Writer.Stored and(Writer.Attempts=BeforePref),'registration failure never changes or attempts to persist the user preference');
  Reg.FailAfter:=True;Rejected:=False;
  try SaveApplicationAutoStart(True,Reg,UnicodePath,Writer);except on E:Exception do Rejected:=Pos('registry post-write failed',E.Message)>0;end;
  Check(Rejected and not Reg.ReadSnapshot.Exists and not Writer.Stored and(Writer.Attempts=BeforePref),'an injected post-write registration error also restores the prior raw absence');
  Writer.FailAfter:=True;Rejected:=False;
  try SaveApplicationAutoStart(True,Reg,UnicodePath,Writer);except on E:Exception do Rejected:=Pos('preference post-write failed',E.Message)>0;end;
  Check(Rejected and not Reg.ReadSnapshot.Exists and not Writer.Stored,'a writer that commits then throws has both stores rolled back');
  for I:=0 to 2 do begin
    case I of 0:Path:='D:\bad"name.exe';1:Path:='D:\bad'+#0+'name.exe';else Path:=StringOfChar('x',270)+'.exe';end;
    Before:=Reg.ReadSnapshot;BeforeReg:=Reg.Writes;BeforePref:=Writer.Attempts;Rejected:=False;
    try SaveApplicationAutoStart(True,Reg,Path,Writer);except on EConvertError do Rejected:=True;end;
    Check(Rejected and Same(Reg.ReadSnapshot,Before)and(Reg.Writes=BeforeReg)and(Writer.Attempts=BeforePref),'invalid startup command is rejected before either store changes, case '+IntToStr(I));
  end;
  Check(Other.ReadCommand='leave this value alone','all injected transaction failures preserve unrelated registry values');

  // Real config.json writer, still with the injected test registration. Never
  // call the production single-bool save or no-argument Run comparison here.
  OriginalEnv:=SysUtils.GetEnvironmentVariable('LOCALAPPDATA');Path:=ExpandFileName('lib\startup-transaction\profile-'+IntToStr(GetCurrentProcessID)+'-'+IntToStr(GetTickCount64));ForceDirectories(Path);
  SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(Path)));
  try
    Settings:=TJsonSettings.Create('application');try Settings.WriteBool('General','AutoStart',False);Settings.WriteString('General','unrelated','keep');Settings.UpdateFile;finally Settings.Free;end;
    ConfigPath:=UnifiedConfigFileName;OriginalDisk:=TextFile(ConfigPath);Reg.WriteSnapshot(Snapshots[2]);ForceDirectories(ConfigPath+'.tmp');Rejected:=False;
    try try SaveApplicationAutoStart(True,Reg,UnicodePath);except on Exception do Rejected:=True;end;finally RemoveDir(ConfigPath+'.tmp');end;
    Check(Rejected and Same(Reg.ReadSnapshot,Snapshots[2])and not LoadAutoStartPreference and(TextFile(ConfigPath)=OriginalDisk),'actual atomic config save failure restores REG_EXPAND_SZ byte-for-byte and leaves config.json unchanged');
    SaveApplicationAutoStart(True,Reg,UnicodePath);Check(LoadAutoStartPreference and(Reg.ReadCommand=Command),'the real JSON writer succeeds once persistence becomes available');
    Stamp:=LastWrite(ConfigPath);BeforeReg:=Reg.Writes;SaveApplicationAutoStart(True,Reg,UnicodePath);
    Check((LastWrite(ConfigPath)=Stamp)and(Reg.Writes=BeforeReg),'same-state real saves do not replace config.json or rewrite the registry');
    Settings:=TJsonSettings.Create('application');try Check(Settings.ReadString('General','unrelated','')='keep','startup preference updates preserve unrelated configuration values');finally Settings.Free;end;
    SaveApplicationAutoStart(False,Reg,UnicodePath);Check(not LoadAutoStartPreference and not Reg.ReadSnapshot.Exists,'real cancellation persists false and removes the test registration');
  finally SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(OriginalEnv)));end;
 finally Reg.FailBefore:=False;Reg.FailAfter:=False;Reg.WriteSnapshot(EmptySnapshot);Reg.Free;Writer.Free;end;
end;
begin
 R:=nil;Other:=nil;KeyPath:='Software\OffWorkCountdown\Tests\Startup-'+IntToStr(GetCurrentProcessID)+'-'+IntToStr(GetTickCount64);
 try
  try
   R:=TStartupRegistration.Create(KeyPath,'办工具王');Other:=TStartupRegistration.Create(KeyPath,'unrelated');
   Check(R.ReadCommand='','a new registration is disabled without creating a startup entry');
   UnicodePath:='D:\便携工具 测试\办工具王.exe';Command:=StartupCommand(UnicodePath);
   Check(Command='"D:\便携工具 测试\办工具王.exe" -startup','Unicode executable path with spaces is quoted as one argument');
   Other.WriteCommand('leave this value alone');R.SetEnabled(True,UnicodePath);
   Check(R.ReadCommand=Command,'native Unicode REG_SZ stores and reads the exact startup command');
   R.Free;R:=TStartupRegistration.Create(KeyPath,'办工具王');Check(R.ReadCommand=Command,'registration persists across manager recreation');
   R.SetEnabled(True,UnicodePath);Check(R.ReadCommand=Command,'repeated enabling is idempotent');
   Failed:=False;try R.SetEnabled(True,'D:\bad"path.exe');except on EConvertError do Failed:=True;end;
   Check(Failed and(R.ReadCommand=Command),'invalid quote cannot replace an existing command');
   Failed:=False;try R.SetEnabled(True,StringOfChar('x',270)+'.exe');except on EConvertError do Failed:=True;end;
   Check(Failed and(R.ReadCommand=Command),'oversized Run command is rejected before any mutation');
   R.SetEnabled(False,UnicodePath);Check(R.ReadCommand='','disabling removes only the owned registration');
   Check(Other.ReadCommand='leave this value alone','unrelated values remain untouched');
   R.SetEnabled(False,UnicodePath);Check(R.ReadCommand='','repeated disabling is idempotent');
   TransactionTests;
   Check(Pos('CurrentVersion\Run',KeyPath)=0,'test never writes to Windows startup locations');
   WriteLn('PASS ',Checks,' isolated startup registration checks');
  except on E:Exception do begin WriteLn('FAIL ',E.Message);ExitCode:=1;end;end;
 finally
  if R<>nil then R.WriteCommand('');if Other<>nil then Other.WriteCommand('');R.Free;Other.Free;
  if Pos('Software\OffWorkCountdown\Tests\Startup-',KeyPath)=1 then RegDeleteKeyW(HKEY_CURRENT_USER,PWideChar(UTF8Decode(KeyPath)));
 end;
end.
