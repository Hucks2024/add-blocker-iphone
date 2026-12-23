"""Compiles the generated rules with WebKit and checks what a page can load.

A local proxy answers every request, so no real site is contacted.
Usage: webkit_test.py <directory with rule lists>
"""
import sys, threading, http.server
from urllib.parse import urlsplit
import gi
gi.require_version("Gtk", "3.0")
gi.require_version("WebKit2", "4.1")
from gi.repository import GLib, Gtk, WebKit2

folder = sys.argv[1]
seen = set()
RESOURCES = {
    "ad": "http://ads.g.doubleclick.net/a.js",
    "ad-root": "http://doubleclick.net/a.js",
    "tracker": "http://www.google-analytics.com/a.js",
    "fb-pixel": "http://www.facebook.com/tr?id=1",
    "easylist-ad": "http://cdn.assoc-amazon.com/a.js",
    "easylist-tracker": "http://x.adobetarget.com/a.js",
    "exception": "http://munchkin.marketo.net/munchkin.js",
    "custom": "http://cdn.custom.test/a.js",
    "lookalike": "http://notdoubleclick.net/a.js",
    "in-path": "http://cdn.test/doubleclick.net/a.js",
    "normal": "http://cdn.test/a.js",
}
BODY = "<!DOCTYPE html>" + "".join(f'<script src="{u}"></script>' for u in RESOURCES.values()) + (
    '<ins class="adsbygoogle" id="slot">x</ins><div id="cookie-notice">x</div>'
    '<div class="adsBot" id="box">x</div><p id="text">x</p>'
    '<script>onload=()=>{document.title=["slot","cookie-notice","box","text"].filter('
    'i=>getComputedStyle(document.getElementById(i)).display=="none").join()+"|done"}</script>')


class Proxy(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        page = urlsplit(self.path).path == "/page"
        seen.add(self.path)
        data = BODY.encode() if page else b""
        self.send_response(200)
        self.send_header("Content-Type", "text/html" if page else "text/javascript")
        self.send_header("Content-Length", str(len(data)))
        self.end_headers()
        self.wfile.write(data)

    def log_message(self, *args):
        pass


server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Proxy)
threading.Thread(target=server.serve_forever, daemon=True).start()
context = WebKit2.WebContext.new_ephemeral()
context.get_website_data_manager().set_network_proxy_settings(
    WebKit2.NetworkProxyMode.CUSTOM,
    WebKit2.NetworkProxySettings.new(f"http://127.0.0.1:{server.server_port}", None))
store = WebKit2.UserContentFilterStore.new(folder + "/compiled")


def wait(start):
    loop, result = GLib.MainLoop(), []
    start(lambda value: (result.append(value), loop.quit()))
    timer = GLib.timeout_add_seconds(20, loop.quit)
    loop.run()
    if not result:
        sys.exit("FAIL timed out")
    GLib.source_remove(timer)
    return result[0]


def compile_rules(name):
    data = GLib.Bytes.new(open(f"{folder}/{name}.json", "rb").read())
    task = wait(lambda done: store.save(name, data, None, lambda s, r: done(r)))
    return store.save_finish(task)  # raises if WebKit rejects the list


def load(rules, site):
    seen.clear()
    manager = WebKit2.UserContentManager()
    if rules:
        manager.add_filter(rules)
    view = WebKit2.WebView(web_context=context, user_content_manager=manager)
    window = Gtk.OffscreenWindow()
    window.add(view)
    window.show_all()

    def start(done):
        view.connect("notify::title", lambda v, _: (v.get_title() or "").endswith("|done") and done(v.get_title()))
        view.load_uri(f"http://{site}/page")
    title = wait(start)
    hidden = {x for x in title.split("|")[0].split(",") if x}
    window.destroy()
    return {n for n, u in RESOURCES.items() if u not in seen}, hidden


ADS = {"ad", "ad-root", "tracker", "fb-pixel", "easylist-ad", "easylist-tracker", "exception"}
CASES = [
    ("no rules", None, "news.test", set(), set()),
    ("default", "default", "news.test", ADS, {"slot", "box"}),
    ("EasyList exception for a site", "default", "www.telus.com", ADS - {"exception"}, {"slot", "box"}),
    ("site that opts out of hiding", "default", "discord.com", ADS, {"slot"}),
    ("custom", "custom", "news.test", ADS | {"custom"}, {"slot", "box", "cookie-notice"}),
    ("allowed site", "custom", "allowed.test", set(), set()),
    ("allowed subdomain", "custom", "m.allowed.test", set(), set()),
    ("site ending in allowed name", "custom", "notallowed.test", ADS | {"custom"}, {"slot", "box", "cookie-notice"}),
    ("everything off", "off", "news.test", set(), set()),
]
failed = False
for label, rules, site, blocked, hidden in CASES:
    result = load(compile_rules(rules) if rules else None, site)
    ok = result == (blocked, hidden)
    failed |= not ok
    print("ok  " if ok else "FAIL", label, "blocked:", sorted(result[0]), "hidden:", sorted(result[1]))
sys.exit(failed)
