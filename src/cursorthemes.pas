
Unit CursorThemes;
{$mode objfpc}{$H+}{$codepage utf8}

Interface

Uses Classes,SysUtils,Math,Windows,fpjson,jsonparser,FPImage,FPReadPNG,FPWritePNG,V16Storage,ToolsConfig;

Const CursorRoleCount = 17;
  SystemCursorIDs: array[0..16] Of DWORD = (32512,32651,32650,32514,32515,32513,32631,32648,32645,32644,32642,
                                            32643,32646,32516,32649,32671,32672);

Type
  TCursorTheme = Record
    ID: Integer;
    Name: string;
    HotX,HotY: array[0..16] Of Integer;
  End;
  TCursorManager = Class
    Private FThemes: array Of TCursorTheme;
      FBackup: array[0..16] Of HCURSOR;
      FSelected,FScale: Integer;
      FEnabled,FAnimated: Boolean;
      FX,FY: array[0..16] Of Integer;
      Function MakeCursor(Role,Frame:Integer): TMemoryStream;
      Procedure WriteANI(Const Path:String; Role:Integer);
      Procedure MarkDirty(Value:Boolean);
    Public
      constructor Create;
      destructor Destroy;
      override;
      Function Count: Integer;
      Function Theme(Index:Integer): TCursorTheme;
      Function ImagePath(Index,Role:Integer): string;
      Procedure SelectTheme(Index:Integer);
      Procedure Apply;
      Procedure Restore(Disable:Boolean=True);
      Procedure Save;
      Procedure SetHotspot(Role,X,Y:Integer);
      Procedure GetHotspot(Role:Integer;out X,Y:Integer);
      Function PreviewCursor(Role:Integer): HCURSOR;
      property Selected: Integer read FSelected;
      property Scale: Integer read FScale write FScale;
      property Animated: Boolean read FAnimated write FAnimated;
      property Enabled: Boolean read FEnabled;
  End;

Implementation
Function LoadCursorFile(Name:PWideChar): HCURSOR;
stdcall;
external 'user32.dll' name 'LoadCursorFromFileW';
Function ReplaceCursor(C:HCURSOR;ID:DWORD): BOOL;
stdcall;
external 'user32.dll' name 'SetSystemCursor';
Procedure U16(S:TStream;N:Word);
Begin
  S.WriteBuffer(N,2);
End;
Procedure U32(S:TStream;N:DWORD);
Begin
  S.WriteBuffer(N,4);
End;
Procedure Four(S:TStream;Const C:AnsiString);
Begin
  S.WriteBuffer(C[1],4);
End;
constructor TCursorManager.Create;

Var S: TStringList;
  A: TJSONArray;
  O,Q: TJSONObject;
  I,J,X,Y: Integer;
Begin
  inherited;
  FScale := 100;
  FAnimated := True;
  O := LoadState('cursor');
  Try
    If O.Get('dirty',False) Then SystemParametersInfoW($57,0,Nil,0);
    FSelected := O.Get('selected',0);
    FScale := EnsureRange(O.Get('scale',100),75,150);
    FAnimated := O.Get('animated',True);
    FEnabled := O.Get('enabled',False);
    S := TStringList.Create;
    Try
      S.LoadFromFile(ToolsRoot+'\assets\cursors\manifest.json');
      A := TJSONArray(GetJSON(S.Text));
    Finally
      S.Free;
End;
Try
  SetLength(FThemes,A.Count);
  For I:=0 To A.Count-1 Do
    Begin
      Q := A.Objects[I];
      FThemes[I].ID := Q.Get('id',I);
      FThemes[I].Name := Q.Get('name','');
      For J:=0 To 16 Do
        Begin
          FThemes[I].HotX[J] := Q.Arrays['roles'].Objects[J].Arrays['hotspot'].Integers[0];
          FThemes[I].HotY[J] := Q.Arrays['roles'].Objects[J].Arrays['hotspot'].Integers[1];
        End;
    End;
Finally
  A.Free;
End;
FSelected := EnsureRange(FSelected,0,High(FThemes));
For J:=0 To 16 Do
  Begin
    FX[J] := EnsureRange(O.Get('hotx'+IntToStr(J),FThemes[FSelected].HotX[J]),0,39);
    FY[J] := EnsureRange(O.Get('hoty'+IntToStr(J),FThemes[FSelected].HotY[J]),0,39);
    FBackup[J] := HCURSOR(CopyImage(LoadCursorW(0,MAKEINTRESOURCEW(SystemCursorIDs[J])),IMAGE_CURSOR,0,0,0));
  End;
Finally
  O.Free;
End;
If FEnabled Then Apply;
End;
destructor TCursorManager.Destroy;

Var I: Integer;
Begin
  Restore(False);
  For I:=0 To 16 Do
    If FBackup[I]<>0 Then DestroyCursor(FBackup[I]);
  inherited;
End;
Function TCursorManager.Count: Integer;
Begin
  Result := Length(FThemes);
End;
Function TCursorManager.Theme(Index:Integer): TCursorTheme;
Begin
  Result := FThemes[Index];
End;
Function TCursorManager.ImagePath(Index,Role:Integer): string;
Begin
  Result := Format('%s\assets\cursors\%d\%.2d.png',[ToolsRoot,FThemes[Index].ID,Role]);
End;
Procedure TCursorManager.SelectTheme(Index:Integer);

Var I: Integer;
Begin
  FSelected := EnsureRange(Index,0,High(FThemes));
  For I:=0 To 16 Do
    Begin
      FX[I] := FThemes[FSelected].HotX[I];
      FY[I] := FThemes[FSelected].HotY[I];
    End;
End;
Procedure TCursorManager.GetHotspot(Role:Integer;out X,Y:Integer);
Begin
  X := FX[Role];
  Y := FY[Role];
End;
Function TCursorManager.PreviewCursor(Role:Integer): HCURSOR;

Var Path: string;
  S: TMemoryStream;
Begin
  Path := ExtractFilePath(StatePath('cursor'))+'cursor-preview';
  ForceDirectories(ExtractFileDir(Path));
  If FAnimated And(Role In[2,3])Then
    Begin
      Path := Path+'.ani';
      WriteANI(Path,Role);
    End
  Else
    Begin
      Path := Path+'.cur';
      S := MakeCursor(Role,-1);
      Try
        S.SaveToFile(Path);
      Finally
        S.Free;
    End;
End;
Result := HCURSOR(LoadImageW(0,PWideChar(UTF8Decode(Path)),IMAGE_CURSOR,Round(40*FScale/100),Round(40*FScale/
          100),LR_LOADFROMFILE));
End;
Procedure TCursorManager.SetHotspot(Role,X,Y:Integer);
Begin
  FX[Role] := EnsureRange(X,0,39);
  FY[Role] := EnsureRange(Y,0,39);
End;
Function TCursorManager.MakeCursor(Role,Frame:Integer): TMemoryStream;

Var Src,Dst: TFPMemoryImage;
  PNG: TMemoryStream;
  Writer: TFPWriterPNG;
  W,I,J,SX,SY: Integer;
  C: TFPColor;
  Angle,DX,DY,R: Double;
  B: Byte;
Begin
  W := Round(40*FScale/100);
  Src := TFPMemoryImage.Create(0,0);
  Dst := TFPMemoryImage.Create(W,W);
  PNG := TMemoryStream.Create;
  Try
    Src.LoadFromFile(ImagePath(FSelected,Role));
    For J:=0 To W-1 Do
      For I:=0 To W-1 Do
        Begin
          SX := Min(Src.Width-1,I*Src.Width Div W);
          SY := Min(Src.Height-1,J*Src.Height Div W);
          C := Src.Colors[SX,SY];
          If Frame>=0 Then
            Begin
              DX := I-W*0.5;
              DY := J-W*0.5;
              R := Sqrt(DX*DX+DY*DY);
              Angle := ArcTan2(DY,DX)-Frame*Pi/4;
              While Angle<0 Do
                Angle := Angle+2*Pi;
              If (R>W*0.31)And(R<W*0.40)And(Angle<1.4*Pi)Then
                Begin
                  C.Red := $3939;
                  C.Green := $7575;
                  C.Blue := $e9e9;
                  C.Alpha := Round(65535*(1-Angle/(2*Pi)));
                End;
            End;
          Dst.Colors[I,J] := C;
        End;
    Writer := TFPWriterPNG.Create;
    Try
      Writer.UseAlpha := True;
      Dst.SaveToStream(PNG,Writer);
    Finally
      Writer.Free;
End;
Result := TMemoryStream.Create;
U16(Result,0);
U16(Result,2);
U16(Result,1);
B := W;
Result.WriteBuffer(B,1);
Result.WriteBuffer(B,1);
U16(Result,0);
U16(Result,Min(W-1,Round(FX[Role]*W/40)));
U16(Result,Min(W-1,Round(FY[Role]*W/40)));
U32(Result,PNG.Size);
U32(Result,22);
PNG.Position := 0;
Result.CopyFrom(PNG,PNG.Size);
Result.Position := 0;
Finally
  Src.Free;
  Dst.Free;
  PNG.Free;
End;
End;
Procedure TCursorManager.WriteANI(Const Path:String;Role:Integer);

Var S,F: TMemoryStream;
  I: Integer;
Begin
  S := TMemoryStream.Create;
  Try
    Four(S,'RIFF');
    U32(S,0);
    Four(S,'ACON');
    Four(S,'anih');
    U32(S,36);
    U32(S,36);
    U32(S,8);
    U32(S,8);
    U32(S,0);
    U32(S,0);
    U32(S,0);
    U32(S,0);
    U32(S,5);
    U32(S,1);
    Four(S,'LIST');
    U32(S,0);
    Four(S,'fram');
    For I:=0 To 7 Do
      Begin
        F := MakeCursor(Role,I);
        Try
          Four(S,'icon');
          U32(S,F.Size);
          S.CopyFrom(F,F.Size);
          If Odd(F.Size)Then S.WriteByte(0);
        Finally
          F.Free;
      End;
End;
S.Position := 4;
U32(S,S.Size-8);
S.Position := 60;
U32(S,S.Size-64);
S.SaveToFile(Path);
Finally
  S.Free;
End;
End;
Procedure TCursorManager.MarkDirty(Value:Boolean);

Var O: TJSONObject;
Begin
  O := LoadState('cursor');
  Try
    O.Booleans['dirty'] := Value;
    SaveState('cursor',O);
  Finally
    O.Free;
End;
End;
Procedure TCursorManager.Apply;

Var I: Integer;
  Path: string;
  S: TMemoryStream;
  C: array[0..16] Of HCURSOR;
Begin
  FillChar(C,SizeOf(C),0);
  ForceDirectories(ExtractFilePath(StatePath('cursor'))+'cursors');
  Try
    For I:=0 To 16 Do
      Begin
        Path := ExtractFilePath(StatePath('cursor'))+'cursors\'+IntToStr(I);
        If FAnimated And(I In[2,3])Then
          Begin
            Path := Path+'.ani';
            WriteANI(Path,I);
          End
        Else
          Begin
            Path := Path+'.cur';
            S := MakeCursor(I,-1);
            Try
              S.SaveToFile(Path);
            Finally
              S.Free;
          End;
      End;
    C[I] := HCURSOR(LoadImageW(0,PWideChar(UTF8Decode(Path)),IMAGE_CURSOR,Round(40*FScale/100),Round(40*FScale
            /100),LR_LOADFROMFILE));
    If C[I]=0 Then raise Exception.CreateFmt('无法加载光标状态 %d',[I]);
End;
MarkDirty(True);
For I:=0 To 16 Do
  Begin
    If Not ReplaceCursor(C[I],SystemCursorIDs[I])Then
      Begin
        Restore(False);
        raise Exception.CreateFmt('系统不支持替换光标状态 %d',[I]);
      End;
    C[I] := 0;
  End;
FEnabled := True;
Save;
MarkDirty(True);
Finally
  For I:=0 To 16 Do
    If C[I]<>0 Then DestroyCursor(C[I]);
End;
End;
Procedure TCursorManager.Restore(Disable:Boolean);

Var I: Integer;
  C: HCURSOR;
Begin
  For I:=0 To 16 Do
    If FBackup[I]<>0 Then
      Begin
        C := HCURSOR(CopyImage(FBackup[I],IMAGE_CURSOR,0,0,0));
        If C<>0 Then ReplaceCursor(C,SystemCursorIDs[I]);
      End;
  If Disable Then
    Begin
      FEnabled := False;
      Save;
    End;
  MarkDirty(False);
End;
Procedure TCursorManager.Save;

Var O: TJSONObject;
  I: Integer;
Begin
  O := TJSONObject.Create;
  Try
    O.Add('selected',FSelected);
    O.Add('scale',FScale);
    O.Add('animated',FAnimated);
    O.Add('enabled',FEnabled);
    O.Add('dirty',FEnabled);
    For I:=0 To 16 Do
      Begin
        O.Add('hotx'+IntToStr(I),FX[I]);
        O.Add('hoty'+IntToStr(I),FY[I]);
      End;
    SaveState('cursor',O);
  Finally
    O.Free;
End;
End;
End.
