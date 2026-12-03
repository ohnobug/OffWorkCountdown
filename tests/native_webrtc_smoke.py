"""Exercise native DLL/lighttpd/H264/WebRTC fan-out with two receiving peers."""
import asyncio
import ctypes
import http.client
import json
from pathlib import Path
import socket
import sys
import time
import shutil
import os
import urllib.error
import urllib.request

ROOT = Path(__file__).resolve().parents[1]
WIDTH = int(os.environ.get('OWC_TEST_WIDTH', '320'))
HEIGHT = int(os.environ.get('OWC_TEST_HEIGHT', '180'))
KEEPALIVE_LOOPS = int(os.environ.get('OWC_TEST_KEEPALIVE_LOOPS', '200'))
sys.path.insert(0, str(ROOT / 'lib' / 'webrtc-testdeps'))
from aiortc import RTCPeerConnection, RTCConfiguration, RTCSessionDescription

dll = ctypes.WinDLL(str(ROOT / 'bin' / os.environ.get('OWC_TEST_DLL', 'DesktopLive.dll')))
dll.Live_Start.argtypes = [ctypes.c_wchar_p]
dll.Live_Start.restype = ctypes.c_int
dll.Live_GetInfo.argtypes = [ctypes.c_wchar_p, ctypes.c_uint32]
dll.Live_GetInfo.restype = ctypes.c_uint32
dll.Live_Poll.restype = ctypes.c_int
dll.Live_Stop.restype = None

def info():
    buffer = ctypes.create_unicode_buffer(24000)
    size = dll.Live_GetInfo(buffer, len(buffer))
    assert size <= len(buffer)
    return json.loads(buffer.value)

def post_offer(url, body):
    request = urllib.request.Request(url, data=body.encode(), method='POST',
                                     headers={'Content-Type': 'application/sdp'})
    with urllib.request.urlopen(request, timeout=10) as response:
        assert response.status == 201
        return response.read().decode()

async def viewer(url, peers, reject=False):
    pc = RTCPeerConnection(RTCConfiguration(iceServers=[]))
    peers.append(pc)
    received = asyncio.Event()
    count = [0]
    tasks = []

    @pc.on('track')
    def on_track(track):
        async def consume():
            while count[0] < 3:
                frame = await track.recv()
                assert frame.width == (WIDTH + 1) // 2 * 2 and frame.height == (HEIGHT + 1) // 2 * 2
                count[0] += 1
            received.set()
        tasks.append(asyncio.create_task(consume()))

    pc.addTransceiver('video', direction='recvonly')
    await pc.setLocalDescription(await pc.createOffer())
    try:
        answer = await asyncio.to_thread(post_offer, url, pc.localDescription.sdp)
    except urllib.error.HTTPError as error:
        if reject:
            assert error.code in (400, 403, 503), error.code
            await pc.close()
            return
        raise
    assert not reject, 'Viewer limit was not enforced'
    await pc.setRemoteDescription(RTCSessionDescription(answer, 'answer'))
    await asyncio.wait_for(received.wait(), 15)
    return count[0]

async def main():
    with socket.socket() as sock:
        sock.bind(('127.0.0.1', 0))
        port = sock.getsockname()[1]
    native_root = ROOT / 'lib' / 'tests' / ('便携直播测试📁' if os.environ.get('OWC_TEST_UNICODE') == '1' else 'native-live-no-ffmpeg')
    (native_root / 'runtime' / 'live').mkdir(parents=True, exist_ok=True)
    for name in ('mediamtx.exe', 'lighttpd.exe'):
        shutil.copy2(ROOT / 'runtime' / 'live' / name, native_root / 'runtime' / 'live' / name)
    shutil.copytree(ROOT / 'web', native_root / 'web', dirs_exist_ok=True)
    assert not (native_root / 'runtime' / 'ffmpeg.exe').exists()
    config = {'root': str(native_root), 'session': str(native_root / '会话目录' / ('直播会话-' + str(time.time_ns()))),
              'left': 10, 'top': 10, 'width': WIDTH, 'height': HEIGHT,
              'fps': 8, 'quality': 75, 'port': port, 'maxViewers': 2}
    peers = []
    process_handles = []
    kernel = ctypes.WinDLL('kernel32')
    kernel.OpenProcess.argtypes = [ctypes.c_ulong, ctypes.c_int, ctypes.c_ulong]
    kernel.OpenProcess.restype = ctypes.c_void_p
    kernel.WaitForSingleObject.argtypes = [ctypes.c_void_p, ctypes.c_ulong]
    kernel.CloseHandle.argtypes = [ctypes.c_void_p]
    try:
        assert dll.Live_Start(json.dumps(config)) == 1, info()
        deadline = time.monotonic() + 35
        while dll.Live_Poll() == 1 and time.monotonic() < deadline:
            await asyncio.sleep(.05)
        state = info()
        assert state['state'] == 2, state
        assert len(state['processes']) == 2 and state['encoder'] == 'Windows Media Foundation', state
        process_handles = [kernel.OpenProcess(0x100000, False, pid) for pid in state['processes']]
        assert all(process_handles)
        print('PASS: DLL started lighttpd, media server and Windows H264 thread without FFmpeg', flush=True)
        page_url = next(url for url in state['urls'] if '127.0.0.1' in url)
        with urllib.request.urlopen(page_url, timeout=3) as response:
            assert response.headers.get('Server', '').startswith('lighttpd'), response.headers
            assert b'MediaMTXWebRTCReader' in response.read()
        print('PASS: viewing page is served by lighttpd', flush=True)
        try:
            urllib.request.urlopen(f'http://127.0.0.1:{port}/invalid-token/', timeout=3)
            raise AssertionError('Unknown token path exposed viewer')
        except urllib.error.HTTPError as error:
            assert error.code in (403, 404)
        print('PASS: unknown viewing path rejected', flush=True)
        token_path = urllib.request.urlparse(page_url).path if hasattr(urllib.request, 'urlparse') else __import__('urllib.parse', fromlist=['urlparse']).urlparse(page_url).path
        for attack in ('../../mediamtx.yml', '..\\..\\mediamtx.yml', '%2e%2e%5c%2e%2e%5cmediamtx.yml', 'index.html::$DATA'):
            connection = http.client.HTTPConnection('127.0.0.1', port, timeout=3)
            connection.request('GET', token_path + attack)
            attack_response = connection.getresponse()
            payload = attack_response.read()
            assert attack_response.status in (400, 403, 404), (attack, attack_response.status)
            assert b'authInternalUsers' not in payload
            connection.close()
        print('PASS: static-file whitelist blocks traversal and NTFS stream paths', flush=True)
        counts = await asyncio.gather(viewer(page_url + 'whep', peers), viewer(page_url + 'whep', peers))
        assert all(count >= 3 for count in counts)
        print('PASS: two concurrent WebRTC receivers decoded H264 frames', flush=True)
        deadline = time.monotonic() + 3
        while time.monotonic() < deadline:
            dll.Live_Poll()
            if info()['viewers'] == 2:
                break
            await asyncio.sleep(.1)
        assert info()['viewers'] == 2, info()
        print('PASS: native controller reports two viewers', flush=True)
        for _ in range(KEEPALIVE_LOOPS):
            await asyncio.sleep(.1)
            assert dll.Live_Poll() == 2, info()
        if KEEPALIVE_LOOPS >= 200:
            print('PASS: native RTSP keepalive and RTCP session stayed ready beyond 20 seconds', flush=True)
        await viewer(page_url + 'whep', peers, reject=True)
        print('PASS: configured viewer limit enforced without restarting capture', flush=True)
    finally:
        dll.Live_Stop()
        for handle in process_handles:
            try:
                assert kernel.WaitForSingleObject(handle, 3000) == 0, 'Background process remained alive'
            finally:
                kernel.CloseHandle(handle)
        await asyncio.gather(*(pc.close() for pc in peers))
    assert info()['state'] == 0 and info()['processes'] == []
    with socket.socket() as sock:
        sock.settimeout(.5)
        assert sock.connect_ex(('127.0.0.1', port)) != 0
    print('PASS: DLL stop closes web listener and all child processes', flush=True)

asyncio.run(main())
