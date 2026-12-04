unit NativeChat;
{$mode objfpc}{$H+}{$codepage utf8}
interface
uses Classes,SysUtils,Windows,SyncObjs,fpjson;
const ChatBodyLimit=8192;ChatHistoryLimit=200;
type
  TChatMessage=record ID:Int64;Name,Text,Time:UTF8String;end;
  TChatMessages=array of TChatMessage;
  TNativeChat=class
  private
    FGuard:TCriticalSection;FMessages:TChatMessages;FLastID:Int64;FSession:UTF8String;
  public
    constructor Create;
    destructor Destroy;override;
    procedure Reset;
    function ReadSince(Since:Int64):UTF8String;
    function PostJSON(const Body:UTF8String;out Response:UTF8String):Boolean;
  end;
function ChatQuery(const Query:string;out Since:Int64):Boolean;
function IsChatQuery(const Query:string):Boolean;
implementation
uses JSONParser,JSONScanner,V16Storage;

function IsChatQuery(const Query:string):Boolean;
begin Result:=Pos('&im=chat&','&'+Query+'&')>0;end;
function ChatQuery(const Query:string;out Since:Int64):Boolean;
var Parts:TStringList;I,J,P:Integer;Key,Value:string;HasIM,HasSince:Boolean;
begin
  Result:=False;Since:=0;HasIM:=False;HasSince:=False;Parts:=TStringList.Create;
  try
    Parts.StrictDelimiter:=True;Parts.Delimiter:='&';Parts.DelimitedText:=Query;
    for I:=0 to Parts.Count-1 do begin
      P:=Pos('=',Parts[I]);if P=0 then Exit;Key:=Copy(Parts[I],1,P-1);Value:=Copy(Parts[I],P+1,MaxInt);
      if Key='im'then begin if HasIM or(Value<>'chat')then Exit;HasIM:=True;end
      else if Key='since'then begin
        if HasSince or(Value='')then Exit;
        for J:=1 to Length(Value)do if not(Value[J]in['0'..'9'])then Exit;
        if not TryStrToInt64(Value,Since)or(Since<0)then Exit;HasSince:=True;
      end else Exit;
    end;
    Result:=HasIM;
  finally Parts.Free;end;
end;

function NextUTF8(const S:RawByteString;var I:Integer;out Code:Cardinal):Boolean;
var B:Byte;Need,J:Integer;C:Cardinal;
begin
  Result:=False;if I>Length(S)then Exit;B:=Byte(S[I]);Inc(I);
  if B<$80 then begin Code:=B;Exit(True);end;
  if(B>=$C2)and(B<=$DF)then begin Need:=1;C:=B and $1F;end
  else if(B>=$E0)and(B<=$EF)then begin Need:=2;C:=B and $0F;end
  else if(B>=$F0)and(B<=$F4)then begin Need:=3;C:=B and $07;end else Exit;
  if I+Need-1>Length(S)then Exit;
  for J:=1 to Need do begin
    B:=Byte(S[I]);if(B<$80)or(B>$BF)then Exit;
    C:=(C shl 6)or(B and $3F);Inc(I);
  end;
  if((Need=1)and(C<$80))or((Need=2)and(C<$800))or((Need=3)and(C<$10000))
    or(C>$10FFFF)or((C>=$D800)and(C<=$DFFF))then Exit;
  Code:=C;Result:=True;
end;
function ValidUTF8(const S:RawByteString):Boolean;
var I:Integer;C:Cardinal;
begin I:=1;while I<=Length(S)do if not NextUTF8(S,I,C)then Exit(False);Result:=True;end;
function FlatObject(const S:UTF8String):Boolean;
var I,Depth:Integer;Quoted,Escaped,Closed:Boolean;
begin
  // The API accepts one flat object with two string values. Reject nested
  // containers before invoking the recursive JSON parser, even within 8 KiB.
  Depth:=0;Quoted:=False;Escaped:=False;Closed:=False;
  for I:=1 to Length(S)do begin
    if Quoted then begin
      if Escaped then Escaped:=False else if S[I]='\'then Escaped:=True else if S[I]='"'then Quoted:=False;
      Continue;
    end;
    case S[I]of
      '"':Quoted:=True;
      '{':begin if(Depth<>0)or Closed then Exit(False);Depth:=1;end;
      '}':begin if Depth<>1 then Exit(False);Depth:=0;Closed:=True;end;
      '[',']':Exit(False);
    end;
  end;
  Result:=(Depth=0)and Closed and not Quoted;
end;
function Whitespace(C:Cardinal):Boolean;
begin
  Result:=(C<=32)or(C=$85)or(C=$A0)or(C=$1680)or((C>=$2000)and(C<=$200A))
    or(C=$2028)or(C=$2029)or(C=$202F)or(C=$205F)or(C=$3000)or(C=$FEFF)or(C=$200B);
end;
function ValidField(const S:UTF8String;Limit:Integer;Nickname:Boolean):Boolean;
var I,N:Integer;C:Cardinal;HasContent:Boolean;
begin
  I:=1;N:=0;HasContent:=False;
  while I<=Length(S)do begin
    if not NextUTF8(S,I,C)then Exit(False);Inc(N);if N>Limit then Exit(False);
    if(C=0)or(C=$7F)or((C<32)and(Nickname or not(C in[9,10,13])))then Exit(False);
    if not Whitespace(C)then HasContent:=True;
  end;
  Result:=HasContent;
end;

function NormalizeUnicodeEscapes(const S:UTF8String):UTF8String;
// Keep escaped ASCII as JSON syntax. Expand non-ASCII escapes into validated
// UTF-8 bytes to avoid the FPC 3.2 scanner's host-ANSI conversion boundary.
var I,U,L:Integer;Quoted:Boolean;
  procedure AddByte(B:Byte);
  var N:Integer;
  begin N:=Length(Result);SetLength(Result,N+1);Result[N+1]:=AnsiChar(B);end;
  procedure AddCodepoint(C:Integer);
  begin
    if C<$800 then begin AddByte($C0 or(C shr 6));AddByte($80 or(C and $3F));end
    else if C<$10000 then begin AddByte($E0 or(C shr 12));AddByte($80 or((C shr 6)and $3F));AddByte($80 or(C and $3F));end
    else begin AddByte($F0 or(C shr 18));AddByte($80 or((C shr 12)and $3F));AddByte($80 or((C shr 6)and $3F));AddByte($80 or(C and $3F));end;
  end;
begin
  Result:='';I:=1;Quoted:=False;
  while I<=Length(S)do begin
    if S[I]='"'then begin Quoted:=not Quoted;Result:=Result+S[I];Inc(I);Continue;end;
    if Quoted and(S[I]='\')and(I<Length(S))then begin
      if(S[I+1]='u')and(I+5<=Length(S))and TryStrToInt('$'+Copy(S,I+2,4),U)then begin
        if U>=$80 then begin
          if(U>=$D800)and(U<=$DBFF)then begin
            if(I+11>Length(S))or(Copy(S,I+6,2)<>'\u')or not TryStrToInt('$'+Copy(S,I+8,4),L)or(L<$DC00)or(L>$DFFF)then raise Exception.Create('Invalid Unicode escape');
            U:=$10000+((U-$D800)shl 10)+(L-$DC00);Inc(I,6);
          end else if(U>=$DC00)and(U<=$DFFF)then raise Exception.Create('Invalid Unicode escape');
          AddCodepoint(U);Inc(I,6);Continue;
        end;
        Result:=Result+Copy(S,I,6);Inc(I,6);Continue;
      end;
      Result:=Result+Copy(S,I,2);Inc(I,2);Continue;
    end;
    Result:=Result+S[I];Inc(I);
  end;
end;
function MessageJSON(const M:TChatMessage):TJSONObject;
begin
  Result:=TJSONObject.Create;Result.Add('id',M.ID);Result.Add('name',M.Name);Result.Add('text',M.Text);Result.Add('time',M.Time);
end;
function UTCTime:UTF8String;
var T:TSystemTime;
begin
  GetSystemTime(T);Result:=Format('%.4d-%.2d-%.2dT%.2d:%.2d:%.2d.%.3dZ',
    [T.wYear,T.wMonth,T.wDay,T.wHour,T.wMinute,T.wSecond,T.wMilliseconds]);
end;
constructor TNativeChat.Create;
begin inherited;FGuard:=TCriticalSection.Create;Reset;end;
destructor TNativeChat.Destroy;
begin FGuard.Free;inherited;end;
procedure TNativeChat.Reset;
var Session:UTF8String;
begin
  Session:=RandomSecret;FGuard.Acquire;
  try SetLength(FMessages,0);FLastID:=0;FSession:=Session;finally FGuard.Release;end;
end;
function TNativeChat.ReadSince(Since:Int64):UTF8String;
var Snapshot:TChatMessages;LastID:Int64;Session:UTF8String;I:Integer;A:TJSONArray;O:TJSONObject;
begin
  // Take an immutable snapshot under a short lock; JSON serialization and
  // network I/O never hold the history lock or block other participants.
  FGuard.Acquire;
  try Snapshot:=Copy(FMessages,0,Length(FMessages));LastID:=FLastID;Session:=FSession;finally FGuard.Release;end;
  O:=TJSONObject.Create;A:=TJSONArray.Create;
  try
    for I:=0 to High(Snapshot)do if Snapshot[I].ID>Since then A.Add(MessageJSON(Snapshot[I]));
    O.Add('messages',A);O.Add('lastId',LastID);O.Add('session',Session);Result:=O.AsJSON;
  finally O.Free;end;
end;
function TNativeChat.PostJSON(const Body:UTF8String;out Response:UTF8String):Boolean;
var D,NameData,TextData:TJSONData;P:TJSONParser;M:TChatMessage;I,N:Integer;O:TJSONObject;Session:UTF8String;
begin
  Result:=False;Response:='';D:=nil;P:=nil;
  if(Length(Body)=0)or(Length(Body)>ChatBodyLimit)or not ValidUTF8(Body)or not FlatObject(Body)then Exit;
  try
    try
      P:=TJSONParser.Create(NormalizeUnicodeEscapes(Body),[joUTF8,joStrict]);D:=P.Parse;
      if not(D is TJSONObject)or(D.Count<>2)then Exit;
      NameData:=TJSONObject(D).Find('name');TextData:=TJSONObject(D).Find('text');
      if not(NameData is TJSONString)or not(TextData is TJSONString)then Exit;
      M.Name:=NameData.AsString;M.Text:=TextData.AsString;
      if not ValidField(M.Name,24,True)or not ValidField(M.Text,1000,False)then Exit;
    except on Exception do Exit;end;
  finally D.Free;P.Free;end;
  M.Time:=UTCTime;
  FGuard.Acquire;
  try
    Inc(FLastID);M.ID:=FLastID;N:=Length(FMessages);
    if N=ChatHistoryLimit then begin for I:=1 to N-1 do FMessages[I-1]:=FMessages[I];Dec(N);end
    else SetLength(FMessages,N+1);
    FMessages[N]:=M;Session:=FSession;
  finally FGuard.Release;end;
  O:=TJSONObject.Create;
  try O.Add('message',MessageJSON(M));O.Add('lastId',M.ID);O.Add('session',Session);Response:=O.AsJSON;finally O.Free;end;
  Result:=True;
end;
end.
