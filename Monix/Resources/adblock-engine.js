// Monix: виконання скриптлетів із списків фільтрів (за описами uBlock Origin; код написано заново).
// Перед цим файлом застосунок ставить window.__mxSL = [{d:[домени], a:[назва, аргументи…]}].
(function(){
  if (window.__mxEng) return; window.__mxEng = true;
  var list = window.__mxSL; if (!list || !list.length) return;
  var host = location.hostname.toLowerCase();
  function hostIn(d){ return host === d || host.slice(-(d.length + 1)) === '.' + d; }
  var run = list.filter(function(e){
    var ok = false;
    for (var i = 0; i < e.d.length; i++) { var d = e.d[i]; if (d.charAt(0) === '~') { if (hostIn(d.slice(1))) return false; } else if (hostIn(d)) ok = true; }
    return ok;
  });
  if (!run.length) return;

  var JP = JSON.parse, JS = JSON.stringify;
  function lit(s){ var m = /^\/(.*)\/([gimsuy]*)$/.exec(s); if (m) { try { return new RegExp(m[1], m[2]); } catch(e){} } return null; }
  function urlMatcher(s){
    if (!s) return function(){ return true; };
    s = s.replace(/^url:/, '');
    var r = lit(s);
    return r ? function(u){ r.lastIndex = 0; return r.test(u); } : function(u){ return u.indexOf(s) >= 0; };
  }
  function exists(o, segs, i){
    if (o == null || typeof o !== 'object') return false;
    var s = segs[i], last = i === segs.length - 1;
    if (s === '[]' || s === '[-]') { if (!Array.isArray(o)) return false; for (var k = 0; k < o.length; k++) { if (last ? o[k] != null : exists(o[k], segs, i + 1)) return true; } return false; }
    if (s === '*') { for (var key in o) { if (last || exists(o[key], segs, i + 1)) return true; } return false; }
    if (!(s in o)) return false;
    return last ? true : exists(o[s], segs, i + 1);
  }
  function truthy(o, segs, i){
    if (o == null || typeof o !== 'object') return false;
    var s = segs[i], last = i === segs.length - 1;
    if (s === '[]' || s === '[-]') { if (!Array.isArray(o)) return false; for (var k = 0; k < o.length; k++) { if (truthy(o[k], segs, i + 1) || (last && o[k])) return true; } return false; }
    if (!(s in o)) return false;
    return last ? !!o[s] : truthy(o[s], segs, i + 1);
  }
  function walk(o, segs, i){
    if (o == null || typeof o !== 'object') return;
    var s = segs[i], last = i === segs.length - 1;
    if (s === '[]' || s === '[-]') {
      if (!Array.isArray(o)) return;
      for (var k = o.length - 1; k >= 0; k--) {
        if (s === '[-]') { if (last ? !!o[k] : truthy(o[k], segs, i + 1)) { o.splice(k, 1); } else if (!last) walk(o[k], segs, i + 1); }
        else if (!last) walk(o[k], segs, i + 1);
      }
      return;
    }
    if (s === '*') { for (var key in o) { if (last) delete o[key]; else walk(o[key], segs, i + 1); } return; }
    if (!(s in o)) return;
    if (last) delete o[s]; else walk(o[s], segs, i + 1);
  }
  function pruner(props, required){
    var paths = (props || '').split(/\s+/).filter(Boolean).map(function(p){ return p.split('.'); });
    var req = (required || '').split(/\s+/).filter(Boolean).map(function(p){ return p.split('.'); });
    return function(obj){
      try {
        if (!obj || typeof obj !== 'object') return obj;
        for (var i = 0; i < req.length; i++) if (!exists(obj, req[i], 0)) return obj;
        for (var j = 0; j < paths.length; j++) walk(obj, paths[j], 0);
      } catch(e){}
      return obj;
    };
  }
  function propsMatch(a){ var i = a.indexOf('propsToMatch'); return i >= 0 ? a[i + 1] : ''; }
  function value(v){
    switch (v) {
      case 'undefined': return undefined; case 'false': return false; case 'true': return true; case 'null': return null;
      case 'noopFunc': return function(){}; case 'trueFunc': return function(){ return true; }; case 'falseFunc': return function(){ return false; };
      case 'emptyStr': case '': return ''; case 'emptyArr': return []; case 'emptyObj': return {}; case 'zero': return 0;
    }
    if (/^-?\d+(\.\d+)?$/.test(v)) return Number(v);
    return v;
  }
  function trap(owner, chain, leaf){
    var i = chain.indexOf('.');
    if (i < 0) { try { leaf(owner, chain); } catch(e){} return; }
    var head = chain.slice(0, i), rest = chain.slice(i + 1), cur;
    try { cur = owner[head]; } catch(e){ return; }
    if (cur && (typeof cur === 'object' || typeof cur === 'function')) { trap(cur, rest, leaf); return; }
    var d0 = null; try { d0 = Object.getOwnPropertyDescriptor(owner, head); } catch(e){}
    if (d0 && d0.set && d0.set.__mx) { d0.set.__mx.push([rest, leaf]); return; }
    var stored = cur, rules = [[rest, leaf]];
    var setter = function(v){ stored = v; if (v && (typeof v === 'object' || typeof v === 'function')) rules.forEach(function(r){ trap(v, r[0], r[1]); }); };
    setter.__mx = rules;
    try { Object.defineProperty(owner, head, { configurable: true, get: function(){ return stored; }, set: setter }); } catch(e){}
  }

  // Спільні перехоплювачі: JSON.parse, fetch, XMLHttpRequest, таймери.
  var parseRules = [], fetchRules = [], xhrRules = [], timerRules = [];
  var hooked = {};
  function hookParse(){
    if (hooked.p) return; hooked.p = 1;
    JSON.parse = function(){ var r = JP.apply(this, arguments); for (var i = 0; i < parseRules.length; i++) r = parseRules[i](r); return r; };
  }
  function hookFetch(){
    if (hooked.f || !window.fetch) return; hooked.f = 1;
    var F = window.fetch;
    window.fetch = function(input){
      var p = F.apply(this, arguments), url = '';
      try { url = typeof input === 'string' ? input : (input && input.url) || String(input); } catch(e){}
      var rs = fetchRules.filter(function(r){ return r.m(url); });
      if (!rs.length) return p;
      return p.then(function(resp){
        try {
          if (!resp || !resp.ok) return resp;
          return resp.clone().text().then(function(t){
            var nt = t; rs.forEach(function(r){ nt = r.f(nt); });
            return nt === t ? resp : new Response(nt, { status: resp.status, statusText: resp.statusText, headers: resp.headers });
          }, function(){ return resp; });
        } catch(e){ return resp; }
      });
    };
  }
  function hookXhr(){
    if (hooked.x || !window.XMLHttpRequest) return; hooked.x = 1;
    var XO = XMLHttpRequest.prototype.open;
    XMLHttpRequest.prototype.open = function(m, u){ try { this.__mxe = String(u); } catch(e){} return XO.apply(this, arguments); };
    ['response', 'responseText'].forEach(function(n){
      var d = Object.getOwnPropertyDescriptor(XMLHttpRequest.prototype, n); if (!d || !d.get) return;
      Object.defineProperty(XMLHttpRequest.prototype, n, { configurable: true, enumerable: d.enumerable, get: function(){
        var v = d.get.call(this);
        try {
          if (this.readyState !== 4 || !this.__mxe) return v;
          var rs = xhrRules.filter(function(r){ return r.m(this.__mxe); }, this);
          if (!rs.length) return v;
          if (typeof v === 'string') {
            if (this.__mxc && this.__mxc[0] === v) return this.__mxc[1];
            var nv = v; rs.forEach(function(r){ nv = r.f(nv); }); this.__mxc = [v, nv]; return nv;
          }
          if (v && typeof v === 'object') rs.forEach(function(r){ if (r.o) r.o(v); });
        } catch(e){}
        return v;
      }});
    });
  }
  function hookTimers(){
    if (hooked.t) return; hooked.t = 1;
    ['setTimeout', 'setInterval'].forEach(function(n){
      var O = window[n]; if (!O) return;
      window[n] = function(fn, d){
        try {
          var txt = typeof fn === 'function' ? String(fn) : String(fn);
          for (var i = 0; i < timerRules.length; i++) {
            var r = timerRules[i];
            if (r.needle && !r.needle(txt)) continue;
            if (r.delay !== '' && r.delay !== '*' && Number(d) !== Number(r.delay)) continue;
            if (r.kind === 'block') return 0;
            if (r.kind === 'boost') { var a = Array.prototype.slice.call(arguments); a[1] = (Number(d) || 0) * r.boost; return O.apply(this, a); }
          }
        } catch(e){}
        return O.apply(this, arguments);
      };
    });
  }
  function needleFn(s){
    if (!s) return null;
    var neg = false; if (s.charAt(0) === '!') { neg = true; s = s.slice(1); }
    var r = lit(s);
    var f = r ? function(t){ r.lastIndex = 0; return r.test(t); } : function(t){ return t.indexOf(s) >= 0; };
    return neg ? function(t){ return !f(t); } : f;
  }
  function replacer(pat, rep){
    var r = lit(pat);
    if (r) return function(t){ return t.replace(r, rep); };
    return function(t){ return pat ? t.split(pat).join(rep) : t; };
  }

  var impl = {
    'set': function(a){ var v = value(a[2] === undefined ? '' : a[2]); trap(window, a[1], function(o, k){ Object.defineProperty(o, k, { configurable: true, get: function(){ return v; }, set: function(){} }); }); },
    'json-prune': function(a){ var f = pruner(a[1], a[2]); hookParse(); parseRules.push(f); },
    'json-prune-fetch-response': function(a){ var f = pruner(a[1], a[2]); hookFetch(); fetchRules.push({ m: urlMatcher(propsMatch(a)), f: function(t){ try { var j = JP(t); f(j); return JS(j); } catch(e){ return t; } } }); },
    'json-prune-xhr-response': function(a){ var f = pruner(a[1], a[2]); hookXhr(); xhrRules.push({ m: urlMatcher(propsMatch(a)), f: function(t){ try { var j = JP(t); f(j); return JS(j); } catch(e){ return t; } }, o: f }); },
    'trusted-replace-xhr-response': function(a){ var f = replacer(a[1], a[2] || ''); hookXhr(); xhrRules.push({ m: urlMatcher(a[3]), f: f }); },
    'trusted-replace-fetch-response': function(a){ var f = replacer(a[1], a[2] || ''); hookFetch(); fetchRules.push({ m: urlMatcher(a[3]), f: f }); },
    'nano-stb': function(a){ timerRules.push({ kind: 'boost', needle: needleFn(a[1]), delay: a[2] === undefined ? '' : a[2], boost: a[3] ? Number(a[3]) : 0.05 }); hookTimers(); },
    'nostif': function(a){ timerRules.push({ kind: 'block', needle: needleFn(a[1]), delay: a[2] === undefined ? '' : a[2] }); hookTimers(); },
    'aopr': function(a){ trap(window, a[1], function(o, k){ Object.defineProperty(o, k, { configurable: true, get: function(){ throw new ReferenceError('mx'); }, set: function(){} }); }); },
    'remove-class': function(a){
      var names = String(a[1] || '').split(/[\s|]+/).filter(Boolean), sel = a[2] || 'body'; if (!names.length) return;
      function go(){ try { document.querySelectorAll(sel).forEach(function(el){ names.forEach(function(n){ if (el.classList.contains(n)) el.classList.remove(n); }); }); } catch(e){} }
      var t = 0; function later(){ if (!t) t = setTimeout(function(){ t = 0; go(); }, 30); }
      go();
      try { new MutationObserver(later).observe(document.documentElement, { attributes: true, attributeFilter: ['class'], subtree: true, childList: true }); } catch(e){}
    },
    'aopw': function(a){ trap(window, a[1], function(o, k){ var v = o[k]; Object.defineProperty(o, k, { configurable: true, get: function(){ return v; }, set: function(){ throw new ReferenceError('mx'); } }); }); }
  };
  impl['set-constant'] = impl['set']; impl['trusted-rpfr'] = impl['trusted-replace-fetch-response'];
  impl['nano-setTimeout-booster'] = impl['nano-stb']; impl['no-setTimeout-if'] = impl['nostif']; impl['setTimeout-defuser'] = impl['nostif'];
  impl['abort-on-property-read'] = impl['aopr']; impl['abort-on-property-write'] = impl['aopw'];

  run.forEach(function(e){ try { var f = impl[e.a[0]]; if (f) f(e.a); } catch(x){} });
})();
