"""Synthetic Win32 DrawIconEx checks: never creates or changes a tray icon."""
from pathlib import Path
import ctypes as C
from ctypes import wintypes as W
import json
import struct
from PIL import Image, ImageDraw

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'lib/tray-icon-aa'
SIZES=(16,20,24,32,40,48,64,128,256)
u=C.WinDLL('user32',use_last_error=True);g=C.WinDLL('gdi32',use_last_error=True)
u.LoadImageW.argtypes=(W.HINSTANCE,W.LPCWSTR,W.UINT,C.c_int,C.c_int,W.UINT);u.LoadImageW.restype=W.HANDLE
u.DestroyIcon.argtypes=(W.HANDLE,);u.DestroyIcon.restype=W.BOOL
u.DrawIconEx.argtypes=(W.HDC,C.c_int,C.c_int,W.HANDLE,C.c_int,C.c_int,W.UINT,W.HBRUSH,W.UINT);u.DrawIconEx.restype=W.BOOL
g.CreateCompatibleDC.argtypes=(W.HDC,);g.CreateCompatibleDC.restype=W.HDC
g.DeleteDC.argtypes=(W.HDC,);g.DeleteDC.restype=W.BOOL
g.CreateDIBSection.argtypes=(W.HDC,C.c_void_p,W.UINT,C.POINTER(C.c_void_p),W.HANDLE,W.DWORD);g.CreateDIBSection.restype=W.HBITMAP
g.SelectObject.argtypes=(W.HDC,W.HANDLE);g.SelectObject.restype=W.HANDLE
g.DeleteObject.argtypes=(W.HANDLE,);g.DeleteObject.restype=W.BOOL


def directory(path):
    data=path.read_bytes();reserved,kind,count=struct.unpack_from('<HHH',data)
    assert (reserved,kind)==(0,1)
    frames=[]
    for index in range(count):
        w,h,palette,zero,planes,depth,length,offset=struct.unpack_from('<BBBBHHII',data,6+16*index)
        assert zero==0 and offset+length<=len(data)
        payload=data[offset:offset+length]
        frames.append(dict(size=w or 256,height=h or 256,depth=depth,planes=planes,
                           length=length,offset=offset,encoding='PNG'if payload[:8]==b'\x89PNG\r\n\x1a\n'else'DIB'))
    return frames


def render(path,size,background):
    icon=u.LoadImageW(None,str(path),1,size,size,0x10)
    if not icon:raise C.WinError(C.get_last_error())
    side=size+8;dc=g.CreateCompatibleDC(None);bits=C.c_void_p();bitmap=None;previous=None
    # 40-byte BITMAPINFOHEADER, top-down 32-bit BGRA.
    header=C.create_string_buffer(struct.pack('<IiiHHIIiiII',40,side,-side,1,32,0,side*side*4,0,0,0,0))
    try:
        bitmap=g.CreateDIBSection(dc,header,0,C.byref(bits),None,0)
        if not bitmap:raise C.WinError(C.get_last_error())
        previous=g.SelectObject(dc,bitmap)
        bg=bytes((background[2],background[1],background[0],255))*side*side
        C.memmove(bits,bg,len(bg))
        if not u.DrawIconEx(dc,4,4,icon,size,size,0,None,3):raise C.WinError(C.get_last_error())
        data=C.string_at(bits,side*side*4)
        image=Image.frombytes('RGBA',(side,side),data,'raw','BGRA')
        # RGB is already composited onto the opaque synthetic background.
        image.putalpha(255)
        return image
    finally:
        if previous:g.SelectObject(dc,previous)
        if bitmap:g.DeleteObject(bitmap)
        if dc:g.DeleteDC(dc)
        u.DestroyIcon(icon)


def edge_error(path,size,background):
    expected=Image.open(OUT/f'frames/clock-{size}.png').convert('RGBA')
    result=render(path,size,background)
    difference=0;partial=0;corner_ok=True
    for y in range(size):
        for x in range(size):
            r,g,b,a=expected.getpixel((x,y));actual=result.getpixel((x+4,y+4))
            if 0<a<255:partial+=1
            ideal=tuple((c*a+127)//255+(base*(255-a)+127)//255 for c,base in zip((r,g,b),background))
            difference=max(difference,*(abs(actual[i]-min(255,ideal[i]))for i in range(3)))
    for point in ((0,0),(3,3),(size+4,size+4),(size+7,size+7)):
        corner_ok &= result.getpixel(point)[:3]==background
    return difference,partial,corner_ok


if __name__=='__main__':
    frames=directory(ROOT/'assets/clock.ico')
    assert [item['size']for item in frames]==list(SIZES)
    assert all(item['height']==item['size']and item['depth']==32 and item['planes']==1 for item in frames)
    (OUT/'ico-directory.json').write_text(json.dumps(frames,indent=2),encoding='utf8')
    results=[]
    for candidate in (ROOT/'assets/clock.ico',OUT/'frames/clock-premult-debug.ico'):
        worst=0;partial=0
        for size in (16,20,24,32):
            for background in ((255,255,255),(25,35,51)):
                error,edges,corners=edge_error(candidate,size,background)
                worst=max(worst,error);partial+=edges;assert corners
        results.append(dict(candidate=candidate.name,maxChannelError=worst,partialEdgeSamples=partial))
    print(json.dumps(results,indent=2),flush=True)
    assert results[0]['maxChannelError']<=2,'native ICO alpha is not correctly decoded'
    assert results[1]['maxChannelError']>results[0]['maxChannelError'],'negative control must detect double premultiplication'
    sheet=Image.new('RGB',(1070,435),'#f4f7fb');draw=ImageDraw.Draw(sheet)
    draw.text((12,10),'Actual DrawIconEx on white / dark backgrounds: old -> new',fill='#26374b')
    left=12
    comparison=[('old',OUT/'before-clock.ico'),('new',ROOT/'assets/clock.ico')]
    if not comparison[0][1].exists():comparison=comparison[1:]
    for index,size in enumerate((16,20,24,32)):
        draw.text((left,38),f'{size}px (5x nearest zoom)',fill='#26374b')
        for row,background in enumerate(((255,255,255),(25,35,51))):
            for col,(label,icon) in enumerate(comparison):
                image=render(icon,size,background).crop((4,4,4+size,4+size)).resize((size*5,size*5),Image.Resampling.NEAREST)
                # Pairs are vertically stacked within each background row.
                x=left+col*(size*5+12);y=66+row*180
                sheet.paste(image,(x,y));draw.text((x,y+size*5+2),label,fill='#637187')
        left+=size*10+36
    sheet.save(OUT/'tray-icon-comparison.png')
    print('PASS 9 ICO directory frames and native 16/20/24/32px transparency/blending checks')
