// ==UserScript==
// @name         Blur Ads
// @description  Blurs sponsored posts on Facebook, Instagram and LinkedIn. Tap one to show it.
// @version      1.7
// @match        https://*.facebook.com/*
// @match        https://*.instagram.com/*
// @match        https://*.linkedin.com/*
// @run-at       document-end
// @inject-into  content
// @grant        none
// ==/UserScript==

(function () {
  "use strict";

  // How each site marks up one post in the feed. If a site is redesigned, update this.
  const POSTS = {
    "facebook.com": '[role="article"], [data-pagelet^="FeedUnit"], [aria-posinset], [data-tracking-duration-id]',
    "instagram.com": "article",
    "linkedin.com": '[data-urn], [data-id^="urn:li:"], .feed-shared-update-v2, .feed-item, [role="listitem"], article',
  };
  const site = Object.keys(POSTS).find((s) => location.hostname === s || location.hostname.endsWith("." + s));
  if (!site) return;
  const posts = POSTS[site];

  // The Feeds app sets these. In Safari, ads are blurred.
  const options = { remove: false, showStatus: true, networkOnly: false, ...globalThis.blurAdsOptions };

  // Stories and reels fill the screen, so removing one would leave a blank page.
  const fullScreen = () => /^\/(stories|reels?)\b/.test(location.pathname);
  // These LinkedIn pages use the same words for things that aren't posts. Everything else is
  // treated as the feed, because its address varies.
  const active = () => site !== "linkedin.com" ||
    !/\/(jobs|messaging|mynetwork|notifications|in|company|school|search|settings|mypreferences|login|checkpoint)(\/|$)/.test(location.pathname);

  // The label must be the whole text of an element, so a post that only mentions
  // "sponsored" isn't blurred.
  const LABEL = new RegExp(
    "^(sponsored|promoted|paid partnership|ad|advertisement" +
      "|gesponsert|anzeige|sponsorisé|commandité|publicité|publicidad|patrocinado|promocionado|promovido" +
      "|sponsorizzato|post sponsorizzato|gesponsord|gepromoot|sponsrad|sponset|sponsoreret|sponsorowane)" +
      "(\\s*[·•].*|\\s+by\\s.*)?$",
    "i"
  );
  const AD_MARK = 'a[href*="/ads/about"], a[href*="facebook.com/ads/"], [data-sponsored-tracking-url], ' +
    '[data-is-sponsored], [componentkey*="urn:li:sponsored"]';

  // Two layers: the post's contents are blurred, and a frosted cover goes over all of it.
  const CSS = `
    [data-ad-blur="removed"] { display: none !important; }
    [data-ad-blur="on"] {
      position: relative !important; isolation: isolate !important;
      overflow: hidden !important; cursor: pointer;
    }
    [data-ad-blur="on"] > * { pointer-events: none !important; }
    [data-ad-blur="on"] [data-ad-blur-part] { filter: blur(30px) !important; }
    [data-ad-blur="on"]::before {
      content: "" !important; display: block !important; position: absolute !important;
      inset: 0 !important; width: auto !important; height: auto !important; margin: 0 !important;
      z-index: 2147483646 !important; opacity: 1 !important;
      background: rgba(235, 235, 235, 0.4) !important;
      -webkit-backdrop-filter: blur(40px) !important; backdrop-filter: blur(40px) !important;
    }
    [data-ad-blur="on"]::after {
      content: attr(data-ad-blur-label) !important; display: block !important;
      position: absolute !important; z-index: 2147483647 !important;
      inset: 50% auto auto 50% !important; width: auto !important; height: auto !important;
      transform: translate(-50%, -50%) !important; white-space: nowrap;
      padding: 10px 16px; border-radius: 20px; background: #000c; color: #fff;
      font: 600 15px -apple-system, sans-serif; pointer-events: none;
    }`;
  const style = document.createElement("style");
  style.textContent = CSS;
  // Sites may refuse added <style> elements or remove them, so use a style sheet object too.
  try {
    const sheet = new CSSStyleSheet();
    sheet.replaceSync(CSS);
    document.adoptedStyleSheets = [...document.adoptedStyleSheets, sheet];
  } catch { /* The <style> element covers this. */ }

  const clean = (text) => (text || "").replace(/[\u00ad\u200b-\u200f\u2060\ufeff]/g, "").replace(/\s+/g, " ").trim();
  const isLabel = (text) => {
    const value = clean(text);
    return value.length > 1 && value.length < 80 && LABEL.test(value);
  };

  // Ad labels are in a post's header. Anything lower down is a caption or a comment.
  function inHeader(element, post) {
    if (fullScreen()) return true;
    return element.getBoundingClientRect().top - post.getBoundingClientRect().top < 250;
  }

  function isAd(post) {
    if (post.matches(AD_MARK) || post.querySelector(AD_MARK)) return true;
    for (const element of post.querySelectorAll("span, a, p, div, h4, [aria-label], [aria-labelledby]")) {
      // Comments are nested posts on Facebook: their text says nothing about this one.
      if (element.closest(posts) !== post || !inHeader(element, post)) continue;
      if (isLabel(element.getAttribute("aria-label"))) return true;
      const labelledBy = element.getAttribute("aria-labelledby");
      if (labelledBy && isLabel(document.getElementById(labelledBy.split(" ")[0])?.textContent)) return true;
      if (element.textContent.length < 200 && isLabel(element.textContent)) return true;
    }
    return false;
  }

  function hushVideos(post) {
    for (const video of post.querySelectorAll("video")) {
      video.muted = true;
      video.pause();
    }
  }

  // Finds the post around a label without relying on the site's own markup: the first
  // ancestor that is post-sized and sits beside other large blocks in the feed.
  // With "strict", it returns nothing unless it's sure where the post starts and ends.
  function postAround(label, strict = false) {
    let fallback = null;
    for (let node = label; node && node !== document.body; node = node.parentElement) {
      const box = node.getBoundingClientRect();
      if (box.height > innerHeight * 3) break;
      if (box.height < 200 || box.width < innerWidth * 0.5) continue;
      fallback ||= node;
      const neighbours = [...(node.parentElement?.children || [])]
        .filter((other) => other !== node && (other.matches("[data-ad-blur]") || other.querySelector("[data-ad-blur]") ||
          other.getBoundingClientRect().height >= 200 &&
          // Another post has several buttons or links. A picture within this post doesn't.
          other.querySelectorAll('a, button, [role="button"]').length >= 3));
      if (neighbours.length) return node;
    }
    return strict ? null : fallback;
  }

  function findTexts(matches) {
    const found = [];
    const walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
    while (walker.nextNode()) {
      const text = walker.currentNode.nodeValue;
      if (text.length < 80 && matches(text)) found.push(walker.currentNode.parentElement);
    }
    return found;
  }

  // Browsers ignore a blur on "display: contents" wrappers, which LinkedIn appears to use,
  // so this looks inside those for the elements that are really drawn.
  function markParts(parent) {
    for (const child of parent.children) {
      if (getComputedStyle(child).display === "contents") markParts(child);
      else child.dataset.adBlurPart = "";
    }
  }

  // LinkedIn's "networkOnly" option keeps the feed to people and pages you follow, and posts
  // your connections reacted to, commented on or reposted. English only.
  const SUGGESTION = /^(suggested( posts?| for you)?|recommended for you|jobs? recommended for you|add to your feed|people you may know.*|people to follow.*|more suggestions.*|popular course.*|try premium.*)$/i;
  const FOLLOW = /^\+?\s*(follow|connect)$/i;
  const REACTED = /\b(likes?|liked|loves?|loved|celebrates?|celebrated|supports?|supported|finds?|found|commented on|reposted|reacted to|shared|replied to .{1,60} on) this\b/i;
  // Any kind of dot can come before these.
  const THIRD = /(^|[^a-z0-9])3rd\s*\+/i;
  const CONNECTION = /[^\w\s,.'’-]\s*(1st|you)\b/i;

  // The post whose top lines contain this label, if it hasn't been dealt with.
  function headerOwner(label) {
    if (label.closest("[data-ad-blur]")) return null;
    let post = postAround(label, true);
    if (!post) {
      const marked = label.closest(posts);
      const height = marked?.getBoundingClientRect().height;
      if (height >= 200 && height <= innerHeight * 3) post = marked;
    }
    if (!post || post.querySelector("[data-ad-blur]")) return null;
    return label.getBoundingClientRect().top - post.getBoundingClientRect().top <= 150 ? post : null;
  }

  // Only what comes before the label, so the post's own words don't count.
  function textBefore(label, post) {
    const range = document.createRange();
    range.setStart(post, 0);
    range.setEndBefore(label);
    return clean(range.toString());
  }

  function removeStrangers() {
    for (const label of findTexts((text) => SUGGESTION.test(clean(text)))) {
      if (label.closest("[data-ad-blur]")) continue;
      const post = postAround(label, true);
      if (post && inHeader(label, post) && !post.querySelector("[data-ad-blur]")) handle(post, "Suggestion");
    }
    // 3rd+ authors go even if a connection reacted to them. A connection's own post that
    // shares one stays.
    for (const label of findTexts((text) => THIRD.test(clean(text)))) {
      const post = headerOwner(label);
      if (post && !CONNECTION.test(textBefore(label, post))) handle(post, "3rd+ post");
    }
    // A Follow or Connect button at the top means it's from someone you don't follow.
    for (const label of findTexts((text) => FOLLOW.test(clean(text)))) {
      const post = headerOwner(label);
      if (!post) continue;
      const top = textBefore(label, post);
      if (REACTED.test(top) || CONNECTION.test(top)) continue;
      handle(post, "Post from someone you don't follow");
    }
  }

  function handle(post, what = "Advert") {
    post.dataset.adBlurLabel = `${what} blurred. Tap to show.`;
    const remove = options.remove && !fullScreen();
    post.dataset.adBlur = remove ? "removed" : "on";
    if (remove) post.style.setProperty("display", "none", "important");
    else markParts(post);
    hushVideos(post);
    count += 1;
    showStatus();
  }

  // A short message, so it's clear whether the script is running.
  let count = 0;
  const started = Date.now();
  let hideTimer;
  const status = document.createElement("div");
  status.id = "blur-ads-status";
  status.style.cssText = "position:fixed;top:12px;left:50%;transform:translateX(-50%);z-index:2147483647;" +
    "padding:8px 14px;border-radius:18px;background:#0a66c2;color:#fff;white-space:nowrap;" +
    "font:600 14px -apple-system,sans-serif;pointer-events:none";
  function showStatus() {
    if (window !== window.top || !options.showStatus) return;
    // The Feeds app only shows it as a page opens, to confirm the filter is working.
    if (options.showStatus === "start" && Date.now() - started > 10000) return;
    status.textContent = `${options.showStatus === "start" ? "Filter" : "Blur Ads"} is on: ${count} ${options.remove ? "removed" : "blurred"}`;
    document.documentElement.append(status);
    clearTimeout(hideTimer);
    hideTimer = setTimeout(() => status.remove(), 5000);
  }

  function scan() {
    if (!document.body || !active()) return;
    if (!style.isConnected) document.head?.append(style);
    for (const post of document.querySelectorAll('[data-ad-blur="on"]')) {
      markParts(post);
      hushVideos(post);
    }
    for (const post of document.querySelectorAll(posts)) {
      if (post.closest("[data-ad-blur]") || post.querySelector("[data-ad-blur]")) continue;
      if (post.getBoundingClientRect().height <= innerHeight * 3 && isAd(post)) handle(post);
    }
    // Catches ads whose post isn't marked up in a way listed in POSTS.
    for (const label of findTexts(isLabel)) {
      if (label.closest(`[data-ad-blur], [role="article"] [role="article"]`)) continue;
      const post = postAround(label);
      if (post && inHeader(label, post) && !post.querySelector("[data-ad-blur]")) handle(post);
    }
    if (options.networkOnly && site === "linkedin.com") removeStrangers();
  }

  document.addEventListener("click", (event) => {
    const post = event.target.closest?.('[data-ad-blur="on"]');
    if (!post) return;
    event.preventDefault();
    event.stopPropagation();
    post.dataset.adBlur = "shown";
  }, true);

  // Feeds load as you scroll. Scan at most about three times a second.
  let waiting = false;
  new MutationObserver(() => {
    if (waiting) return;
    waiting = true;
    setTimeout(() => { waiting = false; scan(); }, 300);
  }).observe(document, { childList: true, subtree: true, characterData: true });
  // Posts can change size without the page changing, such as when a picture loads.
  setInterval(() => { if (!document.hidden) scan(); }, 1500);
  showStatus();
  scan();
})();
