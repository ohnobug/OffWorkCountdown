program LiveClientSmoke;
{$mode objfpc}{$H+}{$codepage utf8}
uses SysUtils, Types, fpjson, ToolsConfig, LiveClient;
var C:TDesktopToolsConfig; Client:TLiveController; Started:QWord; Data:TJSONObject;
begin
  C:=LoadToolsConfig; Client:=TLiveController.Create;
  try
    Client.Start(Rect(10,10,330,190),C); Started:=GetTickCount64;
    while (Client.Poll=1)and(GetTickCount64-Started<35000) do Sleep(50);
    Data:=Client.Info;
    try if Data.Get('state',0)<>2 then raise Exception.Create(Data.AsJSON); finally Data.Free; end;
    WriteLn('PASS: Lazarus client loads DLL and starts H264/WebRTC through lighttpd');
    Client.Stop;
    if Client.Active then raise Exception.Create('Controller remained active after stop');
    WriteLn('PASS: Lazarus client stops native live service');
  finally Client.Free; end;
end.
