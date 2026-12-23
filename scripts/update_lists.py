"""Rebuilds ContentBlocker/easylist.json from EasyList and EasyPrivacy.

    npm pack @eyeo/filterlists && tar xzf eyeo-filterlists-*.tgz
    python3 scripts/update_lists.py package/filterlists

What is left out, and why:
- Domains on cheap endings such as .space: nearly all are throwaway pop-up domains, and
  a smaller list is quicker for the iPhone to load.
- Per-site CNAME trackers, general URL patterns, per-site hiding and popup rules.
"""
import json, os, re, sys

EASYLIST = "8C13E995-8F06-4927-BEA7-6C845FB7EEBF"
EASYPRIVACY = "D72B6F06-52B2-4FED-96A2-1BF59CDD7AEC"
AD_SECTIONS = {"easylist_adservers", "easylist_thirdparty"}
TRACKER_SECTIONS = {
    "easyprivacy_trackingservers", "easyprivacy_trackingservers_general",
    "easyprivacy_trackingservers_thirdparty", "easyprivacy_trackingservers_mining",
    "easyprivacy_trackingservers_notifications", "easyprivacy_trackingservers_international",
    "easyprivacy_thirdparty", "easyprivacy_thirdparty_international"}
THROWAWAY = tuple("." + t for t in (
    "space site website online xyz shop club top fun icu buzz click live life world rest bar "
    "cfd sbs cyou lol pics quest monster bond store tech uno today guru best win bid cam "
    "autos beauty boats hair homes makeup mom motorcycles skin yachts pro in rocks digital qpon").split())
MAX_RULES = 40000

DOMAIN = re.compile(r"(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z][a-z0-9-]*[a-z0-9]")
SELECTOR = re.compile(r"[.#][A-Za-z_][\w-]*|(?:div|a|iframe|ins)?\[(?:id|class|href|src|data-[a-z-]+)[\^*$]?=\"[^\"\\]+\"\]", re.A)


def sections(path):
    name = ""
    for line in open(path, encoding="utf-8"):
        line = line.strip()
        header = re.match(r"! \*\*\* .*/(\w+)\.txt \*\*\*", line)
        if header:
            name = header[1]
        elif line and line[0] not in "![":
            yield name, line


def to_regex(pattern):
    """Converts an Adblock URL pattern such as ||host/path^ to WebKit's regex subset."""
    prefix = ""
    if pattern.startswith("||"):
        prefix, pattern = r"^[a-z]+://([^/:]+\.)?", pattern[2:]
    elif pattern.startswith("|"):
        prefix, pattern = "^", pattern[1:]
    suffix = ""
    if pattern.endswith("|"):
        suffix, pattern = "$", pattern[:-1]
    if "|" in pattern or not pattern.isascii():
        return None
    out = "".join(".*" if c == "*" else "[^a-zA-Z0-9_.%-]" if c == "^"
                  else c if c.isalnum() or c in "/_-:%=&,;~!@#'\" <>" else "\\" + c for c in pattern)
    return prefix + out + suffix


def parents(host):
    parts = host.split(".")
    return {".".join(parts[i:]) for i in range(len(parts) - 1)}


def convert(folder):
    ads, trackers, selectors, unhidden = set(), set(), [], set()
    exceptions, no_hiding, version = [], set(), {}
    for list_id in (EASYLIST, EASYPRIVACY):
        path = os.path.join(folder, list_id)
        version[list_id] = re.search(r"^! Version: (\d+)", open(path, encoding="utf-8").read(3000), re.M)[1]
        for section, line in sections(path):
            if "#@#" in line:
                unhidden.add(line.split("#@#", 1)[1])
            elif line.startswith("##"):
                if section == "easylist_general_hide":
                    selectors.append(line[2:])
            elif re.search(r"#[?$]?#", line):
                continue
            elif line.startswith("@@"):
                exceptions.append(line[2:])
            else:
                match = re.fullmatch(r"\|\|([a-z0-9.-]+)\^(\$third-party)?", line)
                if match and DOMAIN.fullmatch(match[1]) and not match[1].endswith(THROWAWAY):
                    if section in AD_SECTIONS:
                        ads.add(match[1])
                    elif section in TRACKER_SECTIONS:
                        trackers.add(match[1])

    blocked = ads | trackers
    allow = []
    for line in exceptions:
        pattern, _, options = line.partition("$")
        options = options.split(",") if options else []
        host = re.match(r"\|\|([a-z0-9.-]+)", pattern)
        if "generichide" in options or "elemhide" in options:
            if host and pattern == f"||{host[1]}^" and DOMAIN.fullmatch(host[1]):
                no_hiding.add(host[1])
            continue
        # Only third-party loads are ever blocked, so first-party exceptions are redundant.
        if not host or {"popup", "document", "~third-party"} & set(options):
            continue
        # Only exceptions to something in these lists matter.
        if not parents(host[1].rstrip(".")) & blocked:
            continue
        regex = to_regex(pattern)
        if not regex:
            continue
        sites = [o[7:].split("|") for o in options if o.startswith("domain=")]
        sites = sorted({s for s in sites[0] if DOMAIN.fullmatch(s)}) if sites else None
        if sites == []:
            continue
        allow.append({"urlFilter": regex, "sites": sites} if sites else {"urlFilter": regex})

    # A subdomain is already covered when its parent is blocked.
    minimal = lambda names, also=set(): sorted(
        n for n in names if n not in also and not (parents(n) - {n}) & (names | also))
    ads = minimal(ads)
    trackers = minimal(trackers)
    selectors = sorted({s for s in selectors if SELECTOR.fullmatch(s) and s not in unhidden})
    total = len(ads) + len(trackers) + len(allow)
    if not (5000 < len(ads) and 2000 < len(trackers) and 5000 < len(selectors) and total < MAX_RULES):
        sys.exit(f"Unexpected list size: {len(ads)} ads, {len(trackers)} trackers, "
                 f"{len(selectors)} selectors, {len(allow)} exceptions")
    return {
        "source": "Converted and shortened from EasyList and EasyPrivacy by The EasyList authors "
                  "(https://easylist.to/), CC BY-SA 3.0. See LICENSE-EasyList.md.",
        "versions": {"EasyList": version[EASYLIST], "EasyPrivacy": version[EASYPRIVACY]},
        "ads": ads, "trackers": trackers, "selectors": selectors,
        "noHidingSites": sorted(no_hiding), "exceptions": allow}


if __name__ == "__main__":
    result = convert(sys.argv[1])
    output = os.path.join(os.path.dirname(__file__), "..", "ContentBlocker", "easylist.json")
    with open(output, "w") as file:
        json.dump(result, file, indent=0)
        file.write("\n")
    print({k: len(v) for k, v in result.items() if isinstance(v, list)}, result["versions"])
