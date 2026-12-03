
Program CursorTests;
{$mode objfpc}{$H+}{$codepage utf8}

Uses SysUtils,Classes,Windows,fpjson,CursorThemes,V16Storage;

Var M,Migrated: TCursorManager;
  I,J,S,X,Y,Checks: Integer;
  H: HCURSOR;
  Info: TIconInfo;
  Base,Header: string;
  O: TJSONObject;
  Original: THandle;
  Data: TMemoryStream;
  Buf: array[0..11] Of AnsiChar;
Procedure Check(OK:Boolean;Const Text:String);
Begin
  Inc(Checks);
  If Not OK Then raise Exception.Create(Text);
End;
Begin
  Base := ExpandFileName('lib\tests\cursor-'+IntToStr(GetCurrentProcessId));
  ForceDirectories(Base);
  SetEnvironmentVariable('LOCALAPPDATA',PChar(Base));
  M := TCursorManager.Create;
  Try
    Check((M.Count=25)and(M.Theme(0).Name = '爱坤'),'25 themes with first Aikun');
    For I:=0 To M.Count-1 Do
      Begin
        M.SelectTheme(I);
        For S:=0 To 3 Do
          Begin
            M.Scale := 75+S*25;
            For J:=0 To 16 Do
              Begin
                M.GetHotspot(J,X,Y);
                H := M.PreviewCursor(J);
                Check(H<>0,'each role loads as a native cursor');
                Try
                  Check(GetIconInfo(H,Info),'native cursor metadata');
                  Try
                    Check(Not Info.fIcon,'CUR has cursor semantics');
                    Check((Info.xHotspot=DWORD(Round(X*Round(40*M.Scale/100)/40)))and(Info.yHotspot=DWORD(
                                                                                      Round(Y*Round(40*M.Scale
                                                                                      /100)/40))),Format(
                                           'scaled hotspot theme %d role %d scale %d got %d,%d expected %d,%d'
                                                                                                         ,[I,J
                                                                                                         ,M.
                                                                                                         Scale
                                                                                                         ,Info
                                                                                                         .
                                                                                                      xHotspot
                                                                                                         ,Info
                                                                                                         .
                                                                                                      yHotspot
                                                                                                         ,
                                                                                                         Round
                                                                                                         (X*
                                                                                                         Round
                                                                                                         (40*M
                                                                                                         .
                                                                                                         Scale
                                                                                                         /100)
                    /40),Round(Y*Round(40*M.Scale/100)/40)]));
                  Finally
                    If Info.hbmColor<>0 Then DeleteObject(Info.hbmColor);
                    If Info.hbmMask<>0 Then DeleteObject(Info.hbmMask);
              End;
          Finally
            DestroyCursor(H);
      End;
End;
End;
End;
M.SelectTheme(0);
M.Scale := 100;
M.Apply;
M.Restore;
Data := TMemoryStream.Create;
Try
  Data.LoadFromFile(ExtractFilePath(StatePath('cursor'))+'cursors\3.ani');
  Data.ReadBuffer(Buf,12);
  SetString(Header,PAnsiChar(@Buf[0]),12);
  Check((Copy(Header,1,4) = 'RIFF')and(Copy(Header,9,4) = 'ACON'),'waiting role uses native ANI');
Finally
  Data.Free;
End;
O := LoadState('cursor');
Try
  Check(Not O.Get('dirty',True)and not O.Get('enabled',True),'restore clears dirty and enabled states');
  O.Integers['assetVersion']:=0;
  O.Integers['hotx1']:=2;O.Integers['hoty1']:=2;
  O.Integers['hotx3']:=9;O.Integers['hoty3']:=7;
  SaveState('cursor',O);
Finally
  O.Free;
End;
Migrated:=TCursorManager.Create;
try
  Migrated.GetHotspot(1,X,Y);
  Check((X=19)and(Y=19),'old draft help hotspot moves onto the final visible arrow tip');
  Migrated.GetHotspot(3,X,Y);
  Check((X=9)and(Y=7),'user-adjusted hotspot survives the artwork migration');
  Migrated.Save;
  O:=LoadState('cursor');
  try Check(O.Get('assetVersion',0)=2,'cursor asset migration version persists');finally O.Free;end;
finally Migrated.Free;end;
WriteLn('PASS ',Checks,' cursor assets, hotspots, ANI, system apply and restore checks');
Finally
  M.Free;
End;
End.
