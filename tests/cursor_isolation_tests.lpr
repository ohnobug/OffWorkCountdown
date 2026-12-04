program CursorIsolationTests;
{$mode objfpc}{$H+}{$codepage utf8}
{$R ../app.res}
uses Interfaces,Forms,SysUtils,Classes,Windows,fpjson,CursorThemes,DesktopServices,V16Storage,TestWindowIsolation;
var Checks,I:Integer;Before:QWord;M:TCursorManager;O:TJSONObject;H:HCURSOR;Icon:TIconInfo;Previous,Base:string;
procedure Check(OK:Boolean;const Name:string);
begin Inc(Checks);if not OK then raise Exception.Create(Name);WriteLn('PASS ',Name);end;
function SystemSignature:QWord;
var K,J:Integer;Info:TIconInfo;BI:TBitmapInfo;B:Windows.BITMAP;DC:HDC;Data:array of Byte;Cursor:HCURSOR;
  procedure Mix(Value:Byte);begin Result:=(Result xor Value)*QWord(1099511628211);end;
  procedure Pixels(Bitmap:HBITMAP);
  var N,L:Integer;
  begin
    if Bitmap=0 then begin Mix(0);Exit;end;FillChar(B,SizeOf(B),0);if GetObject(Bitmap,SizeOf(B),@B)=0 then RaiseLastOSError;
    N:=B.bmWidth*Abs(B.bmHeight)*4;SetLength(Data,N);if N=0 then Exit;FillChar(Data[0],N,0);FillChar(BI,SizeOf(BI),0);
    BI.bmiHeader.biSize:=SizeOf(BI.bmiHeader);BI.bmiHeader.biWidth:=B.bmWidth;BI.bmiHeader.biHeight:=-Abs(B.bmHeight);BI.bmiHeader.biPlanes:=1;BI.bmiHeader.biBitCount:=32;
    if GetDIBits(DC,Bitmap,0,Abs(B.bmHeight),@Data[0],BI,DIB_RGB_COLORS)=0 then RaiseLastOSError;
    for L:=0 to N-1 do Mix(Data[L]);
  end;
begin
  Result:=QWord(14695981039346656037);DC:=CreateCompatibleDC(0);
  try for K:=0 to CursorRoleCount-1 do begin
    Cursor:=LoadCursorW(0,MAKEINTRESOURCEW(SystemCursorIDs[K]));if not GetIconInfo(Cursor,Info)then RaiseLastOSError;
    try for J:=0 to 3 do begin Mix((Info.xHotspot shr(J*8))and $ff);Mix((Info.yHotspot shr(J*8))and $ff);end;Pixels(Info.hbmColor);Pixels(Info.hbmMask);
    finally if Info.hbmColor<>0 then DeleteObject(Info.hbmColor);if Info.hbmMask<>0 then DeleteObject(Info.hbmMask);end;
  end;finally DeleteDC(DC);end;
end;
function Flag(const Name:string):Boolean;
var Data:TJSONObject;
begin Data:=LoadState('cursor');try Result:=Data.Get(Name,False);finally Data.Free;end;end;
begin
  Application.Initialize;HideTestApplicationWindow;Previous:=SysUtils.GetEnvironmentVariable('LOCALAPPDATA');
  Base:=ExpandFileName('lib/clock-context/cursor-guard-'+IntToStr(GetCurrentProcessID)+'-'+IntToStr(GetTickCount64));ForceDirectories(Base);SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(Base)));
  try
    try
      Before:=SystemSignature;O:=TJSONObject.Create;
      try O.Add('enabled',True);O.Add('dirty',True);O.Add('selected',0);O.Add('assetVersion',2);SaveState('cursor',O);finally O.Free;end;
      InitializeTestDesktopServices;M:=Services.Cursors;
      Check(not M.SystemCursorChangesAllowed,'ordinary GUI services explicitly forbid system cursor changes');
      Check(M.Enabled and Flag('enabled'),'constructor preserves the saved enabled preference');
      Check(Flag('dirty'),'non-mutating constructor does not claim to recover a dirty system scheme');
      Check(SystemSignature=Before,'constructor dirty recovery never changes any of 17 system cursor images or hotspots');
      for I:=0 to CursorRoleCount-1 do begin
        H:=M.PreviewCursor(I);Check(H<>0,'isolated manager creates a real preview cursor for role '+IntToStr(I));
        try Check(GetIconInfo(H,Icon)and not Icon.fIcon,'preview retains actual native cursor semantics');
        finally if Icon.hbmColor<>0 then DeleteObject(Icon.hbmColor);if Icon.hbmMask<>0 then DeleteObject(Icon.hbmMask);DestroyCursor(H);end;
      end;
      Check(SystemSignature=Before,'all real previews leave the global cursor scheme untouched');
      M.SelectTheme(1);M.Scale:=125;M.Apply;M.Save;
      Check(M.Enabled and Flag('enabled')and Flag('dirty'),'Apply persists enabled intent without clearing an unrecovered dirty marker');
      Check(SystemSignature=Before,'guarded Apply and Save never replace global cursor roles');
      M.Restore(False);Check(M.Enabled and Flag('dirty'),'Restore(False) preserves enabled intent and recovery evidence');
      M.Restore;Check(not M.Enabled and not Flag('enabled')and Flag('dirty'),'Restore can disable the saved preference without faking system recovery');
      Check(SystemSignature=Before,'both guarded Restore entry paths leave the global scheme unchanged');
      O:=LoadState('cursor');try O.Booleans['dirty']:=False;SaveState('cursor',O);finally O.Free;end;
      M.Apply;Check(M.Enabled and Flag('enabled')and not Flag('dirty'),'guarded Apply never invents a system-dirty marker');
      O:=LoadState('cursor');try O.Booleans['dirty']:=True;SaveState('cursor',O);finally O.Free;end;
      StopServices;Check(SystemSignature=Before,'destroying isolated services never restores or replaces system cursors');
      Check(not Services.Cursors.SystemCursorChangesAllowed and Services.Cursors.Enabled and Flag('dirty'),'lazy service recreation preserves isolation and saved enabled/dirty values');
      StopServices;Check(SystemSignature=Before,'recreated isolated services also have zero global cursor side effects');
      WriteLn('PASS ',Checks,' real cursor preview and system-isolation checks');
    except on E:Exception do begin WriteLn('FAIL ',E.ClassName,': ',E.Message);DumpExceptionBackTrace(Output);ExitCode:=1;end;end;
  finally StopServices;SetEnvironmentVariableW('LOCALAPPDATA',PWideChar(UTF8Decode(Previous)));end;
end.
