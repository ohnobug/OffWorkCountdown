program CompositionTests;
{$mode objfpc}{$H+}

uses Windows, SysUtils, CompositionRenderer;

var Wnd: HWND; DC: HDC; Bitmap, Previous: HGDIOBJ; Pixels: Pointer;
  Info: BITMAPINFO; Presenter: TCompositionRenderer; I: Integer;
begin
  Wnd := CreateWindowEx(WS_EX_TOOLWINDOW, 'STATIC', 'Composition test',
    WS_POPUP, 0, 0, 400, 280, 0, 0, HInstance, nil);
  if Wnd = 0 then RaiseLastOSError;
  DC := CreateCompatibleDC(0);
  FillChar(Info, SizeOf(Info), 0);
  Info.bmiHeader.biSize := SizeOf(BITMAPINFOHEADER);
  Info.bmiHeader.biWidth := 400;
  Info.bmiHeader.biHeight := -280;
  Info.bmiHeader.biPlanes := 1;
  Info.bmiHeader.biBitCount := 32;
  Bitmap := CreateDIBSection(DC, Info, DIB_RGB_COLORS, Pixels, 0, 0);
  Previous := SelectObject(DC, Bitmap);
  try
    // Multiple instances exercise the COM ABI and releasing/rebinding HWND
    // targets, which happens on every adjustment/save cycle in the app.
    for I := 1 to 3 do
    begin
      Presenter := TCompositionRenderer.Create(Wnd, 400, 280);
      try
        PatBlt(DC, 0, 0, 400, 280, WHITENESS);
        Presenter.Present(DC);
        PatBlt(DC, 0, 0, 400, 280, BLACKNESS);
        Presenter.Present(DC);
        if Presenter.Frames <> 2 then raise Exception.Create('Frame commit failed');
      finally
        Presenter.Free;
      end;
    end;
    WriteLn('PASS: 3 composition lifecycle checks, 6 committed frames');
  finally
    SelectObject(DC, Previous);
    DeleteObject(Bitmap);
    DeleteDC(DC);
    DestroyWindow(Wnd);
  end;
end.
