program NativeRTMPTests;
{$mode objfpc}{$H+}{$codepage utf8}
uses Classes,SysUtils,Math,Windows,WinSock,SyncObjs,NativeRTMP;
type
 TMessage=record Kind:Byte;Stamp,StreamID:DWORD;Body:RawByteString;end;
 TChannel=record Remaining,Size,Stamp,StreamID:DWORD;Kind:Byte;Extended:Boolean;Body:RawByteString;end;
 TFakeRTMP=class(TThread)
 private
  FListener,FSocket:TSocket;FInputChunk,FOutputChunk:Integer;
  FChannels:array[0..63]of TChannel;
  function ReadBytes(N:Integer):RawByteString;
  procedure Wire(const S:RawByteString);
  function ReceiveMessage:TMessage;
  function Command(const Name:string):TMessage;
  procedure Message(Kind:Byte;const Body:RawByteString;Stamp:DWORD=0;Channel:Byte=3;Format:Byte=0);
  procedure Idle;
 protected procedure Execute;override;
 public
  Port,Mode,Frames,Checks:Integer;ErrorText,PublishName:string;Connected,Configured,Complete:TEvent;
  Videos:array[0..2]of TMessage;Configuration:TMessage;PingReply,Ack,Handshake,AppCorrect:Boolean;
  constructor Create(AMode:Integer);
  destructor Destroy;override;
 end;
 TConnectWorker=class(TThread)
 public Client:TNativeRTMP;ErrorText:string;Flood:Boolean;Frame:RawByteString;
 protected procedure Execute;override;
 end;
var WSA:TWSAData;Server:TFakeRTMP;Client:TNativeRTMP;Worker:TConnectWorker;
  SPS,PPS,IDR,PFrame:RawByteString;Units:TNALUnits;Checks,I:Integer;Start:QWord;Failed:Boolean;Msg:string;
function Bytes(const A:array of Byte):RawByteString;
var J:Integer;
begin SetLength(Result,Length(A));SetCodePage(Result,CP_UTF8,False);for J:=0 to High(A)do Result[J+1]:=AnsiChar(A[J]);end;
function Join(const A:array of RawByteString):RawByteString;
var J,P,N:Integer;
begin N:=0;for J:=0 to High(A)do Inc(N,Length(A[J]));SetLength(Result,N);SetCodePage(Result,CP_UTF8,False);P:=1;for J:=0 to High(A)do if Length(A[J])>0 then begin Move(A[J][1],Result[P],Length(A[J]));Inc(P,Length(A[J]));end;end;
function Big(Value:DWORD;Count:Integer=4):RawByteString;
var J:Integer;
begin SetLength(Result,Count);SetCodePage(Result,CP_UTF8,False);for J:=1 to Count do Result[J]:=AnsiChar((Value shr((Count-J)*8))and 255);end;
function ReadBig(const B:RawByteString;P,N:Integer):DWORD;
var J:Integer;
begin Result:=0;for J:=0 to N-1 do Result:=(Result shl 8)or Ord(B[P+J]);end;
function Text(const S:RawByteString):RawByteString;
begin Result:=Join([Bytes([2]),Big(Length(S),2),S]);end;
function Number(N:Double):RawByteString;
var Q:QWord;J:Integer;
begin Move(N,Q,8);Result:=Bytes([0]);for J:=7 downto 0 do Result:=Join([Result,Bytes([(Q shr(J*8))and 255])]);end;
function PropertyValue(const Name,S:RawByteString):RawByteString;
begin Result:=Join([Big(Length(Name),2),Name,Text(S)]);end;
function Status(const Name,Code,Level:RawByteString;Transaction:Integer=0):RawByteString;
begin Result:=Join([Text(Name),Number(Transaction),Bytes([5,3]),PropertyValue('level',Level),PropertyValue('code',Code),Bytes([0,0,9])]);end;
procedure Check(OK:Boolean;const S:string);
begin Inc(Checks);if not OK then raise Exception.Create(S);WriteLn('PASS ',S);end;
constructor TFakeRTMP.Create(AMode:Integer);
var A:TSockAddrIn;N:Integer;
begin
 inherited Create(True);Mode:=AMode;FListener:=INVALID_SOCKET;FSocket:=INVALID_SOCKET;FInputChunk:=128;FOutputChunk:=128;
 Connected:=TEvent.Create(nil,True,False,'');Configured:=TEvent.Create(nil,True,False,'');Complete:=TEvent.Create(nil,True,False,'');
 FListener:=socket(AF_INET,SOCK_STREAM,IPPROTO_TCP);if FListener=INVALID_SOCKET then raise Exception.Create('fake listener socket');
 FillChar(A,SizeOf(A),0);A.sin_family:=AF_INET;A.sin_addr.S_addr:=htonl(INADDR_LOOPBACK);A.sin_port:=0;
 if bind(FListener,A,SizeOf(A))<>0 then raise Exception.Create('fake listener bind');N:=SizeOf(A);getsockname(FListener,A,N);Port:=ntohs(A.sin_port);
 if listen(FListener,1)<>0 then raise Exception.Create('fake listener listen');Start;
end;
destructor TFakeRTMP.Destroy;
begin
 Terminate;if FSocket<>INVALID_SOCKET then shutdown(FSocket,2);if FListener<>INVALID_SOCKET then closesocket(FListener);WaitFor;
 if FSocket<>INVALID_SOCKET then closesocket(FSocket);Connected.Free;Configured.Free;Complete.Free;inherited;
end;
function TFakeRTMP.ReadBytes(N:Integer):RawByteString;
var P,R:Integer;
begin SetLength(Result,N);SetCodePage(Result,CP_UTF8,False);P:=1;while P<=N do begin if Terminated then raise Exception.Create('fake stopped');R:=recv(FSocket,Result[P],N-P+1,0);if R<=0 then raise Exception.Create('fake read end');Inc(P,R);end;end;
procedure TFakeRTMP.Wire(const S:RawByteString);
var P,N,R:Integer;
begin P:=1;while P<=Length(S)do begin N:=Length(S)-P+1;if N>17 then N:=17;R:=WinSock.send(FSocket,S[P],N,0);if R<=0 then raise Exception.Create('fake send end');Inc(P,R);end;end;
function TFakeRTMP.ReceiveMessage:TMessage;
var H,B:RawByteString;ID,Format,N,J:Integer;
begin
 repeat
  H:=ReadBytes(1);ID:=Ord(H[1])and 63;Format:=Ord(H[1])shr 6;if ID<2 then raise Exception.Create('unexpected test channel');
  if Format=0 then begin
   H:=ReadBytes(11);FChannels[ID].Stamp:=ReadBig(H,1,3);FChannels[ID].Size:=ReadBig(H,4,3);FChannels[ID].Kind:=Ord(H[7]);
   FChannels[ID].StreamID:=0;for J:=0 to 3 do FChannels[ID].StreamID:=FChannels[ID].StreamID or(DWORD(Ord(H[8+J]))shl(J*8));
   FChannels[ID].Extended:=FChannels[ID].Stamp=$ffffff;FChannels[ID].Remaining:=FChannels[ID].Size;FChannels[ID].Body:='';
  end else if Format<>3 then raise Exception.Create('unexpected test chunk format');
  if FChannels[ID].Extended then begin H:=ReadBytes(4);FChannels[ID].Stamp:=ReadBig(H,1,4);end;
  N:=FChannels[ID].Remaining;if N>FInputChunk then N:=FInputChunk;B:=ReadBytes(N);FChannels[ID].Body:=Join([FChannels[ID].Body,B]);Dec(FChannels[ID].Remaining,N);
  if FChannels[ID].Remaining=0 then begin
   Result.Kind:=FChannels[ID].Kind;Result.Stamp:=FChannels[ID].Stamp;Result.StreamID:=FChannels[ID].StreamID;Result.Body:=FChannels[ID].Body;
   if(Result.Kind=1)and(Length(Result.Body)=4)then FInputChunk:=ReadBig(Result.Body,1,4);
   if(Result.Kind=4)and(Length(Result.Body)>=6)and(ReadBig(Result.Body,1,2)=7)then PingReply:=Copy(Result.Body,3,4)=Bytes([$12,$34,$56,$ff]);
   if Result.Kind=3 then Ack:=True;Exit;
  end;
 until False;
end;
function TFakeRTMP.Command(const Name:string):TMessage;
var N:Integer;
begin repeat Result:=ReceiveMessage;if(Result.Kind=20)and(Length(Result.Body)>=3)and(Result.Body[1]=#2)then begin N:=ReadBig(Result.Body,2,2);if Copy(Result.Body,4,N)=Name then Exit;end;until False;end;
procedure TFakeRTMP.Message(Kind:Byte;const Body:RawByteString;Stamp:DWORD;Channel:Byte;Format:Byte);
var Header,Ext,Payload:RawByteString;P,N:Integer;
begin
 Payload:=Body;SetCodePage(Payload,CP_UTF8,False);
 Ext:='';if Stamp>=$ffffff then Ext:=Big(Stamp);
 Header:=Bytes([(Format shl 6)or Channel]);
 if Format=0 then Header:=Join([Header,Big(Math.Min(Stamp,DWORD($ffffff)),3),Big(Length(Payload),3),Bytes([Kind,0,0,0,0])])
 else if Format=1 then Header:=Join([Header,Big(Stamp,3),Big(Length(Payload),3),Bytes([Kind])])
 else if Format=2 then Header:=Join([Header,Big(Stamp,3)]);
 Header:=Join([Header,Ext]);P:=1;repeat N:=Length(Payload)-P+1;if N>FOutputChunk then N:=FOutputChunk;Wire(Join([Header,Copy(Payload,P,N)]));Inc(P,N);Header:=Join([Bytes([$c0 or Channel]),Ext]);until P>Length(Payload);
end;
procedure TFakeRTMP.Idle;begin while not Terminated do Sleep(5);end;
procedure TFakeRTMP.Execute;
var C0C1,S1,C2,LongCommand:RawByteString;M:TMessage;N,J:Integer;
begin
 try
  FSocket:=accept(FListener,nil,nil);if FSocket=INVALID_SOCKET then Exit;N:=6000;setsockopt(FSocket,SOL_SOCKET,SO_RCVTIMEO,@N,SizeOf(N));setsockopt(FSocket,SOL_SOCKET,SO_SNDTIMEO,@N,SizeOf(N));Connected.SetEvent;
  if Mode=3 then begin Idle;Exit;end;
  C0C1:=ReadBytes(1537);SetLength(S1,1536);SetCodePage(S1,CP_UTF8,False);for J:=1 to 1536 do S1[J]:=AnsiChar((J*133)and 255);
  Wire(Join([Bytes([3]),S1,Copy(C0C1,2,1536)]));C2:=ReadBytes(1536);Handshake:=(C0C1[1]=#3)and(Copy(C0C1,6,4)=Bytes([0,0,0,0]))and(C2=S1);
  M:=Command('connect');AppCorrect:=(Pos(Text('live'),M.Body)>0)and(Pos('rtmp://127.0.0.1:',M.Body)>0)and(Pos('testsecret',M.Body)=0);
  if Mode=1 then begin Message(20,Status('_error','NetConnection.Connect.Rejected','error',1));Idle;Exit;end;
  if Mode=4 then begin Message(1,Big(0),0,2);Idle;Exit;end;
  Message(1,Big(64),0,2);FOutputChunk:=64;Message(5,Big(64),0,2);Message(6,Join([Big(4096),Bytes([2])]),0,2);Message(4,Bytes([0,6,$12,$34,$56,$ff]),0,2);
  Message(20,Status('_result','NetConnection.Connect.Success','status',1));
  LongCommand:=Join([Text('onBWDone'),Number(0),Bytes([5]),Text(StringOfChar('x',140))]);
  Message(20,LongCommand,7,3,1);Message(20,LongCommand,8,3,2);Message(20,LongCommand,8,3,3);Message(20,LongCommand,$1000002,7,0);
  M:=Command('createStream');Message(20,Join([Text('_result'),Number(2),Bytes([5]),Number(1)]));
  M:=Command('publish');PublishName:=string(M.Body);
  if Mode=2 then begin Message(20,Status('onStatus','NetStream.Publish.BadName','error'));Idle;Exit;end;
  Message(20,Status('onStatus','NetStream.Publish.Start','status'));
  repeat M:=ReceiveMessage;until M.Kind=9;Configuration:=M;Configured.SetEvent;
  if Mode=6 then begin Idle;Exit;end;
  // Deliberately incomplete control header must never block video delivery.
  Wire(Bytes([2,0,0,0]));
  while Frames<3 do begin M:=ReceiveMessage;if M.Kind=9 then begin Videos[Frames]:=M;Inc(Frames);end;end;
  Complete.SetEvent;Idle;
 except on E:Exception do if not Terminated then begin ErrorText:=E.Message;Complete.SetEvent;end;end;
end;
procedure TConnectWorker.Execute;
begin
 try Client.Connect(SPS,PPS);if Flood then while not Terminated do Client.SendAccessUnit(Frame,0);
 except on E:Exception do ErrorText:=E.Message;end;
end;
procedure Finish;
begin Worker.Free;Worker:=nil;Client.Free;Client:=nil;Server.Free;Server:=nil;end;
begin
 Server:=nil;Client:=nil;Worker:=nil;WSAStartup($0202,WSA);
 try
  try
   SPS:=Bytes([$67,$42,$80,$1e,$da,$02,$80,$b7,$fe,$05,$01,$ed,$00,$f0,$88,$45,$80]);PPS:=Bytes([$68,$ce,$06,$e2]);
   SetLength(IDR,9001);SetCodePage(IDR,CP_UTF8,False);IDR[1]:=#$65;for I:=2 to Length(IDR)do IDR[I]:=#$ab;
   PFrame:=Bytes([$41,$9a,$ff,$80]);
   Units:=SplitNALs(Join([Bytes([0,0,0,1]),SPS,Bytes([0,0,1]),PPS]));Check((Length(Units)=2)and(Units[0]=SPS)and(Units[1]=PPS),'Annex B splitting preserves high bytes under the actual system code page');
   Units:=SplitNALs(Join([Big(Length(IDR)),IDR]));Check((Length(Units)=1)and(Units[0]=IDR),'AVCC splitting preserves every H264 byte');
   Failed:=False;try Units:=SplitNALs(Bytes([0,0,0,8,$65,1]));except Failed:=True;end;Check(Failed,'malformed AVCC length is rejected');
   Server:=TFakeRTMP.Create(0);Client:=TNativeRTMP.Create(Server.Port,'live/testtoken','publisher','testsecret');Client.Connect(SPS,PPS);
   Check(Server.Handshake,'fragmented simple handshake echoes all 1536 server bytes');Check(Server.AppCorrect,'connect contains correct app and tcUrl without publisher secret');
   Start:=GetTickCount64;Client.SendAccessUnit(Join([Bytes([0,0,0,1]),IDR]),0);Client.SendAccessUnit(Join([Big(Length(PFrame)),PFrame]),Int64($1000005)*10000);Client.SendAccessUnit(Join([Big(Length(PFrame)),PFrame]),10000);
   Check(GetTickCount64-Start<2000,'an incomplete incoming control header cannot stall video publication');
   Check(Server.Complete.WaitFor(2000)=wrSignaled,'fake server receives all three complete video messages');Check(Server.ErrorText='','server decodes the native client wire format');
   Check(Server.Configuration.Body=Join([Bytes([$17,0,0,0,0,1,$42,$80,$1e,$ff,$e1]),Big(Length(SPS),2),SPS,Bytes([1]),Big(Length(PPS),2),PPS]),'AVC sequence header carries exact SPS, PPS, profile and four-byte NAL lengths');
   Check((Server.Frames=3)and(Server.Videos[0].Kind=9),'native publishing sends real RTMP video messages');
   Check(Copy(Server.Videos[0].Body,1,9)=Bytes([$17,1,0,0,0,0,0,$23,$29]),'keyframe video packet carries exact AVC length prefix');
   Check(Copy(Server.Videos[0].Body,10,MaxInt)=IDR,'chunked 9001-byte IDR round-trips without code page conversion');
   Check((Server.Videos[1].Stamp=$1000005)and(Server.Videos[2].Stamp=$1000005),'extended timestamps survive chunks and backwards capture time is clamped');
   Check(Copy(Server.Videos[1].Body,1,5)=Bytes([$27,1,0,0,0]),'inter frames use AVC NALU packets with zero composition offset');
   Check(Server.PingReply,'server ping request is answered with identical timestamp bytes');Check(Server.Ack,'receive acknowledgement window produces an RTMP acknowledgement');
   Check(Pos('testtoken?user=publisher&secret=testsecret',Server.PublishName)>0,'publish query matches SRS on_publish authentication contract');Finish;
   for I:=1 to 2 do begin
    Server:=TFakeRTMP.Create(I);Client:=TNativeRTMP.Create(Server.Port,'live/testtoken','publisher','testsecret');Failed:=False;Msg:='';Start:=GetTickCount64;
    try Client.Connect(SPS,PPS);except on E:Exception do begin Failed:=True;Msg:=E.Message;end;end;
    Check(Failed and(GetTickCount64-Start<2000),'server rejection is reported promptly at stage '+IntToStr(I));Check(Pos('testsecret',Msg)=0,'server rejection errors do not expose the publish secret');Finish;
   end;
   Server:=TFakeRTMP.Create(4);Client:=TNativeRTMP.Create(Server.Port,'live/testtoken','publisher','testsecret');Failed:=False;try Client.Connect(SPS,PPS);except Failed:=True;end;Check(Failed,'zero incoming chunk size is rejected instead of looping');Finish;
   Server:=TFakeRTMP.Create(3);Client:=TNativeRTMP.Create(Server.Port,'live/testtoken','publisher','testsecret');Worker:=TConnectWorker.Create(True);Worker.Client:=Client;Worker.Start;
   Check(Server.Connected.WaitFor(1000)=wrSignaled,'silent-handshake fixture accepts the real TCP connection');Start:=GetTickCount64;Client.Interrupt;Worker.WaitFor;
   Check((GetTickCount64-Start<500)and(Worker.ErrorText<>''),'Interrupt wakes a silent RTMP handshake without waiting for socket timeout');Finish;
   Server:=TFakeRTMP.Create(6);Client:=TNativeRTMP.Create(Server.Port,'live/testtoken','publisher','testsecret');Worker:=TConnectWorker.Create(True);Worker.Client:=Client;Worker.Flood:=True;
   SetLength(Worker.Frame,300005);SetCodePage(Worker.Frame,CP_UTF8,False);for I:=1 to Length(Worker.Frame)do Worker.Frame[I]:=#$ab;Worker.Frame[1]:=#0;Worker.Frame[2]:=#0;Worker.Frame[3]:=#0;Worker.Frame[4]:=#1;Worker.Frame[5]:=#$65;Worker.Start;
   Check(Server.Configured.WaitFor(2000)=wrSignaled,'congested-send fixture completes publish and AVC configuration');Sleep(80);Start:=GetTickCount64;Client.Interrupt;Worker.WaitFor;
   Check((GetTickCount64-Start<500)and(Worker.ErrorText<>''),'Interrupt promptly exits video sending even when the server stops reading');Finish;
   Client:=TNativeRTMP.Create(1,'live/testtoken','publisher','testsecret');Start:=GetTickCount64;Failed:=False;try Client.Connect(SPS,PPS);except Failed:=True;end;Check(Failed and(GetTickCount64-Start<5500),'refused local TCP connection respects the five-second connection deadline');Finish;
   WriteLn('PASS ',Checks,' native RTMP wire, control, AVC and cancellation checks; ACP=',DefaultSystemCodePage);
  except on E:Exception do begin WriteLn('FAIL ',E.ClassName,': ',E.Message);DumpExceptionBackTrace(Output);ExitCode:=1;end;end;
 finally if Worker<>nil then begin Worker.Terminate;if Client<>nil then Client.Interrupt;end;Finish;WSACleanup;end;
end.
