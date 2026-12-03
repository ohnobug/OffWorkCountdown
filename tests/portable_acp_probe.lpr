program PortableACPProbe;
{$mode objfpc}{$H+}{$codepage utf8}
uses Windows,SysUtils,Classes,AppConfig,ToolsConfig,V16Storage;
var Root,Target,Relative:string;C:TDesktopToolsConfig;N:Integer;
function U(const S:UnicodeString):string;
var E:UTF8String;
begin E:=UTF8Encode(S);SetLength(Result,Length(E));if Length(E)>0 then Move(E[1],Result[1],Length(E));SetCodePage(RawByteString(Result),CP_UTF8,False);end;
procedure Check(OK:Boolean;const S:string);begin Inc(N);if not OK then raise Exception.Create(S);WriteLn('PASS ',S);end;
begin
 WriteLn('DefaultSystemCodePage=',DefaultSystemCodePage);Root:=ExtractFilePath(ExtractFileDir(ConfigFileName));
 Check(IsPortableMode,'portable detected with native ACP');C:=LoadToolsConfig;
 Check((C.ScreenshotDir=Root+'screenshots')and(C.RecordDir=Root+'recordings'),'native ACP default folders use Wide executable root');
 Check(ToolsRoot=ExcludeTrailingPathDelimiter(Root),'native ACP asset root uses Wide module path');
 Relative:=U('截图 新目录');Target:=Root+Relative;C.ScreenshotDir:=Target;SaveToolsConfig(C);C:=LoadToolsConfig;
 Check(C.ScreenshotDir=Target,'native ACP portable tools Unicode path round trip');
 Check(ReadPortablePath(SavePortablePath(Target))=Target,'native ACP generic portable path round trip');
 WriteLn('PASS ',N,' ACP portable checks');
end.
