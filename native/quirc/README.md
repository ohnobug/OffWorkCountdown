# Offline QR decoder

This component builds the small [quirc](https://github.com/dlbeer/quirc) QR recognition/decoding library into the Windows x64 `QRCodeNative.dll` used by `src/qrdecoder.pas`.

The unmodified upstream files are pinned to commit [`f2e4271ae43a15d9263704e07bc86cba5697d74d`](https://github.com/dlbeer/quirc/tree/f2e4271ae43a15d9263704e07bc86cba5697d74d). `upstream.json` records every source file's SHA256. The build verifies those hashes before compiling. Upstream's ISC copyright and permission notice is retained in `upstream/LICENSE` and in all original source headers. The small ABI guard and build files are part of OffWorkCountdown under its MIT license.

## Rebuild and package

Install the Visual Studio 2022 C/C++ Build Tools and CMake, then run from the project root:

```powershell
./tools/build-qr-decoder.ps1
```

The C11 build uses `/MT` (static CRT), `/O2` and `QUIRC_MAX_REGIONS=65534` for photographic/screenshot backgrounds. No camera, SDL, OpenCV, PNG/JPEG library or Python is linked. The tested DLL is **140,288 bytes**; `dumpbin /DEPENDENTS` reports only `KERNEL32.dll`.

The script writes `runtime/qr/QRCodeNative.dll`, `quirc-LICENSE.txt` and `quirc-build.json`, and copies the DLL beside the development executable in `bin`. The generated build metadata records the actual DLL hash and size. Build timestamps can change the DLL hash across rebuilds; source hashes remain fixed.

**Every portable package, including packages without OCR/Python, must include this DLL and its ISC notice.** Either put the DLL beside the application EXE, or copy the entire `runtime/qr` directory below the EXE's directory. The loader checks only those absolute installation paths, with system-only dependency search. It never searches the current working directory or `PATH`. A missing or incompatible DLL gives a clear error and does not prevent the rest of the application from starting.

## Pascal API and ownership

```pascal
function DecodeQRCode(Image:Graphics.TBitmap;
  out Results:TQRCodeResults;out Error:string):Boolean;
function DecodeQRCodeBGRA(Pixels:Pointer;Width,Height,Stride:Integer;
  out Results:TQRCodeResults;out Error:string):Boolean;
```

Each result has UTF8 `Text`, an original-image `Bounds` rectangle and four original-image `Corners`. Results are ordered visually, and identical payloads at different positions remain separate. `True` with an empty array means no readable QR code; `False` clears results and describes an input, memory, component or internal error.

`TBitmap` is a synchronous convenience entry and must be accessed on its owning UI thread. For responsive UI, first take an immutable BGRA snapshot on that thread, then call the BGRA entry from a worker. Its pointer denotes the visual top-left pixel; signed stride allows top-down or bottom-up rows and row padding. The alpha byte is ignored because GDI screenshots can contain zero alpha with valid RGB. The caller must keep the full buffer alive and immutable until decoding returns. Do not access a live LCL bitmap from a worker. Join the worker before freeing its snapshot or dialog.

Each invocation owns and frees a separate quirc context. Only the immutable DLL function table is cached for process lifetime. Dimensions are limited to 16,384 on either axis and 32 Mi pixels (enough for 7680×4320); BGRA buffer spans are capped at 256 MiB and stride/dimension multiplication is checked before pointer access or native allocation. Oversized images fail with a crop suggestion. Native recognition calls cannot be preempted mid-call; the UI must not run them on its message thread.

Chinese/default UTF8 and ECI UTF8, GB18030/GBK, UTF16BE, Shift-JIS and common legacy text encodings are converted to UTF8 through Windows. Without ECI the heuristic is valid UTF8, then GB18030, then Latin-1. Unknown/binary payloads are returned as explicit `HEX: ...` text rather than silently truncating NUL bytes. Mirrored codes are retried using quirc's flip support; inverted luminance is tried if normal recognition yields no readable codes. QR text is data: the decoder never opens links, launches processes, reads the desktop or clipboard, or performs network requests.

## Synthetic tests

`tests/fixtures/qr-codes.json` contains checked-in synthetic matrices. Their optional regeneration script uses the QR encoder bundled with npm; neither Node nor Python is required to run the native test executable. Compile `tests/qrdecoder_tests.lpr` with the project's usual LCL paths, copy the DLL beside that test EXE and run it from the project root. The suite covers CJK/emoji and ECI, multi-code coordinates, mirrored/rotated/inverted symbols, signed padded stride, empty/noisy images, bad inputs, concurrent decoding and Bitmap resource ownership. Copy the EXE to a separate directory without the DLL and use `--missing` to test a clear component error, including when the working directory contains a DLL.
