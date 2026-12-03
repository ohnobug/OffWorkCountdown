program SharePageTests;
{$mode objfpc}{$H+}{$codepage utf8}
uses SysUtils,Windows,SharePage;
var E:TSharePageEntries;Page:string;N,I:Integer;
procedure Check(OK:Boolean;const Name:string);begin Inc(N);if not OK then raise Exception.Create(Name);WriteLn('PASS ',Name);end;
begin
 SetMultiByteConversionCodePage(CP_UTF8);SetMultiByteRTLFileSystemCodePage(CP_UTF8);DefaultSystemCodePage:=CP_UTF8;
 SetLength(E,3);E[0].Name:='照片 & ''emoji 😀.JPG';E[0].RelativePath:=E[0].Name;E[0].Size:=1234;
 E[1].Name:='{{TITLE}} <script>alert(1)</script>.txt';E[1].RelativePath:=E[1].Name;
 E[2].Name:='目录';E[2].RelativePath:='目录';E[2].Directory:=True;
 Page:=RenderSharePage('test-token','','test-csrf',E,True);
 Check(Pos('照片 &amp; &#39;emoji 😀.JPG',Page)>0,'filenames are HTML escaped with Unicode retained');
 Check(Pos('<script>alert(1)</script>.txt',Page)=0,'untrusted filenames cannot inject executable markup');
 Check(Pos('{{TITLE}} &lt;script&gt;',Page)>0,'template markers inside filenames remain literal text');
 Check(Pos('%E7%85%A7%E7%89%87%20%26%20%27emoji%20%F0%9F%98%80.JPG?preview=1',Page)>0,'image request URLs encode UTF-8 and punctuation');
 Check(Pos('id="drop"',Page)>0,'upload-enabled root has real upload controls');
 Check(Pos('id="upload-shortcut"',Page)>0,'root upload action is visible before a long file list');
 SetLength(E,0);Page:=RenderSharePage('test-token','目录/下一级','',E,False);
 Check(Pos('id="drop"',Page)=0,'readonly share has no active drop zone');
 Check(Pos('id="upload-shortcut"',Page)=0,'readonly share has no misleading upload action');
 Check(Pos('aria-current="page">下一级',Page)>0,'nested directory uses a relative breadcrumb');
 Check(Pos('href="/test-token/%E7%9B%AE%E5%BD%95/"',Page)>0,'parent directory breadcrumb links are URL encoded');
 Check(Pos('这个文件夹还没有文件',Page)>0,'empty directory has a visible empty-state message');
 Check((ShareImageMIME('A.JPEG')='image/jpeg')and(ShareImageMIME('a.png')='image/png'),'raster MIME selection is case insensitive');
 Check((ShareImageMIME('x.svg')='')and(ShareImageMIME('x.html')='')and(ShareImageMIME('x.jpg.html')=''),'active content and double extension cannot enter raster whitelist');
 Page:=RenderSharePage('test-token','','</script>'+#39+'bad',E,True);
 Check(Pos('</script>''bad',Page)=0,'script string interpolation escapes delimiter and closing tag');
 Check(Pos('setRequestHeader(''X-CSRF-Token'',''\x3c/script\x3e\x27bad'')',Page)>0,'CSRF values are JavaScript escaped');
 SetLength(E,4);for I:=0 to 3 do begin E[I].Name:='image'+IntToStr(I)+'.jpg';E[I].RelativePath:=E[I].Name;E[I].Directory:=False;end;
 Page:=RenderSharePage('test-token','','',E,True);Check(Pos('data-view="grid"',Page)>0,'image-only folders open directly as a thumbnail gallery');
 WriteLn('PASS ',N,' share page renderer checks');
end.
