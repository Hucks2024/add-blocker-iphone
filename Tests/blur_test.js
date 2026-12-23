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
      const blurred = await page.locator(`#p${i}[data-ad-blur="on"], #p${i} [data-ad-blur="on"]`).count();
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
  // As used by the Feeds app: ads are removed, and lookalikes are left alone.
  const opened = async (url, html, extra = "") => {
    const page = await browser.newPage({ viewport: { width: 390, height: 844 } });
    await page.route("**/*", (r) => r.fulfill({ contentType: "text/html; charset=utf-8", body: "<!DOCTYPE html><head></head><body><main>" + html + "</main></body>" }));
    await page.goto(url);
    await page.evaluate("globalThis.blurAdsOptions = { remove: true, showStatus: false" + extra + " };" + script);
    await page.waitForTimeout(100);
    return page;
  };
  const ad = `<article id="ad"><span>Sponsored</span><div style="height:300px"></div></article>`;
  const comment = `<article id="post"><b>friend</b><div style="height:400px"></div><span>Ad</span></article>`;
  let page = await opened("https://www.instagram.com/", ad + comment);
  check(!(await page.locator("#ad").isVisible()), "remove mode hides an ad");
  check(await page.locator("#post").isVisible(), "remove mode keeps a post with the comment 'Ad'");
  check((await page.locator("#blur-ads-status").count()) === 0, "remove mode can run without a message");
  page = await opened("https://www.instagram.com/stories/someone/1/", ad);
  check(await page.locator('#ad[data-ad-blur="on"]').isVisible(), "a story ad is blurred, not removed");
  const job = `<ul><li id="ad" style="height:300px"><b>Engineer</b><p>Promoted</p></li></ul>`;
  page = await opened("https://www.linkedin.com/jobs/search/", job);
  check(await page.locator("#ad").isVisible(), "promoted jobs are left alone");
  page = await opened("https://www.linkedin.com/feed/", `<div data-urn="urn:li:activity:1" id="ad"><p>Promoted</p></div>`);
  check(!(await page.locator("#ad").isVisible()), "remove mode hides a LinkedIn ad");
  // LinkedIn's feed, kept to people you know. Laid out like the feed on an iPhone.
  const feedPost = (id, top, follow, body = "Some words", degree = follow ? "2nd" : "1st") => `<div id="${id}"><div><div style="display:contents">
    ${top ? `<div style="height:40px">${top}</div>` : ""}
    <div style="height:70px"><b>Name</b> <span>• ${degree}</span>${follow ? "<button><span>Follow</span></button>" : ""}</div>
    <p>${body}</p><div style="height:260px">picture</div><button>Like</button><button>Comment</button><button>Send</button></div></div></div>`;
  const feed = `<div>` + feedPost("friend", "", false) + feedPost("liked", "<b>Sam</b> likes this", true) +
    feedPost("commented", "<b>Sam</b> commented on this", true) + feedPost("stranger", "", true, "Everyone loves this") +
    feedPost("suggested", "Suggested", true) + feedPost("friend2", "", false, "Follow your dreams <a>Follow</a>") +
    feedPost("third", "", false, "Hello", "3rd+") + feedPost("thirdLiked", "<b>Sam</b> likes this", true, "Hello", "3rd+") +
    feedPost("shared", "", false, "<b>Someone</b> <span>• 3rd+</span>") +
    feedPost("promoted", "Promoted", false) + `</div>`;
  page = await opened("https://www.linkedin.com/feed/", feed, ", networkOnly: true");
  for (const id of ["friend", "liked", "commented", "friend2", "shared"]) check(await page.locator("#" + id).isVisible(), `network only keeps ${id}`);
  for (const id of ["stranger", "suggested", "promoted", "third", "thirdLiked"]) check(!(await page.locator("#" + id).isVisible()), `network only removes ${id}`);
  page = await opened("https://www.linkedin.com/feed/", feed);
  check(await page.locator("#stranger").isVisible(), "strangers stay when the option is off");
  // An address seen on LinkedIn's phone site, rather than /feed/.
  page = await opened("https://www.linkedin.com/mwlite/feed", feed, ", networkOnly: true");
  check(!(await page.locator("#third").isVisible()) && await page.locator("#friend").isVisible(), "works at other feed addresses");
  page = await opened("https://www.linkedin.com/feed/", `<div id="late" style="display:none">` +
    feedPost("friend", "", false) + feedPost("third", "", false, "Hello", "3rd+").replace("• 3rd", "\u2219 3rd") + `</div>`, ", networkOnly: true");
  await page.evaluate(() => { document.getElementById("late").style.display = ""; });
  await page.waitForTimeout(1800);
  check(!(await page.locator("#third").isVisible()) && await page.locator("#friend").isVisible(), "catches posts that change size later");
  const strangers = ["s1", "s2", "s3"].map((id) => feedPost(id, "", true)).join("");
  page = await opened("https://www.linkedin.com/feed/", `<div>${strangers}</div>`, ", networkOnly: true");
  check((await page.locator("#s1:visible, #s2:visible, #s3:visible").count()) === 0, "network only removes a run of strangers");
  await browser.close();
  process.exit(failed ? 1 : 0);
})();
