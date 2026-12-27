// Fills every {{key}} on the page with the chosen language, then starts the page's own scripts.
// The texts come from locales/<language>.json through the client script.
'use strict';

window.LOCALE = window.LOCALE || null;

function tr(key, ...values) {
  const text = window.LOCALE?.[key] ?? key;
  let i = 0;
  return values.length ? text.replace(/%s/g, () => values[i++] ?? '') : text;
}

(async () => {
  const scripts = document.currentScript?.dataset.then.split(' ') ?? [];
  while (!window.LOCALE) {
    try {
      const answer = await fetch(`https://${GetParentResourceName()}/locale`, { method: 'POST', body: '{}' });
      const texts = await answer.json();
      if (texts && Object.keys(texts).length) window.LOCALE = texts;
    } catch { /* the client script is not ready yet */ }
    if (!window.LOCALE) await new Promise((next) => { setTimeout(next, 150); });
  }

  document.documentElement.lang = tr('language');
  const fill = (text) => text.replace(/{{([\w.]+)}}/g, (_, key) => tr(key));
  const walker = document.createTreeWalker(document.body, NodeFilter.SHOW_ELEMENT | NodeFilter.SHOW_TEXT);
  while (walker.nextNode()) {
    const node = walker.currentNode;
    if (node.nodeType === Node.TEXT_NODE) {
      if (node.data.includes('{{')) node.data = fill(node.data);
    } else {
      for (const attribute of node.attributes) if (attribute.value.includes('{{')) attribute.value = fill(attribute.value);
    }
  }

  for (const source of scripts) {
    await new Promise((next) => {
      const script = document.createElement('script');
      script.src = source;
      script.onload = next;
      document.body.append(script);
    });
  }
})();
