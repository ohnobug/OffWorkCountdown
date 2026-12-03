program NativeH264Tests;
{$mode objfpc}{$H+}
uses Classes,SysUtils,Windows,NativeH264,WinMediaFoundation;
type TReceiver=class
  F:TFileStream;Count:Integer;
  procedure Packet(const Data:RawByteString;Time100NS:Int64);
end;
procedure TReceiver.Packet(const Data:RawByteString;Time100NS:Int64);
begin F.WriteBuffer(Data[1],Length(Data));Inc(Count);end;
var E:TNativeH264Encoder;R:TReceiver;RGB,YUV:array of Byte;I,J:Integer;
begin
  try
    ForceDirectories('lib\tests');MFThreadStartup;R:=TReceiver.Create;
    try
      R.F:=TFileStream.Create('lib\tests\native.h264',fmCreate);SetLength(RGB,320*180*4);SetLength(YUV,320*180*3 div 2);
      E:=TNativeH264Encoder.Create(320,180,15,1000000,@R.Packet);
      try
        if E.Header<>''then R.F.WriteBuffer(E.Header[1],Length(E.Header));
        for I:=0 to 59 do begin for J:=0 to High(RGB)do RGB[J]:=Byte((I*3+J)mod 255);BGRAtoNV12(@RGB[0],@YUV[0],320,180);E.EncodeNV12(@YUV[0],Length(YUV),Int64(I)*10000000 div 15);end;
        if R.Count<55 then raise Exception.Create('Encoder did not produce enough frames');WriteLn('PASS Windows H264: ',R.Count,' frames');
      finally E.Free;end;
    finally R.F.Free;R.Free;MFThreadShutdown;end;
  except on X:Exception do begin WriteLn(X.Message);Halt(1);end;end;
end.
