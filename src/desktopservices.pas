
Unit DesktopServices;
{$mode objfpc}{$H+}

Interface

Uses NativeShare,CursorThemes,WidgetManager;

Type TDesktopServices = Class
  Public Share: TNativeShare;
    Cursors: TCursorManager;
    Clocks: TWidgetManager;
    constructor Create;
    destructor Destroy;
    override;
End;
Function Services: TDesktopServices;
Procedure StopServices;

Implementation

Var Instance: TDesktopServices;
  constructor TDesktopServices.Create;
Begin
  inherited;
  Share := TNativeShare.Create;
  Cursors := TCursorManager.Create;
  Clocks := TWidgetManager.Create;
End;
destructor TDesktopServices.Destroy;
Begin
  Clocks.Free;
  Cursors.Free;
  Share.Free;
  inherited;
End;
Function Services: TDesktopServices;
Begin
  If Instance=Nil Then Instance := TDesktopServices.Create;
  Result := Instance;
End;
Procedure StopServices;
Begin
  Instance.Free;
  Instance := Nil;
End;
finalization StopServices;
End.
