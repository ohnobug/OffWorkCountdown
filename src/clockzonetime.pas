
Unit ClockZoneTime;
{$mode objfpc}{$H+}

Interface

Uses SysUtils,Windows;
Function ClockLocalTime(Const Zone:String;UTC:TDateTime): TDateTime;

Implementation

Type TDynamicZone = Record
  Bias: LongInt;
  StandardName: array[0..31] Of WideChar;
  StandardDate: TSystemTime;
  StandardBias: LongInt;
  DaylightName: array[0..31] Of WideChar;
  DaylightDate: TSystemTime;
  DaylightBias: LongInt;
  KeyName: array[0..127] Of WideChar;
  Disabled: Byte;
End;
Function EnumZone(Index:DWORD;out Z:TDynamicZone): DWORD;
stdcall;
external 'advapi32.dll' name 'EnumDynamicTimeZoneInformation';
Function ConvertZone(Z:Pointer;Const UTC:TSystemTime;out Local:TSystemTime): BOOL;
stdcall;
external 'kernel32.dll' name 'SystemTimeToTzSpecificLocalTimeEx';

Var Cache: array Of TDynamicZone;
  NextIndex: DWORD;
  Complete: Boolean;
Function ClockLocalTime(Const Zone:String;UTC:TDateTime): TDateTime;

Var I: Integer;
  Found: Pointer;
  Z: TDynamicZone;
  S,L: TSystemTime;
Begin
  Found := Nil;
  DateTimeToSystemTime(UTC,S);
  If Zone<>''Then
    Begin
      For I:=0 To High(Cache) Do
        If UTF8Encode(WideString(PWideChar(@Cache[I].KeyName[0])))=Zone Then
          Begin
            Found := @Cache[I];
            Break;
          End;
      While (Found=Nil)And Not Complete Do
        Begin
          Complete := EnumZone(NextIndex,Z)<>ERROR_SUCCESS;
          Inc(NextIndex);
          If Not Complete Then
            Begin
              I := Length(Cache);
              SetLength(Cache,I+1);
              Cache[I] := Z;
              If UTF8Encode(WideString(PWideChar(@Z.KeyName[0])))=Zone Then Found := @Cache[I];
            End;
        End;
      If Found=Nil Then raise Exception.Create('Unknown Windows time zone: '+Zone);
    End;
  // Cache the Windows rule record, never the UTC offset: this preserves DST,
  // historical-year rules and subsecond precision on every frame.
  If Not ConvertZone(Found,S,L)Then RaiseLastOSError;
  Result := SystemTimeToDateTime(L);
End;
End.
