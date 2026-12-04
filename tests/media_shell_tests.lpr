program MediaShellTests;
{$mode objfpc}{$H+}
uses SysUtils,Classes,Windows,MediaShellActions;
var Path,Error,Folder:string;FileStream:TFileStream;Checks:Integer;Recycled:Boolean;
procedure Check(OK:Boolean;const S:string);
begin Inc(Checks);if not OK then raise Exception.Create(S);WriteLn('PASS ',S);end;
begin
 try
  Check((MediaRecycleFlags and $00080000)<>0,'native flags require Windows recycle-on-delete');Check((MediaRecycleFlags and $00004000)<>0,'native flags retain an explicit permanent-delete warning rather than silently falling back');
  Folder:=ExpandFileName('lib\media-actions');ForceDirectories(Folder);Check(not RecycleMediaFile(0,Folder,Error)and(Error<>''),'directory targets are rejected without deleting them');
  Path:=Folder+'\missing-'+IntToStr(GetCurrentProcessID)+'.png';Check(not RecycleMediaFile(0,Path,Error)and(Error<>''),'missing media has a clear non-destructive failure');
  if ParamStr(1)='--real-recycle'then begin
   Path:=Folder+'\OWN-RECYCLE-FIXTURE-'+IntToStr(GetCurrentProcessID)+'-'+IntToStr(GetTickCount64)+'.png';FileStream:=TFileStream.Create(Path,fmCreate);try FileStream.WriteBuffer(Checks,SizeOf(Checks));finally FileStream.Free;end;
   WriteLn('INFO own absolute fixture ',Path);Recycled:=RecycleMediaFile(0,Path,Error);Check(Recycled,'real IFileOperation succeeds for the uniquely named own fixture: '+Error);Check(not FileExists(Path),'system recycling removes only the fixture path');
  end;
  WriteLn('PASS ',Checks,' Windows media shell checks');
 except on E:Exception do begin WriteLn('FAIL ',E.Message);Halt(1);end;end;
end.
