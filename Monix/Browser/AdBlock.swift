import WebKit

/// Блокування реклами: скрипт для YouTube (чистить відповіді плеєра від рекламних блоків) і список мережевих правил для рекламних доменів.
/// Підхід узято з описів фільтрів uBlock Origin (прибирання adPlacements / adSlots / playerAds із відповідей YouTube); код написано заново.
enum AdBlock {
    static let youtube = #"""
(function(){
  var h = location.hostname;
  if (!/(^|\.)(youtube\.com|youtube-nocookie\.com|youtubekids\.com)$/.test(h)) return;
  if (window.__mxab) return; window.__mxab = true;
  var JP = JSON.parse, JS = JSON.stringify;
  var KEYS = ['adPlacements','adSlots','playerAds'];
  // Прибирає рекламні блоки з відповіді плеєра (саме тому плеєр не отримує реклами для показу).
  function prune(o, d){
    try {
      if (!o || typeof o !== 'object' || d > 4) return o;
      if (Array.isArray(o)) { for (var i = 0; i < o.length; i++) prune(o[i], d + 1); return o; }
      for (var k = 0; k < KEYS.length; k++) if (KEYS[k] in o) delete o[KEYS[k]];
      if (o.playerResponse) prune(o.playerResponse, d + 1);
      var w = o.endpoint && o.endpoint.watchEndpoint && o.endpoint.watchEndpoint.unserializedPrefetchData;
      if (w && w.playerResponse) prune(w.playerResponse, d + 1);
      // Shorts: реклама серед записів.
      if (Array.isArray(o.entries)) o.entries = o.entries.filter(function(e){ var a = e && e.command && e.command.reelWatchEndpoint && e.command.reelWatchEndpoint.adClientParams; return !(a && a.isAd); });
    } catch(e){}
    return o;
  }
  function cleanText(t){
    try { var j = JP(t); prune(j, 0); return JS(j); } catch(e){ return t; }
  }
  var RX = /\/youtubei\/v1\/(player|get_watch|next|playlist|reel\/reel_watch_sequence)|\/resolve_url|\/watch\?|\/playlist\?list=/;

  // 1) Початкові дані сторінки.
  try {
    var ipr;
    Object.defineProperty(window, 'ytInitialPlayerResponse', { configurable: true, get: function(){ return ipr; }, set: function(v){ ipr = prune(v, 0); } });
  } catch(e){}
  // 2) JSON.parse
  JSON.parse = function(){
    var r = JP.apply(this, arguments);
    try { if (r && typeof r === 'object' && (r.adPlacements || r.playerAds || r.adSlots || r.playerResponse || r.entries)) prune(r, 0); } catch(e){}
    return r;
  };
  // 3) fetch
  var F = window.fetch;
  if (F) window.fetch = function(input){
    var p = F.apply(this, arguments);
    var url = ''; try { url = typeof input === 'string' ? input : (input && input.url) || String(input); } catch(e){}
    if (!RX.test(url)) return p;
    return p.then(function(r){
      try {
        if (!r || !r.ok) return r;
        return r.clone().text().then(function(t){
          var nt = cleanText(t);
          return nt === t ? r : new Response(nt, { status: r.status, statusText: r.statusText, headers: r.headers });
        }, function(){ return r; });
      } catch(e){ return r; }
    });
  };
  // 4) XMLHttpRequest
  try {
    var XO = XMLHttpRequest.prototype.open;
    XMLHttpRequest.prototype.open = function(m, u){ try { this.__mxu = String(u); } catch(e){} return XO.apply(this, arguments); };
    ['response', 'responseText'].forEach(function(n){
      var d = Object.getOwnPropertyDescriptor(XMLHttpRequest.prototype, n);
      if (!d || !d.get) return;
      Object.defineProperty(XMLHttpRequest.prototype, n, { configurable: true, enumerable: d.enumerable, get: function(){
        var v = d.get.call(this);
        try {
          if (this.readyState === 4 && this.__mxu && RX.test(this.__mxu)) {
            if (typeof v === 'string') { if (this.__mxc && this.__mxc[0] === v) return this.__mxc[1]; var nv = cleanText(v); this.__mxc = [v, nv]; return nv; }
            if (v && typeof v === 'object') prune(v, 0);
          }
        } catch(e){}
        return v;
      }});
    });
  } catch(e){}
  // 5) Таймер «блокувальники порушують правила» (відкладене обмеження відтворення): виконуємо одразу.
  try {
    var ST = window.setTimeout;
    window.setTimeout = function(fn, d){
      try { if (d === 17000 && typeof fn === 'function' && String(fn).indexOf('[native code]') >= 0) arguments[1] = 17; } catch(e){}
      return ST.apply(this, arguments);
    };
  } catch(e){}
  // 6) Косметика: рекламні блоки на сторінках і повідомлення про блокувальник.
  function css(){
    var s = document.createElement('style');
    s.textContent = 'ytd-ad-slot-renderer,ytd-in-feed-ad-layout-renderer,ytd-banner-promo-renderer,ytd-statement-banner-renderer,ytd-display-ad-renderer,ytd-promoted-sparkles-web-renderer,ytd-promoted-video-renderer,ytd-player-legacy-desktop-watch-ads-renderer,ytd-companion-slot-renderer,ytd-action-companion-ad-renderer,#masthead-ad,#player-ads,.ytp-ad-overlay-container,.ytp-ad-image-overlay,ytd-enforcement-message-view-model,tp-yt-paper-dialog:has(ytd-enforcement-message-view-model),ytm-promoted-sparkles-web-renderer,ytm-companion-ad-renderer{display:none!important;}';
    (document.head || document.documentElement).appendChild(s);
  }
  if (document.documentElement) css(); else document.addEventListener('DOMContentLoaded', css);
  // 7) Якщо реклама все ж показалась: коли зʼявляється кнопка пропуску, натискаємо її (подія довірена слухачам кнопки в WebScript.source).
  setInterval(function(){
    try {
      var p = document.querySelector('.html5-video-player.ad-showing');
      if (!p) return;
      var b = p.querySelector('.ytp-skip-ad-button,.ytp-ad-skip-button,.ytp-ad-skip-button-modern,.ytp-ad-skip-button-container button');
      if (b && b.offsetParent !== null) { var ce = new MouseEvent('click', { bubbles: true, cancelable: true, view: window }); ce.__mxTrust = true; b.dispatchEvent(ce); }
    } catch(e){}
  }, 500);
})();
"""#

    /// Мережеві правила: рекламні й відстежувальні домени (лише сторонні запити).
    static let rules: String = {
        let hosts = ["doubleclick.net", "googlesyndication.com", "googleadservices.com", "adservice.google.com", "adnxs.com", "criteo.com", "criteo.net",
                     "taboola.com", "outbrain.com", "amazon-adsystem.com", "pubmatic.com", "rubiconproject.com", "openx.net", "moatads.com",
                     "adsrvr.org", "adform.net", "smartadserver.com", "casalemedia.com", "advertising.com", "2mdn.net", "teads.tv", "mgid.com",
                     "popads.net", "propellerads.com", "exoclick.com", "juicyads.com", "trafficjunky.net", "adsterra.com", "revcontent.com"]
        var arr: [[String: Any]] = hosts.map { h in
            ["trigger": ["url-filter": "^https?://([a-z0-9-]+\\.)*" + h.replacingOccurrences(of: ".", with: "\\.") + "[:/]", "load-type": ["third-party"]],
             "action": ["type": "block"]]
        }
        for path in ["^https?://([a-z0-9-]+\\.)?youtube\\.com/pagead/", "^https?://([a-z0-9-]+\\.)?youtube\\.com/api/stats/ads", "^https?://([a-z0-9-]+\\.)?youtube\\.com/ptracking"] {
            arr.append(["trigger": ["url-filter": path], "action": ["type": "block"]])
        }
        let d = (try? JSONSerialization.data(withJSONObject: arr)) ?? Data("[]".utf8)
        return String(data: d, encoding: .utf8) ?? "[]"
    }()

    static var list: WKContentRuleList?
    private static var started = false
    static let ready = Notification.Name("MonixAdRulesReady")

    static func prepare() {
        guard !started else { return }
        started = true
        WKContentRuleListStore.default().compileContentRuleList(forIdentifier: "monix-ads", encodedContentRuleList: rules) { l, _ in
            DispatchQueue.main.async {
                list = l
                NotificationCenter.default.post(name: ready, object: nil)
            }
        }
    }

    static func attach(to controller: WKUserContentController) {
        prepare()
        if let l = list { controller.add(l); return }
        var token: NSObjectProtocol?
        token = NotificationCenter.default.addObserver(forName: ready, object: nil, queue: .main) { [weak controller] _ in
            if let l = list { controller?.add(l) }
            if let t = token { NotificationCenter.default.removeObserver(t) }
        }
    }
}
