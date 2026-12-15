import Foundation

/// JS, що вводиться у кожну сторінку: синтетичні події миші/клавіатури для курсора з трекпада.
enum WebScript {
    static let source = #"""
(function(){
  if (window.__monix) return;
  var M = { down:false, start:null, lastClick:0, lastX:0, lastY:0, hov:null };
  // Синтетичний вказівник не існує для системи: захоплення вказівника не повинно кидати помилку й ламати плеєр.
  try { ['setPointerCapture','releasePointerCapture'].forEach(function(n){ var o=Element.prototype[n]; if (o) Element.prototype[n]=function(){ try { return o.apply(this,arguments); } catch(e){} }; }); } catch(e){}
  function at(x,y){ return document.elementFromPoint(x,y) || document.body; }
  function ev(t,x,y,b,extra,el){
    el = el || at(x,y);
    var o = {bubbles:true,cancelable:true,view:window,clientX:x,clientY:y,button:b||0,buttons:M.down?1:0,detail:1};
    if (extra) for (var k in extra) o[k]=extra[k];
    el.dispatchEvent(new MouseEvent(t,o));
    return el;
  }
  // Pointer Events: більшість сучасних плеєрів слухають саме їх, а не mouse*.
  function pev(t,x,y,b,el,extra){
    if (!window.PointerEvent) return;
    el = el || at(x,y);
    var o = {bubbles:true,cancelable:true,view:window,clientX:x,clientY:y,button:b||0,buttons:M.down?1:0,detail:0,
             pointerId:1,pointerType:'mouse',isPrimary:true,width:1,height:1,pressure:M.down?0.5:0};
    if (extra) for (var k in extra) o[k]=extra[k];
    try { el.dispatchEvent(new PointerEvent(t,o)); } catch(e){}
  }
  function chain(el){ var a=[]; while (el && el.nodeType===1){ a.push(el); el=el.parentElement; } return a; }
  // Наведення: out/over/leave/enter, щоб працювали плеєри, які показують кнопки лише при наведенні.
  function hoverTo(el,x,y){
    var old = M.hov;
    if (old===el) return;
    M.hov = el;
    var oc = chain(old), nc = chain(el);
    if (old && old.isConnected){
      pev('pointerout',x,y,0,old,{relatedTarget:el}); ev('mouseout',x,y,0,{relatedTarget:el},old);
      oc.forEach(function(n){ if (nc.indexOf(n)<0){ pev('pointerleave',x,y,0,n,{bubbles:false,relatedTarget:el}); ev('mouseleave',x,y,0,{bubbles:false,relatedTarget:el},n); } });
    }
    if (el){
      pev('pointerover',x,y,0,el,{relatedTarget:old}); ev('mouseover',x,y,0,{relatedTarget:old},el);
      nc.slice().reverse().forEach(function(n){ if (oc.indexOf(n)<0){ pev('pointerenter',x,y,0,n,{bubbles:false,relatedTarget:old}); ev('mouseenter',x,y,0,{bubbles:false,relatedTarget:old},n); } });
    }
    if (old && old.tagName==='IFRAME') post(old,'out',0,0,[]);
  }
  // Події всередину iframe: основний документ бачить лише сам <iframe>, тож передаємо операцію скрипту всередині.
  function post(fr,op,x,y,args){
    try {
      var r = fr.getBoundingClientRect();
      fr.contentWindow.postMessage({__mx:1,op:op,x:x-r.left-(fr.clientLeft||0),y:y-r.top-(fr.clientTop||0),a:args},'*');
      return true;
    } catch(e){ return false; }
  }
  function fwd(op,x,y,args){
    var el = at(x,y);
    return !!(el && el.tagName==='IFRAME' && el.contentWindow && post(el,op,x,y,args));
  }
  window.addEventListener('message', function(e){
    var d = e.data;
    if (!d || d.__mx!==1 || !M[d.op]) return;
    M[d.op].apply(M,[d.x,d.y].concat(d.a||[]));
  });
  function caret(x,y){ return document.caretRangeFromPoint ? document.caretRangeFromPoint(x,y) : null; }
  function isText(el){ return el && ((el.tagName==='INPUT'&&!/^(button|submit|checkbox|radio|file|image|reset|range|color)$/.test(el.type))||el.tagName==='TEXTAREA'); }
  function editable(el){ return isText(el) || (el && el.isContentEditable); }
  M.out = function(){ if (M.hov){ var o=M.hov; M.hov=null; pev('pointerout',0,0,0,o); ev('mouseout',0,0,0,null,o); chain(o).forEach(function(n){ pev('pointerleave',0,0,0,n,{bubbles:false}); ev('mouseleave',0,0,0,{bubbles:false},n); }); } };
  M.move = function(x,y){
    var el0 = at(x,y);
    hoverTo(el0,x,y);
    if (fwd('move',x,y,[])) return;
    pev('pointermove',x,y,0,el0);
    ev('mousemove',x,y,0,null,el0);
    if (M.down && M.start){
      var r = caret(x,y);
      if (r) window.getSelection().setBaseAndExtent(M.start.startContainer,M.start.startOffset,r.startContainer,r.startOffset);
    }
  };
  M.mousedown = function(x,y){
    if (fwd('mousedown',x,y,[])) return;
    M.down = true; M.start = caret(x,y);
    pev('pointerdown',x,y,0);
    var el = ev('mousedown',x,y,0);
    var a = document.activeElement;
    if (!isText(el) && !(el && el.isContentEditable)) { try{ if (a && a!==document.body) a.blur(); }catch(e){} window.getSelection().removeAllRanges(); }
    var f = el; while (f && f!==document.body && !(f.tabIndex>=0 || editable(f))) f = f.parentElement;
    if (f && f!==document.body) { try { var was = (document.activeElement===f); f.focus(); if (isText(f) && !was) { var n=f.value.length; f.setSelectionRange(n,n);} } catch(e){} }
    if (M.checkFocus) setTimeout(M.checkFocus, 0);
  };
  M.mouseup = function(x,y){ if (fwd('mouseup',x,y,[])) return; pev('pointerup',x,y,0); ev('mouseup',x,y,0); M.down=false; };
  var SKIP_SEL = '.ytp-skip-ad-button,.ytp-ad-skip-button,.ytp-ad-skip-button-modern,.ytp-ad-skip-button-container button,[class*="skip-ad"],[class*="ad-skip"]';
  // Кнопка «Пропустити рекламу» YouTube відкидає події з isTrusted === false, хоча натискання справжнє (від користувача через трекпад).
  // Для слухачів кліку на елементах «skip» передаємо нашу подію як довірену: це лише відображає реальність, натискання зробила людина.
  (function(){
    try {
      var W = new WeakMap(), add = EventTarget.prototype.addEventListener, rem = EventTarget.prototype.removeEventListener;
      function trust(e){ return new Proxy(e, { get: function(t,k){ if (k==='isTrusted') return true; var v = t[k]; return typeof v === 'function' ? v.bind(t) : v; } }); }
      EventTarget.prototype.addEventListener = function(type, l, o){
        try {
          if (type === 'click' && l && this instanceof Element && /skip/i.test(typeof this.className === 'string' ? this.className : '')) {
            var w = W.get(l);
            if (!w) { w = function(e){ if (e && e.__mxTrust) e = trust(e); return typeof l === 'function' ? l.call(this, e) : l.handleEvent(e); }; W.set(l, w); }
            return add.call(this, type, w, o);
          }
        } catch(x){}
        return add.call(this, type, l, o);
      };
      EventTarget.prototype.removeEventListener = function(type, l, o){ var w = W.get(l); return rem.call(this, type, (type==='click' && w) ? w : l, o); };
    } catch(e){}
  })();
  M.click = function(x,y,b){
    if (fwd('click',x,y,[b])) return;
    hoverTo(at(x,y),x,y);
    try {
      var e0 = at(x,y);
      if (b!==2 && e0 && e0.closest && e0.closest(SKIP_SEL)) {
        var ce = new MouseEvent('click',{bubbles:true,cancelable:true,view:window,clientX:x,clientY:y,button:0,detail:1});
        ce.__mxTrust = true; e0.dispatchEvent(ce); return;
      }
    } catch(e){}
    if (b===2){ pev('pointerdown',x,y,2); ev('mousedown',x,y,2); pev('pointerup',x,y,2); ev('mouseup',x,y,2); ev('contextmenu',x,y,2); return; }
    var now = Date.now(), dbl = (now-M.lastClick<350 && Math.abs(x-M.lastX)<6 && Math.abs(y-M.lastY)<6);
    M.mousedown(x,y); pev('pointerup',x,y,0); ev('mouseup',x,y,0); M.down=false;
    var el = at(x,y);
    if (window.PointerEvent) { try { el.dispatchEvent(new PointerEvent('click',{bubbles:true,cancelable:true,view:window,clientX:x,clientY:y,button:0,detail:1,pointerId:1,pointerType:'mouse',isPrimary:true})); } catch(e){ ev('click',x,y,0); } } else ev('click',x,y,0);
    if (dbl){
      ev('dblclick',x,y,0,{detail:2});
      var s = window.getSelection();
      if (s.modify && !isText(el)) { s.removeAllRanges(); var r=caret(x,y); if(r){ s.addRange(r); s.modify('move','backward','word'); s.modify('extend','forward','word'); } }
      else if (isText(el)) { try{ el.select(); }catch(e){} }
    }
    M.lastClick = now; M.lastX=x; M.lastY=y;
  };
  M.scroll = function(x,y,dx,dy){
    if (fwd('scroll',x,y,[dx,dy])) return;
    var el = at(x,y);
    var w = new WheelEvent('wheel',{bubbles:true,cancelable:true,clientX:x,clientY:y,deltaX:dx,deltaY:dy,deltaMode:0});
    if (!el.dispatchEvent(w)) return;
    while (el && el!==document.body && el!==document.documentElement){
      var cs = getComputedStyle(el);
      var cy = /(auto|scroll|overlay)/.test(cs.overflowY) && el.scrollHeight>el.clientHeight;
      var cx = /(auto|scroll|overlay)/.test(cs.overflowX) && el.scrollWidth>el.clientWidth;
      if (cy||cx){ if(cy) el.scrollTop+=dy; if(cx) el.scrollLeft+=dx; return; }
      el = el.parentElement;
    }
    window.scrollBy(dx,dy);
  };
  M.type = function(t){
    var a = document.activeElement;
    if (!a || a===document.body){ return false; }
    var o = {key:t,bubbles:true,cancelable:true};
    var ok = a.dispatchEvent(new KeyboardEvent('keydown',o));
    if (ok && editable(a)) document.execCommand('insertText',false,t);
    a.dispatchEvent(new KeyboardEvent('keyup',o));
    return true;
  };
  M.key = function(k,m){
    m = m||{};
    var a = document.activeElement || document.body;
    var o = {key:k,code:k,bubbles:true,cancelable:true,ctrlKey:!!m.ctrl,altKey:!!m.alt,metaKey:!!m.meta,shiftKey:!!m.shift};
    var ok = a.dispatchEvent(new KeyboardEvent('keydown',o));
    if (ok){
      var ed = editable(a), s = window.getSelection();
      if (k==='Backspace'){ if(ed) document.execCommand('delete'); }
      else if (k==='Enter'){
        if (a.tagName==='TEXTAREA' || (a.isContentEditable)) document.execCommand('insertLineBreak');
        else if (a.tagName==='INPUT'){ if (a.form){ if (a.form.requestSubmit) a.form.requestSubmit(); else a.form.submit(); } }
        else if (a.click) a.click();
      }
      else if (k==='Tab'){
        var f = Array.prototype.slice.call(document.querySelectorAll('a[href],button,input,select,textarea,[tabindex]')).filter(function(e){return e.tabIndex>=0 && !e.disabled && e.offsetParent!==null;});
        var i = f.indexOf(a); var n = f[(i+(m.shift?-1:1)+f.length)%f.length]; if(n) n.focus();
      }
      else if (k==='Escape'){ if (window.__monixFsExit && document.fullscreenElement) window.__monixFsExit(); else if (a.blur) a.blur(); }
      else if (/^Arrow/.test(k)){
        if (isText(a)){
          var p = a.selectionStart, e = a.selectionEnd;
          if (k==='ArrowLeft') { var q = (p!==e)?p:Math.max(0,p-1); a.setSelectionRange(q,q); }
          else if (k==='ArrowRight') { var q2 = (p!==e)?e:Math.min(a.value.length,e+1); a.setSelectionRange(q2,q2); }
          else if (k==='ArrowUp') a.setSelectionRange(0,0);
          else a.setSelectionRange(a.value.length,a.value.length);
        } else if (a.isContentEditable && s.modify){
          var dir = (k==='ArrowLeft'||k==='ArrowUp')?'backward':'forward';
          s.modify(m.shift?'extend':'move',dir,(k==='ArrowLeft'||k==='ArrowRight')?'character':'line');
        } else {
          var d = {ArrowUp:[0,-60],ArrowDown:[0,60],ArrowLeft:[-60,0],ArrowRight:[60,0]}[k]; window.scrollBy(d[0],d[1]);
        }
      }
    }
    a.dispatchEvent(new KeyboardEvent('keyup',o));
  };
  M.selection = function(){ var a=document.activeElement; if (isText(a)) return a.value.substring(a.selectionStart,a.selectionEnd); return String(window.getSelection()); };
  M.selectAll = function(){ var a=document.activeElement; if (isText(a)) a.select(); else document.execCommand('selectAll'); };
  M.deleteSel = function(){ document.execCommand('delete'); };
  M.paste = function(t){ var a=document.activeElement; if (editable(a)) document.execCommand('insertText',false,t); };
  // Поле вводу отримало/втратило фокус: застосунок показує екранну клавіатуру, якщо немає фізичної.
  (function(){
    function tell(on){ try { window.webkit.messageHandlers.mxfocus.postMessage(on ? 1 : 0); } catch(e){} }
    var last = false;
    function check(){ var on = editable(document.activeElement); if (on !== last){ last = on; tell(on); } }
    document.addEventListener('focusin', function(){ setTimeout(check, 0); }, true);
    document.addEventListener('focusout', function(){ setTimeout(check, 50); }, true);
    // Подій фокуса може не бути, коли вікно сторінки не в фокусі (зовнішній екран): тому ще й опитування.
    setInterval(check, 250);
    M.checkFocus = check;
  })();
  M.undo = function(){ document.execCommand('undo'); };
  window.__monix = M;
})();
"""#

    /// Видає браузер за Safari на macOS: iPhone-ознаки (platform, дотики, вендор) підміняються на «Mac».
    static func screenSetup(_ size: CGSize) -> String { "window.__mxScreen=[\(Int(size.width)),\(Int(size.height))];" }

    static let macSpoof = #"""
(function(){
  if (window.__mxmac) return; window.__mxmac = true;
  function def(o, n, v){ try { Object.defineProperty(o, n, {get:function(){return v;}, configurable:true}); } catch(e){} }
  var N = Navigator.prototype;
  def(N,'platform','MacIntel');
  def(N,'vendor','Apple Computer, Inc.');
  def(N,'maxTouchPoints',0);
  def(N,'userAgentData',undefined);
  def(N,'standalone',undefined);
  def(N,'appVersion','5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.1 Safari/605.1.15');
  try { delete window.ontouchstart; delete window.ontouchend; delete window.ontouchmove; delete window.ontouchcancel; } catch(e){}
  ['ontouchstart','ontouchend','ontouchmove','ontouchcancel'].forEach(function(n){
    [Window.prototype, Document.prototype, HTMLElement.prototype, Element.prototype].forEach(function(o){ try { delete o[n]; } catch(e){} });
  });
  try { window.TouchEvent = undefined; window.Touch = undefined; window.TouchList = undefined; } catch(e){}
  try { def(window,'orientation',undefined); } catch(e){}
  // Екран фіксованого розміру (роздільність монітора). devicePixelRatio не підміняється: сайти самі обирають ×2/×3.
  function scr(n, i){ try { Object.defineProperty(Screen.prototype, n, {get:function(){ var s = window.__mxScreen || [1920,1080]; return s[i]; }, configurable:true}); } catch(e){} }
  scr('width',0); scr('availWidth',0); scr('height',1); scr('availHeight',1);
  // Масштаб 100%: ширина розкладки = ширина вікна (інакше iOS верстає на ~980 px і зменшує/збільшує сторінку).
  function vp(){
    try {
      var h = document.head || document.documentElement; if (!h) return;
      var m = document.querySelector('meta[name=viewport]');
      if (!m) { m = document.createElement('meta'); m.name = 'viewport'; h.appendChild(m); }
      m.setAttribute('content','width=device-width, initial-scale=1, minimum-scale=1, maximum-scale=1');
    } catch(e){}
  }
  vp();
  document.addEventListener('readystatechange', vp);
  document.addEventListener('DOMContentLoaded', vp);
})();
"""#

    /// Fullscreen API для iPhone (там його немає). Лише в межах сторінки: контейнер плеєра розгортається на всю область
    /// вебвʼю, панелі застосунку лишаються. Нативної частини немає.
    static let fullscreen = #"""
(function(){
  if (window.__mxfs) return; window.__mxfs = true;
  // «М'який» вихід (без повернення знімка inline-стилів і без штучних webkit*fullscreen) спершу був лише для YouTube, де він прибрав біле поле;
  // тепер для всіх сайтів (animevost: після виходу чорне поле при живому відео й мініатюрі, ті самі ознаки). Назву лишено.
  var isYT = true;
  var cur = null, anc = [], timer = 0, st = null, mo = null, dbgEl = null, dbgTimer = 0, lastRecv = '', samples = [], t0 = 0, reqEl = null, scr = null, calls = [], enterAt = 0, snap = [];
  // Позначаємо елементи власними data-атрибутами: плеєри (YouTube) часто перезаписують class/style, а чужі атрибути не чіпають.
  function css(){
    if (st && st.isConnected) return;
    st = document.createElement('style');
    st.textContent =
      '[data-mxfs]{position:fixed!important;left:var(--mx-l,0px)!important;top:var(--mx-t,0px)!important;width:var(--mx-w,100%)!important;height:var(--mx-h,100%)!important;right:auto!important;bottom:auto!important;max-width:none!important;max-height:none!important;min-width:0!important;min-height:0!important;margin:0!important;padding:0!important;z-index:2147483647!important;background:#000!important;transform:none!important;translate:none!important;box-sizing:border-box!important;}' +
      '[data-mxfs-a]{transform:none!important;translate:none!important;filter:none!important;backdrop-filter:none!important;perspective:none!important;contain:none!important;will-change:auto!important;clip-path:none!important;overflow:visible!important;z-index:auto!important;isolation:auto!important;opacity:1!important;mix-blend-mode:normal!important;mask:none!important;-webkit-mask:none!important;container-type:normal!important;}' +
      // Ховаємо все зайве: сусідів предків (шапка, бічні колонки, коментарі), крім вмісту найближчого батька.
      '[data-mxfs-a]:not([data-mxfs-p])>*:not([data-mxfs-a]):not([data-mxfs]){display:none!important;}' +
      'video[data-mxfs]{object-fit:contain!important;}' +
      'html[data-mxfs-h],html[data-mxfs-h] body{overflow:hidden!important;background:#000!important;}';
    (document.head || document.documentElement).appendChild(st);
  }
  // Після зміни розміру вебвʼю WebKit може лишити «вікно» fixed-елементів зі зсувом відносно видимої області (offsetTop/Left у visualViewport).
  // Ставимо елемент у видиму область: позиція з visualViewport, розмір — вікна розкладки.
  function place(){
    try {
      if (!cur) return;
      var v = window.visualViewport, st = document.documentElement.style;
      st.setProperty('--mx-l', (v ? v.offsetLeft : 0) + 'px');
      st.setProperty('--mx-t', (v ? v.offsetTop : 0) + 'px');
      st.setProperty('--mx-w', Math.max(innerWidth, v ? v.width : 0) + 'px');
      st.setProperty('--mx-h', Math.max(innerHeight, v ? v.height : 0) + 'px');
    } catch(e){}
  }
  var pl = 0;
  function follow(){
    clearInterval(pl); var n = 0, stable = 0, last = '';
    pl = setInterval(function(){
      place(); n++;
      var sig = '';
      try {
        var v = window.visualViewport;
        sig = innerWidth + 'x' + innerHeight + (v ? ' ' + Math.round(v.width) + 'x' + Math.round(v.height) + ' ' + Math.round(v.offsetLeft) + ',' + Math.round(v.offsetTop) : '');
        if (cur && samples.length < 40) {
          var r = cur.getBoundingClientRect();
          samples.push((Date.now()-t0) + 'мс vv ' + (v?Math.round(v.height)+'/'+Math.round(v.offsetTop):'-') + ' h' + innerHeight + ' el ' + Math.round(r.top) + ',' + Math.round(r.width) + 'x' + Math.round(r.height));
        }
      } catch(e){}
      stable = (sig === last) ? stable + 1 : 0; last = sig;
      // Закінчуємо, коли значення встановились (0,5 с без змін), але не раніше 1 с і не пізніше 2,5 с.
      if (!cur || n >= 25 || (n >= 10 && stable >= 5)) { clearInterval(pl); if (cur) debug(); }
    }, 100);
  }
  function mark(){
    if (!cur) return;
    place();
    css();
    if (!cur.hasAttribute('data-mxfs')) cur.setAttribute('data-mxfs','1');
    if (cur.parentElement && !cur.parentElement.hasAttribute('data-mxfs-p')) cur.parentElement.setAttribute('data-mxfs-p','1');
    for (var p = cur.parentElement; p; p = p.parentElement) { if (!p.hasAttribute('data-mxfs-a')) { p.setAttribute('data-mxfs-a','1'); if (anc.indexOf(p)<0) anc.push(p); } }
    if (!document.documentElement.hasAttribute('data-mxfs-h')) document.documentElement.setAttribute('data-mxfs-h','1');
  }
  function watch(){
    if (mo) mo.disconnect();
    try {
      var pend = false;
      // Не частіше разу на кадр: YouTube змінює class плеєра сотні разів на секунду.
      mo = new MutationObserver(function(){
        if (pend || !cur) return;
        pend = true;
        requestAnimationFrame(function(){ pend = false; if (cur) mark(); });
      });
      mo.observe(document.documentElement,{subtree:true,attributes:true,attributeFilter:['class','style','data-mxfs','data-mxfs-a','data-mxfs-h','data-mxfs-p']});
    } catch(e){}
  }
  function post(on){ if (window.parent !== window) return; try { window.webkit.messageHandlers.mxfs.postMessage(on); } catch(e){} }
  function fire(el){
    ['fullscreenchange','webkitfullscreenchange'].forEach(function(n){
      try { if (el) el.dispatchEvent(new Event(n,{bubbles:true})); } catch(e){}
      try { document.dispatchEvent(new Event(n,{bubbles:true})); } catch(e){}
    });
  }
  // Діагностика: звіт іде в застосунок (Налаштування → Діагностика): розміри елемента, вікна, масштаб — щоб бачити, чому розтягує «дивно».
  function debug(){
    try {
      if (!cur) return;
      var r = cur.getBoundingClientRect(), cs = getComputedStyle(cur), vv = window.visualViewport;
      var bad = [];
      for (var p = cur.parentElement; p; p = p.parentElement) {
        var c = getComputedStyle(p);
        if (c.transform!=='none' || c.contain!=='none' || c.filter!=='none' || c.perspective!=='none' || c.willChange.indexOf('transform')>=0 || c.isolation==='isolate' || parseFloat(c.opacity)<1 || c.mixBlendMode!=='normal') bad.push((p.tagName+(p.id?'#'+p.id:'')));
      }
      var t = 'виклик ' + lastRecv + '\nFS ' + cur.tagName + (cur.id?'#'+cur.id:'') + ' rect ' + Math.round(r.left)+','+Math.round(r.top)+' '+Math.round(r.width)+'x'+Math.round(r.height)
        + '\nwin ' + innerWidth+'x'+innerHeight + ' dpr ' + devicePixelRatio + ' vv ' + (vv?(vv.width.toFixed(0)+'x'+vv.height.toFixed(0)+' s'+vv.scale.toFixed(2)+' off '+vv.offsetLeft.toFixed(0)+','+vv.offsetTop.toFixed(0)):'-')
        + '\npos ' + cs.position + ' w ' + cs.width + ' h ' + cs.height + ' transform ' + cs.transform
        + '\nанс.з transform/contain: ' + (bad.join(' > ')||'немає')
        + '\nвикликів: ' + calls.join('; ')
        + '\nчас: ' + samples.filter(function(_,i){ return i<12 || i%5===0; }).join('\n     ');
      try { window.webkit.messageHandlers.mxdbg.postMessage((window.parent!==window?'[iframe] ':'')+location.host+'\n'+t); } catch(e){}
    } catch(e){}
  }
  // Докладний знімок стану відео й плеєра для діагностики (14.12): що з відео до входу, після входу й після виходу.
  function dump(tag, el){
    try {
      var v = el ? (el.tagName==='VIDEO' ? el : el.querySelector('video')) : document.querySelector('video');
      function d(n){ if (!n || !n.tagName) return '—'; var c = getComputedStyle(n), r = n.getBoundingClientRect(); var cl = (n.className && n.className.baseVal===undefined ? String(n.className) : '').trim().split(/\s+/).slice(0,2).join('.');
        return n.tagName + (n.id?'#'+n.id:'') + (cl?'.'+cl:'') + ' [' + Math.round(r.left)+','+Math.round(r.top)+' '+Math.round(r.width)+'x'+Math.round(r.height) + '] disp=' + c.display + ' vis=' + c.visibility + ' op=' + c.opacity + ' pos=' + c.position + ' z=' + c.zIndex + ' ov=' + c.overflow + ' tr=' + (c.transform==='none'?'-':c.transform.slice(0,24)) + ' bg=' + c.backgroundColor.replace(/\s/g,'') + (n.hasAttribute('data-mxfs')?' MXFS':'') + (n.hasAttribute('data-mxfs-a')?' MXA':'') + (n.hasAttribute('data-mxfs-p')?' MXP':''); }
      var o = [tag + ' ' + location.host + (window.parent!==window?' [iframe]':'') + ' t=' + (Date.now()-t0) + 'мс'];
      if (v) {
        var q = {}; try { q = v.getVideoPlaybackQuality ? v.getVideoPlaybackQuality() : {}; } catch(e){}
        o.push('video: ' + d(v));
        o.push('  paused=' + v.paused + ' ended=' + v.ended + ' ready=' + v.readyState + ' net=' + v.networkState + ' time=' + (v.currentTime||0).toFixed(1) + ' кадр=' + v.videoWidth + 'x' + v.videoHeight + ' connected=' + v.isConnected + ' кадрів ' + (q.totalVideoFrames===undefined?'?':q.totalVideoFrames) + '/пропущено ' + (q.droppedVideoFrames===undefined?'?':q.droppedVideoFrames) + ' fit=' + getComputedStyle(v).objectFit + ' src=' + ((v.currentSrc||'').indexOf('blob:')===0?'blob':((v.currentSrc||'').split('?')[0].split('.').pop().slice(0,5)||'—')));
        var r = v.getBoundingClientRect(), top = null; try { top = document.elementFromPoint(r.left + r.width/2, r.top + r.height/2); } catch(e){}
        o.push('  зверху в центрі відео: ' + d(top) + (top===v?' (це відео)':''));
        var n = v.parentElement, k = 0; while (n && k < 8) { o.push('  ↑' + k + ' ' + d(n)); n = n.parentElement; k++; }
      } else o.push('video: немає');
      if (el && el !== v) o.push('плеєр: ' + d(el));
      var vv = window.visualViewport;
      o.push('вікно ' + innerWidth + 'x' + innerHeight + ' dpr ' + devicePixelRatio + (vv?(' vv ' + Math.round(vv.width)+'x'+Math.round(vv.height)+' s'+vv.scale.toFixed(2)+' off '+Math.round(vv.offsetLeft)+','+Math.round(vv.offsetTop)):'') + ' fsEl=' + (document.fullscreenElement?document.fullscreenElement.tagName:'немає') + ' html[mxfs-h]=' + document.documentElement.hasAttribute('data-mxfs-h'));
      window.webkit.messageHandlers.mxvdiag.postMessage(o.join('\n'));
    } catch(e){ try { window.webkit.messageHandlers.mxvdiag.postMessage(tag + ' помилка знімка: ' + e); } catch(e2){} }
  }
  function settle(el){
    clearTimeout(timer);
    window.dispatchEvent(new Event('resize'));
    timer = setTimeout(function(){
      window.dispatchEvent(new Event('resize'));
      fire(el);
      setTimeout(function(){ window.dispatchEvent(new Event('resize')); debug(); }, 250);
    }, 100);
  }
  // Ховання сторінки скорочує документ і скидає прокрутку: запам'ятовуємо позицію вікна й предків та повертаємо після виходу.
  function saveScroll(el){
    try {
      scr = { x: window.scrollX, y: window.scrollY, list: [] };
      for (var p = el.parentElement; p; p = p.parentElement) scr.list.push([p, p.scrollTop, p.scrollLeft]);
    } catch(e){ scr = null; }
  }
  function restoreScroll(){
    var s = scr; scr = null; if (!s) return;
    function apply(){
      try {
        s.list.forEach(function(a){ a[0].scrollTop = a[1]; a[0].scrollLeft = a[2]; });
        window.scrollTo({left:s.x, top:s.y, behavior:'instant'});
      } catch(e){}
    }
    apply(); requestAnimationFrame(apply); setTimeout(apply,120); setTimeout(apply,400);
  }

  // ЖУРНАЛ ПІСЛЯ ВИХОДУ (діагностика, 6,5 с): події відео, показ кадрів (requestVideoFrameCallback), видимість сторінки, зміни атрибутів
  // навколо відео, IntersectionObserver. Лише журнал (рамку й мініатюру на екрані прибрано: автор, всі три сайти працюють).
  var rlog = [], r0 = 0;
  function rl(t){ if (rlog.length < 160) rlog.push(Math.round(performance.now()-r0) + 'мс ' + t); }
  function recStart(el){
    r0 = performance.now(); rlog = [];
    var v = (el && el.tagName==='VIDEO') ? el : ((el && el.querySelector && el.querySelector('video')) || document.querySelector('video'));
    var where = (window.parent!==window?'[iframe] ':'') + location.host;
    if (!v) { try { window.webkit.messageHandlers.mxvdiag.postMessage('ЖУРНАЛ ' + where + ': відео не знайдено'); } catch(e){} return; }
    var stop = false, cnt = 0, lastCnt = 0, lastQ = null, undo = [];
    function on(t, n, f, c){ t.addEventListener(n, f, c); undo.push(function(){ t.removeEventListener(n, f, c); }); }
    ['waiting','stalled','suspend','emptied','loadstart','loadedmetadata','playing','pause','play','seeking','seeked','resize','webkitpresentationmodechanged','webkitbeginfullscreen','webkitendfullscreen','enterpictureinpicture','leavepictureinpicture','error','abort'].forEach(function(n){
      on(v, n, function(){ rl('video.' + n + (n==='webkitpresentationmodechanged' ? ' ' + v.webkitPresentationMode : '')); });
    });
    on(document, 'visibilitychange', function(){ rl('visibilitychange ' + document.visibilityState); });
    on(window, 'focus', function(){ rl('window.focus'); }); on(window, 'blur', function(){ rl('window.blur'); });
    on(window, 'pageshow', function(){ rl('pageshow'); }); on(window, 'pagehide', function(){ rl('pagehide'); });
    on(window, 'resize', function(){ rl('window.resize ' + innerWidth + 'x' + innerHeight); });
    on(document, 'fullscreenchange', function(){ rl('fullscreenchange'); }, true);
    var io = null, mo2 = null;
    try { io = new IntersectionObserver(function(es){ es.forEach(function(e){ rl('IntersectionObserver ratio ' + e.intersectionRatio.toFixed(2) + ' visible=' + e.isIntersecting); }); }); io.observe(v); } catch(e){}
    try {
      mo2 = new MutationObserver(function(rs){ rs.forEach(function(r){
        var n = r.target; if (!(n === v || (n.contains && n.contains(v)))) return;
        rl('атрибут ' + n.tagName + (n.id?'#'+n.id:'') + ' ' + r.attributeName + '=' + String(n.getAttribute(r.attributeName)||'').slice(0,70));
      }); });
      mo2.observe(document.documentElement, {subtree:true, attributes:true, attributeFilter:['class','style','hidden','data-mxfs','data-mxfs-a','data-mxfs-h','data-mxfs-p','width','height']});
    } catch(e){}
    var frame = function(){ cnt++; if (!stop) { try { v.requestVideoFrameCallback(frame); } catch(e){} } };
    var hasRV = false; try { if (v.requestVideoFrameCallback) { v.requestVideoFrameCallback(frame); hasRV = true; } } catch(e){}
    function sample(){
      try {
        var q = v.getVideoPlaybackQuality ? v.getVideoPlaybackQuality() : null, r = v.getBoundingClientRect();
        var top = document.elementFromPoint(r.left + r.width/2, r.top + r.height/2);
        rl('кадрів показано(rVFC) +' + (cnt - lastCnt) + (hasRV?'':'(нема rVFC)') + ' | всього ' + (q?q.totalVideoFrames:'-') + ' пропущено ' + (q?q.droppedVideoFrames:'-') + (lastQ&&q?(' (+'+(q.droppedVideoFrames-lastQ)+')'):'')
          + ' | час ' + v.currentTime.toFixed(2) + ' пауза ' + v.paused + ' ready ' + v.readyState + ' | ' + document.visibilityState + ' focus ' + document.hasFocus()
          + ' | режим ' + v.webkitPresentationMode + ' | рамка ' + Math.round(r.left)+','+Math.round(r.top)+' '+Math.round(r.width)+'x'+Math.round(r.height)
          + ' | зверху ' + (top ? top.tagName + (top.id?'#'+top.id:'') : '-'));
        lastCnt = cnt; if (q) lastQ = q.droppedVideoFrames;
      } catch(e){ rl('помилка вибірки ' + e); }
    }
    sample();
    var iv = setInterval(sample, 500);
    setTimeout(function(){
      stop = true; clearInterval(iv);
      undo.forEach(function(f){ try { f(); } catch(e){} });
      try { if (io) io.disconnect(); if (mo2) mo2.disconnect(); } catch(e){}
      try { window.webkit.messageHandlers.mxvdiag.postMessage('ЖУРНАЛ ПІСЛЯ ВИХОДУ ' + where + ':\n' + rlog.join('\n')); } catch(e){}
    }, 6500);
  }
  function enter(){
    var recv = (this && this.nodeType === 1) ? this : null;
    var el = recv || document.documentElement;
    var asked = el;
    if (el === document.documentElement || el === document.body) {
      // YouTube просить повний екран для всієї сторінки: розгортаємо сам плеєр.
      var yt = document.querySelector('.html5-video-player');
      if (yt) el = yt;
    }
    lastRecv = (recv ? recv.tagName + (recv.id ? '#' + recv.id : '') : 'не елемент') + (el !== recv ? ' -> ' + el.tagName + (el.id ? '#' + el.id : '') : '');
    calls.push((Date.now()-t0)+'мс request '+(recv?recv.tagName:'-')+(cur===el?' (вже на весь екран)':''));
    // YouTube вважає, що повного екрана нема, і знову просить його кнопкою: це натискання виходу.
    if (cur === el) { if (Date.now() - enterAt > 500) { calls.push('повторний запит -> вихід'); unwind(true); } return Promise.resolve(); }
    if (cur) unwind(false, false);
    enterAt = Date.now(); calls = [];
    saveScroll(el);
    snap = [];
    try { var vs = el.tagName==='VIDEO' ? [el] : Array.prototype.slice.call(el.querySelectorAll('video')); vs.forEach(function(v){ [v, v.parentElement].forEach(function(n){ if (n && n!==el) snap.push([n, n.getAttribute('style')]); }); if (v===el) snap.push([v, v.getAttribute('style')]); }); } catch(e){}
    cur = el; reqEl = asked; anc = []; samples = []; t0 = Date.now();
    mark(); watch(); follow();
    post(true);
    dump('ВХІД +0мс', el); setTimeout(function(){ dump('ВХІД +0,4с', el); }, 400);
    settle(el);
    try { if (!isYT) { var vb = el.tagName==='VIDEO' ? el : el.querySelector('video'); if (vb) vb.dispatchEvent(new Event('webkitbeginfullscreen')); } } catch(e){}
    if (window.parent !== window) { try { window.parent.postMessage({__mxfs:1,op:'enter'},'*'); } catch(e){} }
    return Promise.resolve();
  }
  function unwind(notify, restore){
    var el = cur; if (!el) return;
    cur = null;
    if (mo) { mo.disconnect(); mo = null; }
    el.removeAttribute('data-mxfs');
    anc.forEach(function(p){ p.removeAttribute('data-mxfs-a'); p.removeAttribute('data-mxfs-p'); }); anc = [];
    document.documentElement.removeAttribute('data-mxfs-h');
    reqEl = null;
    var sn = snap; snap = [];
    function back(){ sn.forEach(function(a){ try { if (a[1]===null) a[0].removeAttribute('style'); else a[0].setAttribute('style', a[1]); } catch(e){} }); window.dispatchEvent(new Event('resize')); }
    // YouTube сам виставляє inline-стилі відео; повертати знімок «до входу» не можна (застарілі розміри). Для нього лише resize.
    if (isYT) { window.dispatchEvent(new Event('resize')); setTimeout(function(){ window.dispatchEvent(new Event('resize')); },600); }
    else { back(); setTimeout(back,150); setTimeout(function(){ window.dispatchEvent(new Event('resize')); },600); }
    if (restore !== false) restoreScroll(); else scr = null;
    ['--mx-l','--mx-t','--mx-w','--mx-h'].forEach(function(k){ document.documentElement.style.removeProperty(k); });
    clearInterval(pl);
    if (dbgEl && dbgEl.parentNode) dbgEl.parentNode.removeChild(dbgEl);
    post(false);
    try { if (!isYT) { var ve = el.tagName==='VIDEO' ? el : el.querySelector('video'); if (ve) ve.dispatchEvent(new Event('webkitendfullscreen')); } } catch(e){}
    [0,300,1000,3000].forEach(function(t){ setTimeout(function(){ dump('ВИХІД +' + t + 'мс', el); }, t); });
    if (notify) { try { recStart(el); } catch(e){} }
    if (notify) settle(el);
    if (notify) { try { window.webkit.messageHandlers.mxdbg.postMessage('ВИХІД '+location.host+'\nвикликів: '+calls.join('; ')); } catch(e){} }
    if (notify && window.parent !== window) { try { window.parent.postMessage({__mxfs:1,op:'leave'},'*'); } catch(e){} }
    if (el.tagName === 'IFRAME' && el.contentWindow) { try { el.contentWindow.postMessage({__mxfs:1,op:'exit'},'*'); } catch(e){} }
  }
  window.addEventListener('message', function(e){
    var d = e.data; if (!d || d.__mxfs!==1) return;
    if (d.op==='enter') {
      var fr = Array.prototype.slice.call(document.querySelectorAll('iframe')).filter(function(f){ return f.contentWindow===e.source; })[0];
      if (fr) enter.call(fr);
    } else if (d.op==='leave') { if (cur && cur.tagName==='IFRAME') unwind(true); }
    else if (d.op==='exit') { if (cur && e.source===window.parent) unwind(true); }
  });
  function leave(){ calls.push((Date.now()-t0)+'мс exitFullscreen'+(cur?'':' (вже не на весь екран)')); unwind(true); return Promise.resolve(); }
  function def(o, n, g){ try { Object.defineProperty(o, n, {get:g, configurable:true}); } catch(e){} }
  var E = Element.prototype, D = Document.prototype;
  ['requestFullscreen','webkitRequestFullscreen','webkitRequestFullScreen'].forEach(function(n){ try { E[n] = enter; } catch(e){} });
  ['exitFullscreen','webkitExitFullscreen','webkitCancelFullScreen'].forEach(function(n){ try { D[n] = leave; } catch(e){} });
  def(D,'fullscreenEnabled',function(){return true;});
  def(D,'webkitFullscreenEnabled',function(){return true;});
  def(D,'fullscreenElement',function(){return cur ? (reqEl || cur) : null;});
  def(D,'webkitFullscreenElement',function(){return cur ? (reqEl || cur) : null;});
  def(D,'webkitCurrentFullScreenElement',function(){return cur ? (reqEl || cur) : null;});
  def(D,'webkitIsFullScreen',function(){return !!cur;});
  def(D,'fullscreen',function(){return !!cur;});
  window.__monixFsExit = leave;
  // Стандартний повний екран відео iOS (власний плеєр на екрані телефона): перехоплюємо й робимо повний екран на моніторі.
  try {
    var V = HTMLVideoElement.prototype;
    ['webkitEnterFullscreen','webkitEnterFullScreen'].forEach(function(n){ try { V[n] = function(){ enter.call(this); }; } catch(e){} });
    ['webkitExitFullscreen','webkitExitFullScreen'].forEach(function(n){ try { V[n] = function(){ leave(); }; } catch(e){} });
    def(V,'webkitSupportsFullscreen',function(){return true;});
    def(V,'webkitDisplayingFullscreen',function(){return cur === this;});
    var setPM = V.webkitSetPresentationMode;
    if (setPM) V.webkitSetPresentationMode = function(m){
      if (m === 'fullscreen') { enter.call(this); return; }
      if (m === 'inline' && cur === this) { leave(); return; }
      return setPM.apply(this, arguments);
    };
    // Рідна кнопка повного екрана в стандартних елементах керування: одразу повертаємо відео в рядок і розгортаємо своїм способом.
    document.addEventListener('webkitpresentationmodechanged', function(e){
      var v = e.target;
      if (v && v.tagName === 'VIDEO' && v.webkitPresentationMode === 'fullscreen' && setPM) {
        try { setPM.call(v, 'inline'); } catch(x){}
        enter.call(v);
      }
    }, true);
  } catch(e){}
  try { if (window.visualViewport) { visualViewport.addEventListener('resize', place); visualViewport.addEventListener('scroll', place); } } catch(e){}
  window.addEventListener('resize', place);
  ['pushState','replaceState'].forEach(function(n){
    var o = history[n]; if (!o) return;
    history[n] = function(){ var r = o.apply(this, arguments); if (cur) leave(); return r; };
  });
  window.addEventListener('popstate', function(){ if (cur) leave(); });
})();
"""#

    /// Діагностика джерел відео (14.12): що саме віддає сайт у <video>: пряме посилання (mp4/m3u8) чи blob (MSE). Адреси без параметрів, лише тип і хост.
    /// Згортання порожніх місць від заблокованої реклами: блокувальник WebKit прибирає запит, але обгортка (iframe, ins, div з рекламним класом)
    /// лишається порожнім блоком. Ховаємо лише справді порожні елементи з рекламними назвами; елементи з текстом, картинкою (що завантажилась),
    /// відео, canvas, svg чи полем вводу не чіпаємо. Усе, що сховано, пишеться в діагностику (до 12 рядків).
    static let collapse = #"""
(function(){
  if (window.__mxcol) return; window.__mxcol = true;
  var RX = /(^|[^a-z0-9])(ad|ads|adv|advert|advertis\w*|adsbygoogle|adsense|adfox|adwrap|banner|bnr|reklam\w*|reclam\w*|rsya|yandex[_-]?rtb|sponsor\w*|promo\w*|teaser|partner)([^a-z0-9]|$)/i;
  var done = [], logged = 0;
  function nameOf(e){ return e.tagName + (e.id ? '#' + e.id : '') + (e.className && typeof e.className === 'string' ? '.' + e.className.trim().split(/\s+/).slice(0,2).join('.') : ''); }
  function isAdLike(e){
    try {
      var t = e.tagName;
      if (t === 'INS' && /adsbygoogle/i.test(e.className)) return true;
      var id = e.id || '', cl = (typeof e.className === 'string') ? e.className : '';
      if (RX.test(id) || RX.test(cl)) return true;
      return false;
    } catch(x){ return false; }
  }
  function hasContent(e){
    try {
      var tx = (e.innerText || e.textContent || '').replace(/\s+/g,' ').trim();
      if (tx.length > 0 && !/^(реклама|рекламa|advertisement|advertising|ad|ads|sponsored|спонсор\w*|партн[её]р\w*|реклама ×|закрити|close|×|✕)$/i.test(tx)) return true;
      if (e.querySelector('video,canvas,svg,input,textarea,select,button,audio,object,embed')) return true;
      var imgs = e.querySelectorAll('img');
      for (var i = 0; i < imgs.length; i++) { var im = imgs[i]; if (im.complete && im.naturalWidth > 3 && im.naturalHeight > 3) return true; if (!im.complete && !im.__mxc) return true; }
      var fr = e.querySelectorAll('iframe');
      for (var j = 0; j < fr.length; j++) {
        var f = fr[j], r = f.getBoundingClientRect();
        // iframe без вмісту, на який можна подивитись: пустий src/about:blank або документ без нічого
        var ok = false; try { var d = f.contentDocument; ok = !!(d && d.body && d.body.children.length > 0); } catch(x){ ok = !!(f.src && !/about:blank/.test(f.src) && r.width > 1 && r.height > 1 && f.dataset.mxloaded === '1'); }
        if (ok) return true;
      }
    } catch(x){ return true; }
    return false;
  }
  // iframe, що справді завантажився, пізнаємо за подією load (заблокований запит її не дає).
  function watchFrames(){
    try { document.querySelectorAll('iframe').forEach(function(f){ if (f.__mxw) return; f.__mxw = 1; f.addEventListener('load', function(){ f.dataset.mxloaded = '1'; }); }); } catch(x){}
  }
  // Заблоковане правилами (запит скасовано): картинка/скрипт дають подію error, iframe лишається порожнім about:blank.
  // Від такого елемента йдемо вгору по порожніх обгортках і ховаємо найвищу порожню (до першого предка з вмістом).
  var failed = [];
  document.addEventListener('error', function(ev){
    var t = ev.target; if (t && t.tagName && /^(IMG|SCRIPT|IFRAME|LINK|SOURCE)$/.test(t.tagName)) { failed.push(t); later(); }
  }, true);
  var ADHOST = /(doubleclick|googlesyndication|googleadservices|adservice|adfox|yandex\.(ru|com)\/(ads|an)|an\.yandex|awaps|adriver|adnxs|criteo|taboola|outbrain|mgid|teads|propeller|exoclick|onclickads|popads|adsterra|admixer|begun|marketgid|relap|rtb)/i;
  function isAdFrame(f){ try { return ADHOST.test(f.src || f.getAttribute('data-src') || ''); } catch(x){ return false; } }
  function isBlockedFrame(f){
    try { var d = f.contentDocument; if (!d) return false;
      var empty = !d.body || d.body.children.length === 0;
      var u = f.src || f.getAttribute('data-src') || '';
      return empty && /^https?:/i.test(u); } catch(x){ return false; }
  }
  function isBlockedImg(i){ return i.complete && i.naturalWidth === 0 && /^https?:/i.test(i.currentSrc || i.src || ''); }
  function collapseFrom(el){
    try {
      var best = null, p = el.parentElement, depth = 0;
      while (p && p !== document.body && p !== document.documentElement) {
        if (p.closest('video,[data-mxfs],.html5-video-player,#movie_player')) break;
        if (hasContent(p)) break;
        best = p; p = p.parentElement; depth++;
      }
      if (!best) best = el;
      if (best.__mxc) return;
      best.__mxc = 1;
      best.style.setProperty('display', 'none', 'important');
      if (logged < 12) { logged++; try { window.webkit.messageHandlers.mxvdiag.postMessage('Згорнуто за блокуванням ' + location.host + ': ' + nameOf(best)); } catch(x){} }
    } catch(x){}
  }
  function sweepBlocked(){
    try {
      var f = failed; failed = [];
      for (var i = 0; i < f.length; i++) if (f[i].isConnected) collapseFrom(f[i]);
      document.querySelectorAll('iframe').forEach(function(fr){ if (!fr.__mxc && (isBlockedFrame(fr) || isAdFrame(fr))) collapseFrom(fr); });
      document.querySelectorAll('img').forEach(function(im){ if (!im.__mxc && isBlockedImg(im)) collapseFrom(im); });
    } catch(x){}
  }
  function sweep(){
    try {
      sweepBlocked();
      watchFrames();
      var list = document.querySelectorAll('ins, div, section, aside, iframe, span, a, p, li');
      var n = 0;
      for (var i = 0; i < list.length && n < 400; i++) {
        var e = list[i]; if (e.__mxc) continue; n++;
        if (!isAdLike(e)) continue;
        if (e.closest('video,[data-mxfs],.html5-video-player,#movie_player')) continue;
        if (hasContent(e)) continue;
        e.__mxc = 1;
        e.style.setProperty('display', 'none', 'important');
        if (logged < 12) { logged++; try { window.webkit.messageHandlers.mxvdiag.postMessage('Згорнуто порожнє місце реклами ' + location.host + ': ' + nameOf(e)); } catch(x){} }
      }
    } catch(x){}
  }
  // Діагностика: найбільші порожні блоки на сторінці (кандидати на згортання), один раз через 6 с після завантаження.
  function report(){
    try {
      var out = [], all = document.querySelectorAll('div,section,aside,ins,iframe,a,span,p');
      for (var i = 0; i < all.length && i < 3000; i++) {
        var e = all[i]; if (e.__mxc) continue;
        var r = e.getBoundingClientRect(); if (r.width < 100 || r.height < 40) continue;
        var cs = getComputedStyle(e); if (cs.display === 'none' || cs.visibility === 'hidden') continue;
        if ((e.innerText || '').replace(/\s+/g,'').length > 0) continue;
        if (e.querySelector('video,canvas,svg,input,button,audio')) continue;
        var bad = false, imgs = e.querySelectorAll('img');
        for (var k = 0; k < imgs.length; k++) { if (imgs[k].complete && imgs[k].naturalWidth > 1) { bad = true; break; } }
        if (bad || cs.backgroundImage !== 'none') continue;
        var p = e.parentElement;
        out.push({a: r.width * r.height, s: nameOf(e) + ' ' + Math.round(r.width) + 'x' + Math.round(r.height) + (e.tagName === 'IFRAME' ? ' src=' + (e.src || '').slice(0, 50) : '') + ' в ' + (p ? nameOf(p) : '')});
      }
      out.sort(function(x, y){ return y.a - x.a; });
      var top = out.slice(0, 8).map(function(o){ return o.s; });
      window.webkit.messageHandlers.mxvdiag.postMessage('Порожні блоки ' + location.host + ' (' + out.length + '): ' + (top.join(' | ') || 'нема'));
    } catch(x){}
  }
  var t = 0;
  function later(){ clearTimeout(t); t = setTimeout(sweep, 700); }
  function start(){
    sweep(); setTimeout(sweep, 1500); setTimeout(sweep, 4000); setTimeout(sweep, 9000); setTimeout(report, 6000); for (var q = 1; q <= 15; q++) setTimeout(sweep, 9000 + q * 3000);
    try { new MutationObserver(later).observe(document.documentElement, {childList:true, subtree:true}); } catch(x){}
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', start); else start();
  window.addEventListener('load', function(){ setTimeout(sweep, 600); });
})();
"""#

    /// Зсув сторінки на висоту панелі браузера (iOS 26+): вміст починається під панеллю й заходить під неї при прокрутці,
    /// фіксовані та липкі шапки сайтів зсуваються вниз на ту саму висоту. h = 0 повертає все як було.
    static func barShift(_ h: CGFloat) -> String { "window.__mxBarInit=\(Int(h));" + barShiftBody }
    static let barShiftBody = #"""
(function(){
  var H0 = window.__mxBarInit || 0;
  if (window.__mxbar) { window.__mxbar.set(H0); return; }
  var H = H0, STYLE = 'mx-bar-style', shifted = [], queue = [], timer = 0;
  function skip(e){ try { return !!(e.closest && e.closest('[data-mxfs],video,.html5-video-player,#movie_player')); } catch(x){ return false; } }
  function scrollingAncestor(e){
    for (var p = e.parentElement; p && p !== document.body && p !== document.documentElement; p = p.parentElement) {
      if (/(auto|scroll)/.test(getComputedStyle(p).overflowY)) return true;
    }
    return false;
  }
  function css(){
    var s = document.getElementById(STYLE);
    var b = document.getElementById('mx-bar-blur');
    if (!H) { if (s) s.remove(); if (b) b.remove(); return; }
    if (!b) { b = document.createElement('div'); b.id = 'mx-bar-blur'; (document.documentElement).appendChild(b); }
    b.style.cssText = 'position:fixed;top:0;left:0;right:0;height:' + H + 'px;z-index:2147483647;pointer-events:none;background:rgba(15,15,15,.72);-webkit-backdrop-filter:blur(40px) saturate(1.8);backdrop-filter:blur(40px) saturate(1.8);margin:0;padding:0;border:0;transform:none';
    if (!s) { s = document.createElement('style'); s.id = STYLE; (document.head || document.documentElement).appendChild(s); }
    s.textContent = 'html{padding-top:' + H + 'px !important;scroll-padding-top:' + H + 'px !important;box-sizing:border-box !important}';
  }
  function apply(e){
    if (e.__mxk === 'f') e.style.setProperty('margin-top', (e.__mxo + H) + 'px', 'important');
    else if (e.__mxk === 's') e.style.setProperty('top', (e.__mxo + H) + 'px', 'important');
  }
  function unshift(e){
    try {
      if (e.__mxk === 'f') e.style.removeProperty('margin-top'); else if (e.__mxk === 's') e.style.removeProperty('top');
      e.__mxk = undefined; e.__mxo = undefined;
    } catch(x){}
  }
  function check(e){
    try {
      if (!e || e.nodeType !== 1 || e.id === 'mx-bar-blur') return;
      var cs = getComputedStyle(e), pos = cs.position;
      if (pos !== 'fixed' && pos !== 'sticky') { if (e.__mxk) unshift(e); return; }
      if (e.__mxk) { apply(e); return; }
      if (!H || skip(e)) return;
      var top = parseFloat(cs.top); if (isNaN(top) || top > 120) return;
      if (pos === 'fixed') { e.__mxk = 'f'; e.__mxo = parseFloat(cs.marginTop) || 0; }
      else { if (scrollingAncestor(e)) return; e.__mxk = 's'; e.__mxo = top; }
      shifted.push(e); apply(e);
    } catch(x){}
  }
  function scanAll(root){
    try {
      var list = (root || document).querySelectorAll('*'), i = 0;
      (function chunk(){ var n = 0; while (i < list.length && n < 600) { check(list[i++]); n++; } if (i < list.length) setTimeout(chunk, 16); })();
    } catch(x){}
  }
  function reapply(){
    shifted = shifted.filter(function(e){ return e.isConnected && e.__mxk; });
    shifted.forEach(function(e){ if (!H) unshift(e); else apply(e); });
    if (!H) shifted = [];
  }
  function set(h){ H = h || 0; css(); reapply(); if (H) scanAll(); }
  function flush(){
    timer = 0; var q = queue; queue = [];
    q.forEach(function(e){ if (e.isConnected) { check(e); if (e.querySelectorAll && e.children.length < 200) { var d = e.querySelectorAll('*'); for (var i = 0; i < d.length && i < 400; i++) check(d[i]); } } });
  }
  function schedule(e){ queue.push(e); if (!timer) timer = setTimeout(flush, 250); }
  window.__mxbar = { set: set };
  function start(){
    css(); if (H) scanAll();
    try {
      new MutationObserver(function(ms){
        if (!H) return;
        ms.forEach(function(m){ if (m.type === 'childList') m.addedNodes.forEach(function(n){ if (n.nodeType === 1) schedule(n); }); else if (m.target) schedule(m.target); });
      }).observe(document.documentElement, { childList: true, subtree: true, attributes: true, attributeFilter: ['class'] });
    } catch(x){}
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', start); else start();
  css();
  window.addEventListener('load', function(){ if (H) setTimeout(scanAll, 500); });
})();
"""#

    static let videoProbe = #"""
(function(){
  if (window.__mxvp) return; window.__mxvp = true;
  var seen = {}, net = [];
  function kind(u){
    if (!u) return 'порожньо';
    if (u.indexOf('blob:')===0) return 'blob (MSE, потік збирає сторінка)';
    if (u.indexOf('data:')===0) return 'data';
    try { var a = new URL(u, location.href); var m = a.pathname.match(/\.(m3u8|mpd|mp4|webm|m4v|mov|ts)(?=$|\/)/i); return (m ? m[1].toLowerCase() : 'без розширення') + ' @' + a.host; } catch(e){ return 'невідомо'; }
  }
  function note(u){ try { if (/\.(m3u8|mpd|mp4|webm)(\?|$|\/)/i.test(u) && net.length < 4) net.push(kind(u)); } catch(e){} }
  try { var xo = XMLHttpRequest.prototype.open; XMLHttpRequest.prototype.open = function(m,u){ try { note(String(u)); } catch(e){} return xo.apply(this, arguments); }; } catch(e){}
  try { var fo = window.fetch; window.fetch = function(i){ try { note(typeof i==='string' ? i : (i && i.url)); } catch(e){} return fo.apply(this, arguments); }; } catch(e){}
  function report(v){
    try {
      var id = (v.currentSrc||'') + '|' + (v.src||'');
      if (seen[id] || !(v.currentSrc || v.src)) return; seen[id] = 1;
      var srcs = v.querySelectorAll('source').length;
      var msg = location.host + (window.parent!==window?' [iframe]':'') + ': video=' + kind(v.currentSrc||v.src) + (srcs?(', source×'+srcs):'') + (net.length?(', запити: '+net.join('; ')):'') + ', ' + Math.round(v.videoWidth)+'x'+Math.round(v.videoHeight);
      window.webkit.messageHandlers.mxvid.postMessage(msg);
    } catch(e){}
  }
  ['loadedmetadata','playing'].forEach(function(n){ document.addEventListener(n, function(e){ if (e.target && e.target.tagName==='VIDEO') report(e.target); }, true); });
})();
"""#
}
