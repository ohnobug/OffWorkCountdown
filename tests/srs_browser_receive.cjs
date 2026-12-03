/* Decode the synthetic SRS stream in a real headless browser. The parent
   native_webrtc_smoke.py verifies captureSource before providing this URL. */
"use strict";
const assert = require("node:assert/strict"), fs = require("node:fs"), path = require("node:path");
const root = path.resolve(__dirname, "..");
const { chromium } = require(path.join(root, "lib/rea-runtime/node_modules/rea-agents/node_modules/playwright-core"));
(async () => {
  const url = process.argv[2];
  assert.match(url || "", /^http:\/\/127\.0\.0\.1:\d+\/[a-f0-9]{32}\/$/i);
  const browser = await chromium.launch({ headless: true, executablePath: process.env.OWC_TEST_BROWSER || "C:/Program Files/Google/Chrome/Application/chrome.exe" });
  try {
    const page = await browser.newPage({ viewport: { width: 960, height: 640 } });
    const scriptErrors = [];
    page.on("pageerror", error => scriptErrors.push(error.message));
    await page.goto(url);
    await page.waitForFunction(() => document.body.dataset.state === "playing", null, { timeout: 25000 });
    const pixels = await page.evaluate(async () => {
      const video = document.getElementById("video"), canvas = document.createElement("canvas");
      canvas.width = video.videoWidth;canvas.height = video.videoHeight;
      const context = canvas.getContext("2d", { willReadFrequently: true }), means = [];
      for (let i = 0; i < 8; i++) {
        context.drawImage(video, 0, 0);
        const data = context.getImageData(4, 4, 16, 16).data;
        let total = 0;for (let p = 0; p < data.length; p += 4) total += (data[p] + data[p + 1] + data[p + 2]) / 3;
        means.push(total / 256);
        await new Promise(resolve => setTimeout(resolve, 160));
      }
      return { width: video.videoWidth, height: video.videoHeight, means };
    });
    const expectedWidth = Math.ceil(Number(process.env.OWC_TEST_WIDTH || 320) / 2) * 2;
    const expectedHeight = Math.ceil(Number(process.env.OWC_TEST_HEIGHT || 180) / 2) * 2;
    assert.equal(pixels.width, expectedWidth);assert.equal(pixels.height, expectedHeight);
    assert.ok(Math.max(...pixels.means) - Math.min(...pixels.means) > 2, JSON.stringify(pixels));
    assert.deepEqual(scriptErrors, []);
    fs.mkdirSync(path.join(root, "lib/srs-host"), { recursive: true });
    await page.screenshot({ path: path.join(root, "lib/srs-host/browser-viewer-playing.png") });
    await page.locator("#fullscreen").click();await page.waitForFunction(() => document.fullscreenElement?.id === "video");
    await page.keyboard.press("Escape");
    await page.goto("about:blank"); // pagehide must release the public lease.
    console.log("PASS real Chrome SRS WHEP H264 decoding, changing canvas pixels, fullscreen and pagehide", JSON.stringify(pixels));
  } finally { await browser.close(); }
})().catch(error => { console.error(error);process.exitCode = 1; });
