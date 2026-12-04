program QRDecoderTests;
{$mode objfpc}{$H+}{$codepage utf8}{$pointermath on}
uses Interfaces,Classes,SysUtils,Types,Windows,Graphics,fpjson,JSONParser,QRDecoder;
type
  TTestImage=record Bytes:TBytes;W,H,Stride:Integer;BottomUp:Boolean;end;
  TWorker=class(TThread)
    Image:TTestImage;Expected:UTF8String;Failure:string;
    procedure Execute;override;
  end;
var Fixtures:TJSONData;Cases:TJSONArray;Results:TQRCodeResults;Error:string;Image,Other:TTestImage;
  B:TBitmap;I,J,K,Checks,BeforeGDI:Integer;Expected:UTF8String;Workers:array[0..3]of TWorker;InputStream:TFileStream;
procedure Check(Value:Boolean;const Caption:string);
begin Inc(Checks);if not Value then raise Exception.Create(Caption);WriteLn('PASS ',Caption);end;
function MakeImage(W,H:Integer;Padding:Integer=0;BottomUp:Boolean=False):TTestImage;
begin Result.W:=W;Result.H:=H;Result.Stride:=W*4+Padding;Result.BottomUp:=BottomUp;SetLength(Result.Bytes,Result.Stride*H);FillByte(Result.Bytes[0],Length(Result.Bytes),255);end;
function RowOffset(const Img:TTestImage;Y:Integer):Integer;
begin if Img.BottomUp then Result:=(Img.H-1-Y)*Img.Stride else Result:=Y*Img.Stride;end;
function FirstPixel(const Img:TTestImage):Pointer;
begin Result:=@Img.Bytes[RowOffset(Img,0)];end;
function VisualStride(const Img:TTestImage):Integer;
begin if Img.BottomUp then Result:=-Img.Stride else Result:=Img.Stride;end;
function Hash(const Img:TTestImage):QWord;
var N:Integer;
begin Result:=0;for N:=0 to High(Img.Bytes)do Result:=Result*QWord(1099511628211)xor Img.Bytes[N];end;
procedure PaintCode(var Img:TTestImage;CaseIndex,X0,Y0,Scale:Integer;Rotation:Integer=0;Mirror:Boolean=False;Inverted:Boolean=False);
var Matrix:TJSONArray;S:UTF8String;X,Y,DX,DY,MX,XX,YY,N,Offset,V:Integer;
begin
  Matrix:=Cases.Objects[CaseIndex].Arrays['matrix'];N:=Matrix.Count;
  if Inverted then FillByte(Img.Bytes[0],Length(Img.Bytes),0);
  for Y:=0 to N-1 do begin S:=Matrix.Strings[Y];for X:=0 to N-1 do begin
    MX:=X;if Mirror then MX:=N-1-X;
    case Rotation mod 4 of
      0:begin DX:=MX;DY:=Y;end;1:begin DX:=N-1-Y;DY:=MX;end;
      2:begin DX:=N-1-MX;DY:=N-1-Y;end;3:begin DX:=Y;DY:=N-1-MX;end;
    end;
    V:=255;if S[X+1]='1'then V:=0;if Inverted then V:=255-V;
    for YY:=0 to Scale-1 do for XX:=0 to Scale-1 do begin
      Offset:=RowOffset(Img,Y0+DY*Scale+YY)+(X0+DX*Scale+XX)*4;
      Img.Bytes[Offset]:=V;Img.Bytes[Offset+1]:=V;Img.Bytes[Offset+2]:=V;
      Img.Bytes[Offset+3]:=0; // GDI alpha=0 must not erase real RGB pixels.
    end;
  end;end;
end;
function FindText(const R:TQRCodeResults;const Value:UTF8String):Integer;
var N:Integer;
begin for N:=0 to High(R)do if R[N].Text=Value then Exit(N);Result:=-1;end;
procedure DecodeAndCheck(const Img:TTestImage;const Value:UTF8String;const Name:string);
var R:TQRCodeResults;E:string;Before:QWord;
begin
  Before:=Hash(Img);Check(DecodeQRCodeBGRA(FirstPixel(Img),Img.W,Img.H,VisualStride(Img),R,E)and(E=''),Name+' processing completes');
  Check(FindText(R,Value)>=0,Name+' returns exact UTF8 text');Check(Hash(Img)=Before,Name+' never modifies caller pixels');
end;
procedure TWorker.Execute;
var N:Integer;R:TQRCodeResults;E:string;
begin
  try for N:=1 to 6 do
    if not DecodeQRCodeBGRA(FirstPixel(Image),Image.W,Image.H,VisualStride(Image),R,E)or(FindText(R,Expected)<0)then begin Failure:='worker result: '+E;Exit;end;
  except on E:Exception do Failure:=E.Message;end;
end;
procedure PaintBitmap(const Img:TTestImage;Bitmap:TBitmap);
var X,Y,Offset:Integer;
begin
  Bitmap.PixelFormat:=pf24bit;Bitmap.SetSize(Img.W,Img.H);Bitmap.Canvas.Brush.Color:=clWhite;Bitmap.Canvas.FillRect(0,0,Img.W,Img.H);
  for Y:=0 to Img.H-1 do for X:=0 to Img.W-1 do begin Offset:=RowOffset(Img,Y)+X*4;if Img.Bytes[Offset]=0 then Bitmap.Canvas.Pixels[X,Y]:=clBlack;end;
end;
begin
  Fixtures:=nil;B:=nil;
  try
    SetMultiByteConversionCodePage(936);SetMultiByteRTLFileSystemCodePage(936);
    if ParamStr(1)='--missing'then begin
      Image:=MakeImage(32,32);Check(not DecodeQRCodeBGRA(FirstPixel(Image),32,32,128,Results,Error)and(Error<>'')and(Length(Results)=0),'missing component fails clearly without loading a DLL from the working directory');
      WriteLn('PASS ',Checks,' missing-component check');Halt(0);
    end;
    InputStream:=TFileStream.Create('tests/fixtures/qr-codes.json',fmOpenRead or fmShareDenyNone);try Fixtures:=GetJSON(InputStream);finally InputStream.Free;end;
    Cases:=TJSONObject(Fixtures).Arrays['cases'];
    for I:=0 to Cases.Count-1 do begin
      J:=Cases.Objects[I].Arrays['matrix'].Count;Image:=MakeImage((J+8)*5,(J+8)*5);PaintCode(Image,I,20,20,5);
      DecodeAndCheck(Image,Cases.Objects[I].Get('text',''),'synthetic '+Cases.Objects[I].Get('id',''));
    end;
    Expected:=Cases.Objects[1].Get('text','');
    for I:=1 to 3 do begin Image:=MakeImage(400,400);PaintCode(Image,1,30,30,6,I);DecodeAndCheck(Image,Expected,'rotation '+IntToStr(I*90));end;
    Image:=MakeImage(400,400);PaintCode(Image,1,30,30,6,0,True);DecodeAndCheck(Image,Expected,'mirrored QR');
    Image:=MakeImage(400,400);PaintCode(Image,1,30,30,6,0,False,True);DecodeAndCheck(Image,Expected,'inverted QR');
    Image:=MakeImage(800,400,20,True);PaintCode(Image,0,30,30,5);PaintCode(Image,1,420,30,5);
    Check(DecodeQRCodeBGRA(FirstPixel(Image),Image.W,Image.H,VisualStride(Image),Results,Error)and(Length(Results)=2),'negative-stride padded BGRA decodes two independent codes');
    Check((FindText(Results,Cases.Objects[0].Get('text',''))>=0)and(FindText(Results,Expected)>=0),'multiple results preserve both ASCII and Chinese payloads');
    for I:=0 to High(Results)do begin
      Check((Results[I].Bounds.Top>=25)and(Results[I].Bounds.Top<=35)and(Results[I].Bounds.Bottom<=350),'result rectangle maps to original image coordinates');
      for J:=0 to 3 do Check(PtInRect(Results[I].Bounds,Results[I].Corners[J]),'all detected corners lie inside the reported rectangle');
    end;
    Image:=MakeImage(800,400);PaintCode(Image,0,30,30,5);PaintCode(Image,0,430,30,5);
    Check(DecodeQRCodeBGRA(FirstPixel(Image),Image.W,Image.H,VisualStride(Image),Results,Error)and(Length(Results)=2)and(Results[0].Text=Results[1].Text),'identical codes at different positions are not discarded as duplicates');
    Image:=MakeImage(320,240);Check(DecodeQRCodeBGRA(FirstPixel(Image),Image.W,Image.H,Image.Stride,Results,Error)and(Length(Results)=0)and(Error=''),'a blank image returns an empty successful result');
    for I:=0 to High(Image.Bytes)do Image.Bytes[I]:=Byte((I*37+I div 13)and 255);
    Check(DecodeQRCodeBGRA(FirstPixel(Image),Image.W,Image.H,Image.Stride,Results,Error)and(Length(Results)=0),'unrelated noise never becomes invented QR text');
    Check(not DecodeQRCodeBGRA(nil,32,32,128,Results,Error)and(Error<>'')and(Length(Results)=0),'nil pixel input is rejected before reading memory');
    Check(not DecodeQRCodeBGRA(Pointer(1),20000,20000,80000,Results,Error)and(Error<>''),'oversized dimensions are rejected before allocations or pointer access');
    Check(not DecodeQRCodeBGRA(Pointer(1),10,10,39,Results,Error),'a short stride cannot read beyond its rows');
    Check(not DecodeQRCodeBGRA(Pointer(1),10,10,MaxInt,Results,Error),'overflow-sized buffer spans are rejected');
    Check(not DecodeQRCodeBGRA(Pointer(1),-1,10,40,Results,Error),'negative dimensions are rejected');
    Check(not DecodeQRCode(nil,Results,Error)and(Error<>''),'nil Bitmap input has a clear failure');
    Image:=MakeImage(320,320);PaintCode(Image,1,25,25,6);B:=TBitmap.Create;PaintBitmap(Image,B);
    BeforeGDI:=GetGuiResources(GetCurrentProcess,0);
    for I:=1 to 4 do Check(DecodeQRCode(B,Results,Error)and(FindText(Results,Expected)>=0),'native Bitmap entry reads the same synthetic code');
    Check(Integer(GetGuiResources(GetCurrentProcess,0))<=BeforeGDI+1,'repeated Bitmap decoding releases its temporary image resources');
    B.Free;B:=nil;
    for I:=0 to High(Workers)do begin Workers[I]:=TWorker.Create(True);Workers[I].FreeOnTerminate:=False;Workers[I].Image:=Image;Workers[I].Expected:=Expected;Workers[I].Start;end;
    for I:=0 to High(Workers)do begin Workers[I].WaitFor;Check(Workers[I].Failure='','concurrent worker '+IntToStr(I)+' has an independent decoder and immutable input');Workers[I].Free;end;
    WriteLn('PASS ',Checks,' offline native QR decoding checks');
  except on E:Exception do begin WriteLn('FAIL ',E.Message);DumpExceptionBacktrace(Output);ExitCode:=1;end;end;
  B.Free;Fixtures.Free;
end.
