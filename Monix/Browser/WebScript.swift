import Foundation

/// JS, що вводиться у кожну сторінку: синтетичні події миші/клавіатури для курсора з трекпада.
enum WebScript {
    static let source = #"""
(function(){
  if (window.__monix) return;
  var M = { down:false, start:null, lastClick:0, lastX:0, lastY:0 };
  function at(x,y){ return document.elementFromPoint(x,y) || document.body; }
  function ev(t,x,y,b,extra){
    var el = at(x,y);
    var o = {bubbles:true,cancelable:true,view:window,clientX:x,clientY:y,button:b||0,buttons:M.down?1:0,detail:1};
    if (extra) for (var k in extra) o[k]=extra[k];
    el.dispatchEvent(new MouseEvent(t,o));
    return el;
  }
  function caret(x,y){ return document.caretRangeFromPoint ? document.caretRangeFromPoint(x,y) : null; }
  function isText(el){ return el && ((el.tagName==='INPUT'&&!/^(button|submit|checkbox|radio|file|image|reset|range|color)$/.test(el.type))||el.tagName==='TEXTAREA'); }
  function editable(el){ return isText(el) || (el && el.isContentEditable); }
  M.move = function(x,y){
    ev('mousemove',x,y,0);
    if (M.down && M.start){
      var r = caret(x,y);
      if (r) window.getSelection().setBaseAndExtent(M.start.startContainer,M.start.startOffset,r.startContainer,r.startOffset);
    }
  };
  M.mousedown = function(x,y){
    M.down = true; M.start = caret(x,y);
    var el = ev('mousedown',x,y,0);
    var a = document.activeElement;
    if (!isText(el) && !(el && el.isContentEditable)) { try{ if (a && a!==document.body) a.blur(); }catch(e){} window.getSelection().removeAllRanges(); }
    var f = el; while (f && f!==document.body && !(f.tabIndex>=0 || editable(f))) f = f.parentElement;
    if (f && f!==document.body) { try { var was = (document.activeElement===f); f.focus(); if (isText(f) && !was) { var n=f.value.length; f.setSelectionRange(n,n);} } catch(e){} }
  };
  M.mouseup = function(x,y){ ev('mouseup',x,y,0); M.down=false; };
  M.click = function(x,y,b){
    if (b===2){ ev('mousedown',x,y,2); ev('mouseup',x,y,2); ev('contextmenu',x,y,2); return; }
    var now = Date.now(), dbl = (now-M.lastClick<350 && Math.abs(x-M.lastX)<6 && Math.abs(y-M.lastY)<6);
    M.mousedown(x,y); ev('mouseup',x,y,0); M.down=false;
    var el = ev('click',x,y,0);
    if (dbl){
      ev('dblclick',x,y,0,{detail:2});
      var s = window.getSelection();
      if (s.modify && !isText(el)) { s.removeAllRanges(); var r=caret(x,y); if(r){ s.addRange(r); s.modify('move','backward','word'); s.modify('extend','forward','word'); } }
      else if (isText(el)) { try{ el.select(); }catch(e){} }
    }
    M.lastClick = now; M.lastX=x; M.lastY=y;
  };
  M.scroll = function(x,y,dx,dy){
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
  // Екран фіксованого розміру й DPR = 1: сайти не рендеряться в ×2/×3, навіть якщо зовнішній екран «ретіна».
  function scr(n, i){ try { Object.defineProperty(Screen.prototype, n, {get:function(){ var s = window.__mxScreen || [1920,1080]; return s[i]; }, configurable:true}); } catch(e){} }
  scr('width',0); scr('availWidth',0); scr('height',1); scr('availHeight',1);
  try { Object.defineProperty(window,'devicePixelRatio',{get:function(){return 1;}, configurable:true}); } catch(e){}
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
  var cur = null, anc = [], timer = 0, st = null;
  function css(){
    if (st && st.isConnected) return;
    st = document.createElement('style');
    st.textContent =
      '.__mxfs{position:fixed!important;left:0!important;top:0!important;right:0!important;bottom:0!important;width:100%!important;height:100%!important;max-width:none!important;max-height:none!important;min-width:0!important;min-height:0!important;margin:0!important;padding:0!important;z-index:2147483647!important;background:#000!important;transform:none!important;translate:none!important;inset:0!important;box-sizing:border-box!important;}' +
      '.__mxfs-a{transform:none!important;translate:none!important;filter:none!important;backdrop-filter:none!important;perspective:none!important;contain:none!important;will-change:auto!important;clip-path:none!important;overflow:visible!important;z-index:auto!important;}' +
      'html.__mxfs-h,html.__mxfs-h body{overflow:hidden!important;}';
    (document.head || document.documentElement).appendChild(st);
  }
  function fire(el){
    ['fullscreenchange','webkitfullscreenchange'].forEach(function(n){
      try { if (el) el.dispatchEvent(new Event(n,{bubbles:true})); } catch(e){}
      try { document.dispatchEvent(new Event(n,{bubbles:true})); } catch(e){}
    });
  }
  function settle(el){
    clearTimeout(timer);
    window.dispatchEvent(new Event('resize'));
    timer = setTimeout(function(){
      window.dispatchEvent(new Event('resize'));
      fire(el);
      setTimeout(function(){ window.dispatchEvent(new Event('resize')); }, 250);
    }, 100);
  }
  function enter(){
    var el = (this && this.nodeType === 1) ? this : document.documentElement;
    if (cur === el) return Promise.resolve();
    if (cur) unwind(false);
    css();
    cur = el; anc = [];
    for (var p = el.parentElement; p; p = p.parentElement) { p.classList.add('__mxfs-a'); anc.push(p); }
    el.classList.add('__mxfs');
    document.documentElement.classList.add('__mxfs-h');
    settle(el);
    return Promise.resolve();
  }
  function unwind(notify){
    var el = cur; if (!el) return;
    cur = null;
    el.classList.remove('__mxfs');
    anc.forEach(function(p){ p.classList.remove('__mxfs-a'); }); anc = [];
    document.documentElement.classList.remove('__mxfs-h');
    if (notify) settle(el);
  }
  function leave(){ unwind(true); return Promise.resolve(); }
  function def(o, n, g){ try { Object.defineProperty(o, n, {get:g, configurable:true}); } catch(e){} }
  var E = Element.prototype, D = Document.prototype;
  ['requestFullscreen','webkitRequestFullscreen','webkitRequestFullScreen'].forEach(function(n){ try { E[n] = enter; } catch(e){} });
  ['exitFullscreen','webkitExitFullscreen','webkitCancelFullScreen'].forEach(function(n){ try { D[n] = leave; } catch(e){} });
  def(D,'fullscreenEnabled',function(){return true;});
  def(D,'webkitFullscreenEnabled',function(){return true;});
  def(D,'fullscreenElement',function(){return cur;});
  def(D,'webkitFullscreenElement',function(){return cur;});
  def(D,'webkitCurrentFullScreenElement',function(){return cur;});
  def(D,'webkitIsFullScreen',function(){return !!cur;});
  def(D,'fullscreen',function(){return !!cur;});
  window.__monixFsExit = leave;
  ['pushState','replaceState'].forEach(function(n){
    var o = history[n]; if (!o) return;
    history[n] = function(){ var r = o.apply(this, arguments); if (cur) leave(); return r; };
  });
  window.addEventListener('popstate', function(){ if (cur) leave(); });
})();
"""#
}
