// The Mac's own browser tab, driven from the phone: screenshots, taps,
// scrolls and typing, through cmux's browser.* socket methods.

import fs from 'node:fs';
import { httpError, num } from './http-errors.mjs';

function browserScript(body) {
  return `(()=>{try{${body}}catch(e){return JSON.stringify({error:String(e)})}})()`;
}

/** Actions on a browser surface, run through [cmux] (method, params, timeoutMs). */
export function macBrowser(cmux) {
  async function browserEval(surfaceId, body) {
    const r = await cmux(
      'browser.eval',
      { surface_id: surfaceId, script: browserScript(body) },
      10000,
    );
    if (typeof r?.value === 'string') {
      try {
        return JSON.parse(r.value);
      } catch {
        return r.value;
      }
    }
    return r?.value ?? null;
  }

  async function browserShot(surfaceId) {
    const [shot, metrics] = await Promise.all([
      cmux('browser.screenshot', { surface_id: surfaceId }, 15000),
      browserEval(
        surfaceId,
        'return JSON.stringify({w:innerWidth,h:innerHeight,dpr:devicePixelRatio,sx:scrollX,sy:scrollY,title:document.title,url:location.href})',
      ).catch(() => null),
    ]);
    // cmux writes each screenshot to a temp file too; remove ours so polling doesn't pile them up.
    if (shot?.path && /cmux-browser-screenshots/.test(shot.path))
      fs.rm(shot.path, { force: true }, () => {});
    let url = metrics?.url || null;
    if (!url) {
      try {
        url = (await cmux('browser.url.get', { surface_id: surfaceId }))?.url ?? null;
      } catch {
        /* ignore */
      }
    }
    return {
      png_base64: shot?.png_base64 ?? null,
      url,
      title: metrics?.title ?? null,
      css_width: metrics?.w ?? null,
      css_height: metrics?.h ?? null,
      device_pixel_ratio: metrics?.dpr ?? null,
    };
  }

  async function browserTap(surfaceId, x, y) {
    x = num(x, 'x');
    y = num(y, 'y');
    return browserEval(
      surfaceId,
      `const e=document.elementFromPoint(${x},${y});if(!e)return JSON.stringify({hit:null});` +
        `const t=e.closest('a,button,input,textarea,select,label,summary,[role=button],[onclick],[tabindex]')||e;` +
        `if(t.focus)t.focus();t.click();return JSON.stringify({hit:t.tagName})`,
    );
  }

  async function browserScroll(surfaceId, dx, dy) {
    dx = num(dx ?? 0, 'dx');
    dy = num(dy ?? 0, 'dy');
    return browserEval(
      surfaceId,
      `scrollBy(${dx},${dy});return JSON.stringify({sx:scrollX,sy:scrollY})`,
    );
  }

  async function browserType(surfaceId, text) {
    if (typeof text !== 'string') throw httpError(400, 'text required');
    const t = JSON.stringify(text);
    return browserEval(
      surfaceId,
      `const e=document.activeElement;if(!e||e===document.body)return JSON.stringify({typed:false});` +
        `if(e.isContentEditable){document.execCommand('insertText',false,${t});}` +
        `else if('value' in e){const s=e.selectionStart??e.value.length,en=e.selectionEnd??e.value.length;` +
        `e.value=e.value.slice(0,s)+${t}+e.value.slice(en);e.selectionStart=e.selectionEnd=s+${t}.length;` +
        `e.dispatchEvent(new Event('input',{bubbles:true}));}` +
        `return JSON.stringify({typed:true})`,
    );
  }

  /** Runs POST /browser/{action} on the surface [sid]. */
  return function action(p, sid, body) {
    switch (p) {
      case '/browser/shot':
        return browserShot(sid);
      case '/browser/tap':
        return browserTap(sid, body.x, body.y);
      case '/browser/scroll':
        return browserScroll(sid, body.dx, body.dy);
      case '/browser/type':
        return browserType(sid, body.text);
      default:
        throw httpError(404, 'unknown browser action');
    }
  };
}
