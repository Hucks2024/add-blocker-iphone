// ==UserScript==
// @name         Blur Ads
// @description  Blurs sponsored posts on Facebook, Instagram and LinkedIn. Tap one to show it.
// @version      1.0
// @match        https://*.facebook.com/*
// @match        https://*.instagram.com/*
// @match        https://*.linkedin.com/*
// @run-at       document-end
// @grant        none
// @noframes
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

  // The label must be the whole text of an element, so a post that only mentions
  // "sponsored" isn't blurred.
  const LABEL = new RegExp(
    "^(sponsored|promoted|paid partnership|ad|advertisement" +
      "|gesponsert|anzeige|sponsorisé|commandité|publicité|publicidad|patrocinado|promocionado|promovido" +
      "|sponsorizzato|post sponsorizzato|gesponsord|gepromoot|sponsrad|sponset|sponsoreret|sponsorowane)" +
      "(\\s*[·•].*|\\s+by\\s.*)?$",
    "i"
  );
  const AD_LINK = 'a[href*="/ads/about"], a[href*="facebook.com/ads/"]';

  const style = document.createElement("style");
  style.textContent = `
    [data-ad-blur="on"] { position: relative !important; overflow: hidden !important; cursor: pointer; }
    [data-ad-blur="on"] > * { filter: blur(24px) !important; pointer-events: none !important; }
    [data-ad-blur="on"]::after {
      content: "Advert blurred. Tap to show."; position: absolute; z-index: 9999;
      top: 50%; left: 50%; transform: translate(-50%, -50%); white-space: nowrap;
      padding: 10px 16px; border-radius: 20px; background: #000c; color: #fff;
      font: 600 15px -apple-system, sans-serif; pointer-events: none;
    }`;
  document.head.append(style);

  const clean = (text) => (text || "").replace(/[\u00ad\u200b-\u200f\u2060\ufeff]/g, "").replace(/\s+/g, " ").trim();
  const isLabel = (text) => {
    const value = clean(text);
    return value.length > 1 && value.length < 80 && LABEL.test(value);
  };

  function isAd(post) {
    if (post.querySelector(AD_LINK)) return true;
    for (const element of post.querySelectorAll("span, a, p, div, h4, [aria-label], [aria-labelledby]")) {
      // Comments are nested posts on Facebook: their text says nothing about this one.
      if (element.closest(posts) !== post) continue;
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

  function scan() {
    for (const post of document.querySelectorAll(posts)) {
      if (post.dataset.adBlur === "on") hushVideos(post);
      if (post.dataset.adBlur || post.parentElement?.closest("[data-ad-blur]")) continue;
      if (isAd(post)) {
        post.dataset.adBlur = "on";
        hushVideos(post);
      }
    }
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
  }).observe(document.body, { childList: true, subtree: true, characterData: true });
  scan();
})();
