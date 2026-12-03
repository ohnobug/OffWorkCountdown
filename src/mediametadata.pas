unit MediaMetadata;

{$mode objfpc}{$H+}

interface

uses Classes,SysUtils,WinMediaFoundation;

type
  TMediaMetadata=record Path:string;Duration:QWord;Width,Height:Integer;end;
  TMediaMetadataArray=array of TMediaMetadata;
  TMetadataThread=class(TThread)
  protected procedure Execute;override;
  public Items:TMediaMetadataArray;constructor Create;
  end;

implementation

uses FPImage,FPReadPNG,FPReadJPEG,FPReadBMP;

constructor TMetadataThread.Create;
begin inherited Create(True);FreeOnTerminate:=False;end;

procedure TMetadataThread.Execute;
var I:Integer;Started:Boolean;Image:TFPMemoryImage;
begin
  Started:=False;
  try
    try MFThreadStartup;Started:=True;except on Exception do ;end;
    for I:=0 to High(Items)do
    begin
      if Terminated then Exit;
      try
        if SameText(ExtractFileExt(Items[I].Path),'.mp4')then
        begin if Started then MFReadVideoMetadata(Items[I].Path,Items[I].Duration,Items[I].Width,Items[I].Height);end
        else
        begin
          Image:=TFPMemoryImage.Create(0,0);
          try Image.LoadFromFile(Items[I].Path);Items[I].Width:=Image.Width;Items[I].Height:=Image.Height;
          finally Image.Free;end;
        end;
      except on Exception do ;end;
    end;
  finally if Started then MFThreadShutdown;end;
end;
end.
