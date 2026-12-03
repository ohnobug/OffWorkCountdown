/* Real headless-browser UI/HTTP checks; the local test server rejects playback.
   Real decoded media is verified separately by native_webrtc_smoke.py. */
"use strict";
const assert = require("node:assert/strict"), fs = require("node:fs"), path = require("node:path"), http = require("node:http");
const root = path.resolve(__dirname, "..");
const { chromium } = require(path.join(root, "lib/rea-runtime/node_modules/rea-agents/node_modules/playwright-core"));
const token = "abcd".repeat(8), requests = [], errors = [];
let status = 401, browser;
const server = http.createServer((req, res) => {
  const url = new URL(req.url, "http://localhost");
  if (req.method === "POST" && url.pathname === `/${token}/whep`) {
    let body = "";
    req.on("data", chunk => body += chunk);
    req.on("end", () => { requests.push({ method: req.method, url, body, type: req.headers["content-type"] });res.writeHead(status);res.end("fixture refusal"); });
  } else if (req.method === "GET" && url.pathname === `/${token}/`) {
    res.writeHead(200, { "Content-Type": "text/html; charset=utf-8" });res.end(fs.readFileSync(path.join(root, "web/viewer.html")));
  } else if (req.method === "GET" && url.pathname === `/${token}/reader.js`) {
    res.writeHead(200, { "Content-Type": "application/javascript; charset=utf-8" });res.end(fs.readFileSync(path.join(root, "web/reader.js")));
  } else { res.writeHead(404);res.end(); }
});
(async () => {
  await new Promise(resolve => server.listen(0, "127.0.0.1", resolve));
  try {
    browser = await chromium.launch({ headless: true, executablePath: process.env.OWC_TEST_BROWSER || "C:/Program Files/Google/Chrome/Application/chrome.exe" });
    const page = await browser.newPage({ viewport: { width: 960, height: 640 } });
    page.on("pageerror", error => errors.push(error.message));
    await page.goto(`http://127.0.0.1:${server.address().port}/${token}/`);
    await page.waitForFunction(() => document.body.dataset.state === "error");
    assert.match(await page.locator("#status").textContent(), /观看人数上限/);
    assert.equal(await page.locator("#retry").isVisible(), true);
    assert.equal(requests.length, 1);
    await page.waitForTimeout(1200);assert.equal(requests.length, 1);
    assert.equal(requests[0].type, "application/sdp");
    assert.match(requests[0].body, /m=video/);assert.match(requests[0].body, /a=candidate:/);
    assert.doesNotMatch(requests[0].body, /m=audio/);
    assert.equal(requests[0].url.searchParams.get("app"), "live");assert.equal(requests[0].url.searchParams.get("stream"), token);
    console.log("PASS actual Chrome creates complete video-only SDP and shows terminal capacity refusal without automatic retry");
    fs.mkdirSync(path.join(root, "lib/srs-host"), { recursive: true });
    await page.screenshot({ path: path.join(root, "lib/srs-host/browser-viewer-limit.png") });
    status = 503;await page.locator("#retry").click();
    await page.waitForFunction(() => document.body.dataset.state === "retrying");
    const deadline = Date.now() + 12000;
    while (requests.length < 3 && Date.now() < deadline) await page.waitForTimeout(100);
    assert.ok(requests.length >= 3, "temporary service error retries the real HTTP request");
    await page.locator("#fullscreen").click();
    await page.waitForFunction(() => document.fullscreenElement?.id === "video");
    await page.keyboard.press("Escape");
    assert.deepEqual(errors, []);
    console.log("PASS actual browser manual retry, transient reconnect and fullscreen button work without page script errors");
  } finally {
    if (browser) await browser.close();
    await new Promise(resolve => server.close(resolve));
  }
})().catch(error => { console.error(error);process.exitCode = 1; });
