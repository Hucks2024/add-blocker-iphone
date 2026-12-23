// Runs BlurAds.user.js on made-up feeds. Real sites need a login and change often,
// so this checks the logic, not that it matches today's sites.
// Usage: node Tests/blur_test.js   (needs the playwright package)
const { chromium } = require("playwright");
const fs = require("fs");
const script = fs.readFileSync(__dirname + "/../BlurAds.user.js", "utf8");

const PAGES = {
  "https://www.instagram.com/": [
    ["ad", `<article><header><span>Shop</span><span>Sponsored</span></header><video></video></article>`],
    ["ok", `<article><span>friend</span><p>My run was sponsored by coffee</p></article>`],
  ],
  "https://www.facebook.com/": [
    ["ad", `<div role="article"><a href="https://www.facebook.com/ads/about/?x=1">x</a></div>`],
    ["ad", `<div role="article"><span aria-labelledby="lbl"></span></div><span id="lbl" hidden>Spon\u200bsored</span>`],
    ["ad", `<div role="article"><a><span>S</span><span>pon</span><span>sored</span></a></div>`],
    ["ok", `<div role="article"><p>Hello</p><div role="article"><span>Sponsored</span></div></div>`],
  ],
  "https://www.linkedin.com/feed/": [
    ["ad", `<div data-urn="urn:li:activity:1"><div style="display:contents"><div class="drawn"><b>Example Ltd</b><span>Promoted</span></div></div></div>`],
    ["ad", `<div data-urn="urn:li:activity:2"><span>Promoted by Example Ltd</span></div>`],
    // Unfamiliar markup, laid out like the ad in the LinkedIn feed on an iPhone.
    ["ad", `<div><div><div class="x1"><b>Example Ltd</b><p>62,412 followers</p><p><span>Promoted</span></p></div><div style="height:500px">picture</div><div>Like</div></div></div>`],
    ["ok", `<div><div><div class="x1"><b>Friend</b><p>4h</p></div><div style="height:500px">Promoted to manager today</div></div></div>`],
    ["ok", `<div data-urn="urn:li:activity:3"><p>I got promoted!</p><span>3 comments</span></div>`],
  ],
};

(async () => {
  const browser = await chromium.launch();
  let failed = false;
  const check = (ok, name) => { console.log(ok ? "ok  " : "FAIL", name); failed ||= !ok; };
  for (const [url, posts] of Object.entries(PAGES)) {
    const page = await browser.newPage({ viewport: { width: 390, height: 844 } });
    const wrap = ([kind, html], i) => `<section data-kind="${kind}" id="p${i}">${html}</section>`;
    await page.route("**/*", (r) => r.fulfill({ contentType: "text/html; charset=utf-8", body: "<!DOCTYPE html><head></head><body><main></main></body>" }));
    await page.goto(url);
    await page.evaluate(script);
    check(await page.locator("#blur-ads-status").isVisible(), `${url} says it is running`);
    // Added afterwards, as when scrolling.
    await page.evaluate((html) => { document.querySelector("main").innerHTML = html; }, posts.map(wrap).join(""));
    await page.waitForTimeout(500);
    for (const [i, [kind]] of posts.entries()) {
      const blurred = await page.locator(`#p${i} [data-ad-blur="on"]`).count();
      check((blurred > 0) === (kind === "ad") || (url.includes("facebook") && i === 3 && blurred === 1), `${url} post ${i} (${kind})`);
    }
    const first = page.locator('[data-ad-blur="on"]').first();
    check(await first.evaluate((e) => {
      const cover = getComputedStyle(e, "::before");
      return cover.backdropFilter.includes("blur") && parseFloat(cover.height) >= e.clientHeight - 1;
    }), `${url} looks blurred`);
    if (url.includes("linkedin")) {
      check((await page.locator(".drawn").evaluate((e) => getComputedStyle(e).filter)).includes("blur"), `${url} blurs inside wrappers`);
    }
    await first.evaluate((e) => e.click());
    check((await page.locator('#p0 [data-ad-blur="shown"]').count()) === 1, `${url} tap shows it`);
    await page.close();
  }
  await browser.close();
  process.exit(failed ? 1 : 0);
})();
