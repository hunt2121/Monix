// Monix: перетворення відкритих списків фільтрів (uBlock Origin, EasyList) у правила WebKit (WKContentRuleList) і набір скриптлетів.
// Запускається в застосунку (JavaScriptCore) після завантаження списків; файл оновлюється з репозиторію разом зі скриптами.
// Вхід: JSON-рядок [{name, text}], вихід: JSON-рядок {net, exc, cosmetic, scriptlets, stats}.
(function(g){
  var FLAGS = { cap_html_filtering:false, env_mv3:false, env_firefox:false, env_chromium:false, env_edge:false, env_safari:true, ext_ublock:true, ext_abp:false, cap_user_stylesheet:false, cap_ipaddress:false, cap_html_filtering_ext:false, adguard:false };
  var SL = { 'set':1,'set-constant':1,'json-prune':1,'json-prune-fetch-response':1,'json-prune-xhr-response':1,'trusted-replace-xhr-response':1,
    'trusted-replace-fetch-response':1,'trusted-rpfr':1,'nano-stb':1,'nano-setTimeout-booster':1,'nostif':1,'no-setTimeout-if':1,'setTimeout-defuser':1,
    'aopr':1,'abort-on-property-read':1,'aopw':1,'abort-on-property-write':1,'remove-class':1 };
  var TYPES = { 'script':'script','image':'image','stylesheet':'style-sheet','css':'style-sheet','font':'font','media':'media','xmlhttprequest':'raw','xhr':'raw','object':'raw','other':'raw','ping':'raw','beacon':'raw' };

  function evalCond(c){
    c = c.trim();
    function atom(a){
      a = a.trim(); var neg = false;
      while (a.charAt(0) === '!') { neg = !neg; a = a.slice(1).trim(); }
      if (a.charAt(0) === '(' && a.charAt(a.length - 1) === ')') return neg !== evalCond(a.slice(1, -1));
      var v = FLAGS[a] === true; return neg ? !v : v;
    }
    return c.split('||').some(function(p){ return p.split('&&').every(atom); });
  }
  function preprocess(text){
    var out = [], st = [];
    text.split(/\r?\n/).forEach(function(l){
      if (l.indexOf('!#') === 0) {
        if (l.indexOf('!#if ') === 0) { var v = evalCond(l.slice(5)); st.push({ v: v, taken: v }); }
        else if (l.indexOf('!#else') === 0) { var t = st[st.length - 1]; if (t) { t.v = !t.taken; t.taken = true; } }
        else if (l.indexOf('!#endif') === 0) st.pop();
        return;
      }
      for (var i = 0; i < st.length; i++) if (!st[i].v) return;
      out.push(l);
    });
    return out;
  }
  function splitArgs(s){
    var parts = [], cur = '';
    for (var i = 0; i < s.length; i++) {
      var c = s.charAt(i);
      if (c === '\\' && s.charAt(i + 1) === ',') { cur += ','; i++; }
      else if (c === ',') { parts.push(cur); cur = ''; }
      else cur += c;
    }
    parts.push(cur);
    return parts.map(function(p){
      p = p.trim();
      if (p.length > 1 && ((p.charAt(0) === "'" && p.slice(-1) === "'") || (p.charAt(0) === '"' && p.slice(-1) === '"'))) p = p.slice(1, -1);
      return p;
    });
  }
  function domList(s){ return s ? s.split(',').map(function(d){ return d.trim().toLowerCase(); }).filter(Boolean) : []; }
  function asciiHost(d){ return /^[a-z0-9.\-]+$/.test(d); }
  function esc(s){ return s.replace(/[.+?()\[\]{}|\\^$*]/g, '\\$&'); }

  // Шаблон мережевого фільтра → url-filter (підмножина регулярних виразів WebKit).
  function toRegex(p){
    var pre = '', post = '';
    if (p.indexOf('||') === 0) { pre = '^[^:]+://+([^:/]+\\.)?'; p = p.slice(2); }
    else if (p.charAt(0) === '|') { pre = '^'; p = p.slice(1); }
    if (p.charAt(p.length - 1) === '|') { post = '$'; p = p.slice(0, -1); }
    if (p.indexOf('|') >= 0 || /[^\x20-\x7e]/.test(p)) return null;
    var out = '';
    for (var i = 0; i < p.length; i++) {
      var c = p.charAt(i);
      if (c === '*') out += '.*';
      else if (c === '^') out += '[^a-zA-Z0-9_.%-]';
      else out += esc(c);
    }
    if (!pre && out.indexOf('.*') === 0) out = out.slice(2);
    var r = pre + out + post;
    if (r.length < 4 || r.length > 400 || r === '^' ) return null;
    return r;
  }

  function parseNet(line, st){
    var exception = false;
    if (line.indexOf('@@') === 0) { exception = true; line = line.slice(2); }
    if (line.charAt(0) === '/' && line.slice(-1) === '/') return null;
    var pat = line, opts = '', di = line.lastIndexOf('$');
    if (di > 0 && /^[a-z0-9~_=|.,*\-\/:]+$/i.test(line.slice(di + 1))) { pat = line.slice(0, di); opts = line.slice(di + 1); }
    else if (di > 0 && di < line.length - 1 && /\$[a-z~]/i.test(line.slice(di))) return null;
    var trig = {}, types = [], inc = [], exc = [], third = null, child = false;
    if (opts) {
      var ps = opts.split(',');
      for (var i = 0; i < ps.length; i++) {
        var o = ps[i].trim().toLowerCase(), neg = false;
        if (!o) continue;
        if (o.charAt(0) === '~') { neg = true; o = o.slice(1); }
        if (o === 'third-party' || o === '3p') { third = !neg; }
        else if (o === 'first-party' || o === '1p') { third = neg; }
        else if (o === 'important' || o === 'match-case') { if (o === 'match-case') trig['url-filter-is-case-sensitive'] = true; }
        else if (o === 'all') { }
        else if (o === 'subdocument' || o === 'frame') { if (neg) return null; child = true; types.push('document'); }
        else if (o === 'document' || o === 'doc') { return null; }
        else if (o === 'popup') { if (neg) return null; types.push('popup'); }
        else if (TYPES[o]) { if (neg) return null; types.push(TYPES[o]); }
        else if (o.indexOf('domain=') === 0) {
          var ds = o.slice(7).split('|');
          for (var j = 0; j < ds.length; j++) { var d = ds[j]; if (!d || d.indexOf('/') >= 0 || d.indexOf('*') >= 0) return null; if (d.charAt(0) === '~') exc.push(d.slice(1)); else inc.push(d); }
        } else return null;
      }
    }
    var rx = toRegex(pat); if (!rx) return null;
    trig['url-filter'] = rx;
    if (third === true) trig['load-type'] = ['third-party']; else if (third === false) trig['load-type'] = ['first-party'];
    if (types.length) trig['resource-type'] = types.filter(function(t, i2){ return types.indexOf(t) === i2; });
    if (child) trig['load-context'] = ['child-frame'];
    if (inc.length && exc.length) return null;
    var okd = function(a){ return a.every(asciiHost); };
    if (inc.length) { if (!okd(inc)) return null; trig['if-domain'] = inc.map(function(d){ return '*' + d; }); }
    else if (exc.length) { if (!okd(exc)) return null; trig['unless-domain'] = exc.map(function(d){ return '*' + d; }); }
    return { exception: exception, rule: { trigger: trig, action: { type: exception ? 'ignore-previous-rules' : 'block' } } };
  }

  var BAD_PSEUDO = /:(has-text|-abp-|xpath|matches-|upward|remove|style|watch-attr|min-text|others|nth-ancestor|contains|if|if-not|not-selector)/;
  var SAFE_SEL = /^[#.a-zA-Z0-9_\-\[\]="'~^$*|:,>+ ()\/\\%@!;]+$/;
  function okSelector(s){
    if (!s || s.length > 300 || !SAFE_SEL.test(s) || BAD_PSEUDO.test(s)) return false;
    var m = s.match(/:[a-z-]+/g) || [];
    for (var i = 0; i < m.length; i++) if (m[i] !== ':not' && m[i] !== ':has' && m[i] !== ':first-child' && m[i] !== ':last-child') return false;
    return true;
  }

  g.convert = function(json, limits){
    limits = limits || {};
    var maxNet = limits.net || 130000, maxExc = limits.exc || 15000, maxDomCos = limits.domCos || 80000;
    var lists = JSON.parse(json);
    var net = [], exc = [], genericSel = [], domSel = {}, scriptlets = [], seenNet = {};
    var st = { lines: 0, net: 0, exc: 0, cos: 0, sl: 0, skipped: 0 };
    lists.forEach(function(L){
      preprocess(L.text || '').forEach(function(raw){
        var line = raw.trim();
        if (!line || line.charAt(0) === '!' || line.charAt(0) === '[') return;
        st.lines++;
        var hi = line.indexOf('#');
        // Косметичні фільтри й скриптлети.
        var m = line.match(/^([^#\/*$|@]*?)(##|#@#|#\?#|#\$#|#@\$#|#%#|#@%#)(.*)$/);
        if (m) {
          // AdGuard: domains#%#//scriptlet('назва', 'арг', …): ті самі назви, що в uBO.
          if (m[2] === '#%#' && m[3].indexOf("//scriptlet(") === 0 && m[3].slice(-1) === ')' && m[1]) {
            var ag = splitArgs(m[3].slice(12, -1));
            var dsg = domList(m[1]);
            if (!SL[ag[0]] || dsg.some(function(d){ return d.indexOf('*') >= 0 || d.indexOf('/') >= 0; })) { st.skipped++; return; }
            scriptlets.push({ d: dsg, a: ag }); st.sl++; return;
          }
          if (m[2] !== '##') { st.skipped++; return; }
          var doms = m[1], body = m[3];
          if (body.indexOf('+js(') === 0 && body.slice(-1) === ')') {
            var a = splitArgs(body.slice(4, -1));
            if (!SL[a[0]] || !doms) { st.skipped++; return; }
            var ds = domList(doms);
            if (ds.some(function(d){ return d.indexOf('*') >= 0 || d.indexOf('/') >= 0; })) { st.skipped++; return; }
            scriptlets.push({ d: ds, a: a }); st.sl++; return;
          }
          if (body.charAt(0) === '^' || body.charAt(0) === '+' || !okSelector(body)) { st.skipped++; return; }
          if (!doms) genericSel.push(body);
          else {
            var dl = domList(doms);
            if (dl.some(function(d){ return d.charAt(0) === '~' || !asciiHost(d); })) { st.skipped++; return; }
            dl.forEach(function(d){ (domSel[d] = domSel[d] || []).push(body); });
          }
          st.cos++; return;
        }
        if (hi === 0 || line.indexOf('##') >= 0 || line.indexOf('#@#') >= 0) { st.skipped++; return; }
        var r = parseNet(line, st);
        if (!r) { st.skipped++; return; }
        var key = JSON.stringify(r.rule) + r.exception;
        if (seenNet[key]) return; seenNet[key] = 1;
        if (r.exception) { if (exc.length < maxExc) { exc.push(r.rule); st.exc++; } }
        else if (net.length < maxNet) { net.push(r.rule); st.net++; }
      });
    });
    // Без дублікатів: однакові загальні селектори лишаємо один раз; селектор, що вже є в загальних, у правилах сайту не повторюємо.
    var gSeen = {};
    genericSel = genericSel.filter(function(x){ if (gSeen[x]) return false; gSeen[x] = 1; return true; });
    Object.keys(domSel).forEach(function(d){
      domSel[d] = domSel[d].filter(function(x, k, arr){ return !gSeen[x] && arr.indexOf(x) === k; });
      if (!domSel[d].length) delete domSel[d];
    });
    var cosmetic = [];
    for (var i = 0; i < genericSel.length; i += 60) cosmetic.push({ trigger: { 'url-filter': '.*' }, action: { type: 'css-display-none', selector: genericSel.slice(i, i + 60).join(', ') } });
    var nd = 0;
    Object.keys(domSel).forEach(function(d){
      if (nd >= maxDomCos) return;
      var sels = domSel[d].filter(function(s, k, arr){ return arr.indexOf(s) === k; }).slice(0, 300);
      cosmetic.push({ trigger: { 'url-filter': '.*', 'if-domain': ['*' + d] }, action: { type: 'css-display-none', selector: sels.join(', ') } });
      nd++;
    });
    return JSON.stringify({ net: net, exc: exc, cosmetic: cosmetic, scriptlets: scriptlets, stats: st });
  };
})(typeof globalThis !== 'undefined' ? globalThis : this);
