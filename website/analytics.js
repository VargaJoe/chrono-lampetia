// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0
'use strict';

(() => {
  const script = document.currentScript;
  const panel = document.getElementById('analytics-consent');
  const preferences = document.getElementById('cookie-preferences');
  if (!script || !panel || !preferences) return;
  const {measurementId, origins, lang, version} = JSON.parse(script.dataset.config);
  const ownOrigins = Object.values(origins);
  const path = location.pathname;
  const root = path === '/' || path === '/index.html';
  const languagePath = [`/${lang}`, `/${lang}/`, `/${lang}/index.html`].includes(path);
  if (!ownOrigins.includes(location.origin) || document.documentElement.lang !== lang ||
      !(root ? location.origin === origins[lang] : languagePath)) return;

  const consent = window.VJConsent;
  if (!consent) return;
  const transferKey = 'vj_consent';
  const appName = 'lampetia';
  const disableKey = 'ga-disable-' + measurementId;
  const denied = {
    analytics_storage: 'denied',
    ad_storage: 'denied',
    ad_user_data: 'denied',
    ad_personalization: 'denied',
  };
  let active = false;
  let initialized = false;
  let openedFromFooter = false;
  const choices = panel.querySelectorAll('[data-consent]');

  let referrer;
  try { referrer = new URL(document.referrer); } catch { /* Empty or invalid referrer. */ }
  const incoming = new URL(location.href);
  const signals = incoming.searchParams.getAll(transferKey);
  if (signals.length) {
    incoming.searchParams.delete(transferKey);
    try {
      // Keep Google's incoming linker available for the consented tag.
      history.replaceState(history.state, '', incoming);
    } catch { /* A legacy URL marker never grants permission. */ }
  }

  window.dataLayer = window.dataLayer || [];
  function gtag() { window.dataLayer.push(arguments); }
  window.gtag = gtag;
  gtag('consent', 'default', denied);

  function grant() {
    if (active) return;
    active = true;
    window[disableKey] = false;
    gtag('consent', 'update', {...denied, analytics_storage: 'granted'});
    if (initialized) return;
    initialized = true;

    const page = {
      page_location: location.origin + (root ? '/' : `/${lang}/`),
      page_title: 'Chrono Lampetia',
      page_referrer: referrer && ['http:', 'https:'].includes(referrer.protocol) ? referrer.origin + '/' : '',
      app_name: appName,
      lang,
    };
    gtag('set', 'ads_data_redaction', true);
    gtag('set', 'url_passthrough', false);
    gtag('set', 'linker', {
      domains: ownOrigins.map(origin => new URL(origin).hostname),
      accept_incoming: true,
      decorate_forms: false,
    });
    // The global guard must precede js as well as the per-stream config.
    gtag('set', {send_page_view: false});
    gtag('js', new Date());
    gtag('config', measurementId, {
      ...page, send_page_view: false,
      allow_google_signals: false, allow_ad_personalization_signals: false,
    });
    gtag('event', 'page_view', {send_to: measurementId, ...page});

    const tag = document.createElement('script');
    tag.async = true;
    tag.referrerPolicy = 'no-referrer';
    tag.src = 'https://www.googletagmanager.com/gtag/js?id=' + encodeURIComponent(measurementId);
    document.head.append(tag);
  }

  function decline() {
    window[disableKey] = true;
    if (active) gtag('consent', 'update', denied);
    active = false;
    clearAnalyticsCookies();
    // A prior open-in-new-tab activation can leave a decorated link on this page.
    document.querySelectorAll('a[data-language]').forEach(updateLanguageLink);
  }

  function clearAnalyticsCookies() {
    const parent = location.hostname.endsWith('.vargajoe.hu') ? 'vargajoe.hu' : 'vargajoe.eu';
    const domains = ['', location.hostname, '.' + location.hostname, '.' + parent];
    let visible;
    try { visible = document.cookie.split(';'); } catch { return; }
    for (const part of visible) {
      const name = part.trim().split('=')[0];
      if (!/^_(?:ga(?:_|$)|gid$|gat(?:_|$))/.test(name)) continue;
      for (const domain of domains) {
        try { document.cookie = name + '=; Path=/; Max-Age=0; Secure; SameSite=Lax' +
          (domain ? '; Domain=' + domain : ''); } catch { /* Revocation still applies if cookie access is blocked. */ }
      }
    }
  }

  function applyChoice(choice) {
    if (choice === 'granted') grant();
    else decline();
    choices.forEach(button => button.setAttribute('aria-pressed', String(button.dataset.consent === choice)));
    panel.hidden = choice === 'granted' || choice === 'denied';
  }

  function saveChoice(choice) {
    consent.set(choice);
  }

  function closePanel() {
    panel.hidden = true;
    if (openedFromFooter) preferences.focus({preventScroll: true});
    openedFromFooter = false;
  }

  preferences.addEventListener('click', event => {
    event.preventDefault();
    consent.get();
    openedFromFooter = true;
    panel.hidden = false;
    document.getElementById('analytics-consent-title').focus();
  });
  choices.forEach(button => {
    button.addEventListener('click', () => {
      saveChoice(button.dataset.consent);
      if (consent.get() !== null) closePanel();
    });
  });
  panel.querySelector('[data-consent-close]').addEventListener('click', closePanel);
  panel.addEventListener('keydown', event => {
    if (event.key === 'Escape') closePanel();
  });
  panel.querySelector('a').addEventListener('click', () => {
    openedFromFooter = false;
    closePanel();
  });
  preferences.hidden = false;
  consent.subscribe(applyChoice);
  applyChoice(consent.get());

  function updateLanguageLink(anchor) {
    const destination = new URL(anchor.href);
    destination.searchParams.delete(transferKey);
    if (anchor.href !== destination.href) anchor.href = destination.href;
  }

  function clicked(event) {
    consent.get();
    if (event.defaultPrevented || (event.type === 'auxclick' && event.button !== 1)) return;
    const anchor = event.target instanceof Element &&
      event.target.closest('a[href][data-language], a[href][data-download], a[href][data-outbound]');
    if (!anchor || anchor.getAttribute('aria-disabled') === 'true') return;
    if (anchor.hasAttribute('data-language')) {
      // Old language URLs cannot carry permission between .hu and .eu.
      updateLanguageLink(anchor);
      return;
    }
    const destination = new URL(anchor.href);
    if (!active || destination.protocol !== 'https:') return;
    const platform = anchor.dataset.download;
    const params = {send_to: measurementId, app_name: appName, lang, link_host: destination.hostname};
    if (['android', 'windows', 'notices', 'source', 'checksums', 'provenance'].includes(platform)) {
      if (platform === 'android' || platform === 'windows') Object.assign(params, {platform, version});
      gtag('event', 'download_click', params);
    } else if (anchor.hasAttribute('data-outbound') && !ownOrigins.includes(destination.origin)) {
      gtag('event', 'outbound_click', params);
    }
  }

  document.addEventListener('click', clicked);
  document.addEventListener('auxclick', clicked);
})();
