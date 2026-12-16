// Copyright (c) 2025-2026 VargaJoe
// SPDX-License-Identifier: LicenseRef-Chrono-Lampetia-1.0
// Actual shipped common module and adapter, synthetic DOM/cookies, no network.
import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import {test} from 'node:test';
import {CookieJar, consentBrowser} from './test-helpers/consent-browser.mjs';

const core = await readFile(new URL('./consent.js', import.meta.url), 'utf8');
const adapter = await readFile(new URL('./analytics.js', import.meta.url), 'utf8');
const origins = {en:'https://lampetia.vargajoe.eu', hu:'https://lampetia.vargajoe.hu'};
const now = Date.parse('2026-11-26T00:00:00Z');

class Anchor {
  constructor(href, attributes = {}) {
    this.href = href;
    this.attributes = attributes;
    this.dataset = Object.fromEntries(Object.entries(attributes).filter(([key]) => key.startsWith('data-'))
      .map(([key, value]) => [key.slice(5), value]));
  }
  hasAttribute(key) { return Object.hasOwn(this.attributes, key); }
  getAttribute(key) { return this.attributes[key]; }
  closest() { return this; }
}

function browser({lang = 'en', url = origins[lang] + '/', jar = new CookieJar(), legacy,
  cookiesBlocked = false, documentLang = lang} = {}) {
  const storage = new Map(legacy === undefined ? [] : [['vj_analytics_consent', legacy]]);
  let document;
  function control(attributes = {}) {
    const handlers = new Map();
    return {dataset:{consent:attributes['data-consent']}, hidden:true,
      setAttribute(key, value) { attributes[key] = value; },
      getAttribute(key) { return attributes[key]; },
      addEventListener(type, fn) { handlers.set(type, [...(handlers.get(type) || []), fn]); },
      emit(type, event = {}) { for (const fn of handlers.get(type) || []) fn(event); },
      focus() { document.activeElement = this; }};
  }
  const choices = [control({'data-consent':'granted'}), control({'data-consent':'denied'})];
  const preferences = control(), heading = control(), close = control(), privacy = control();
  const panel = control();
  panel.querySelectorAll = () => choices;
  panel.querySelector = selector => selector === 'a' ? privacy : close;
  const appended = [], languageLinks = [];
  jar.blocked = cookiesBlocked;
  const b = consentBrowser(core, {url, jar, storage, now, document:{
    currentScript:{dataset:{config:JSON.stringify({measurementId:'G-SYNTH01', origins, lang, version:'1.0.0-alpha.2+6'})}},
    documentElement:{lang:documentLang},
    referrer:'https://outside.example.test/private?secret=fixture#private',
    getElementById(id) { return {'analytics-consent':panel, 'cookie-preferences':preferences,
      'analytics-consent-title':heading}[id]; },
    querySelectorAll() { return languageLinks; },
    createElement() { return {}; },
    head:{append(tag) { appended.push(tag); }},
  }});
  document = b.document;
  b.context.Element = Anchor;
  b.context.history = {state:{keep:true}, replaceState(state, title, destination) {
    b.location.href = new URL(destination, b.location.href).href;
  }};
  b.run(adapter);
  const commands = () => Array.from(b.window.dataLayer || [], args => JSON.parse(JSON.stringify(Array.from(args))));
  return {...b, appended, panel, preferences, choices, heading, languageLinks, commands,
    accept() { choices[0].emit('click'); }, decline() { choices[1].emit('click'); },
    click(anchor, type = 'click') { b.emit(type, {target:anchor, type, button:type === 'auxclick' ? 1 : 0}); },
    events: name => commands().filter(command => command[0] === 'event' && (!name || command[1] === name)),
  };
}

test('no Google before choice; one sanitized view; accessible settings and exact click metadata', () => {
  const b = browser({url:origins.en + '/?token=private#private'});
  assert.equal(b.appended.length, 0);
  assert.equal(b.panel.hidden, false);
  b.accept();
  assert.equal(b.appended.length, 1);
  assert.equal(b.events('page_view').length, 1);
  assert.deepEqual(b.events('page_view')[0][2], {send_to:'G-SYNTH01', page_location:origins.en + '/',
    page_title:'Chrono Lampetia', page_referrer:'https://outside.example.test/', app_name:'lampetia', lang:'en'});
  b.preferences.emit('click', {preventDefault() {}});
  assert.equal(b.document.activeElement, b.heading);
  assert.equal(b.panel.hidden, false);
  b.accept();
  assert.equal(b.panel.hidden, true);
  assert.equal(b.document.activeElement, b.preferences);
  assert.equal(b.events('page_view').length, 1);
  b.click(new Anchor('https://mega.nz/file/private#secret', {'data-download':'android'}), 'auxclick');
  assert.deepEqual(b.events('download_click')[0][2], {send_to:'G-SYNTH01', app_name:'lampetia',
    lang:'en', link_host:'mega.nz', platform:'android', version:'1.0.0-alpha.2+6'});
  b.click(new Anchor('https://mega.nz/file/source#secret', {'data-download':'source'}));
  assert.deepEqual(b.events('download_click')[1][2], {send_to:'G-SYNTH01', app_name:'lampetia',
    lang:'en', link_host:'mega.nz'});
  b.click(new Anchor('https://outside.example.test/path?private#secret', {'data-outbound':''}));
  assert.deepEqual(b.events('outbound_click')[0][2], {send_to:'G-SYNTH01', app_name:'lampetia', lang:'en', link_host:'outside.example.test'});
  assert.ok(b.commands().filter(command => command[0] === 'consent').every(command => command[2].ad_storage === 'denied'));
});

test('same-parent sharing, migration precedence and separate TLD decisions ignore URL grants', () => {
  const jar = new CookieJar();
  const peer = consentBrowser(core, {url:'https://vargajoe.eu/', jar, now});
  peer.api.set('denied');
  const b = browser({jar, legacy:'granted'});
  assert.equal(b.api.get(), 'denied');
  assert.equal(b.storage.has('vj_analytics_consent'), false);
  assert.equal(b.appended.length, 0);
  const hu = browser({jar, lang:'hu', url:origins.hu + '/?vj_consent=granted&_gl=keep&source=fixture#downloads'});
  assert.equal(hu.api.get(), null);
  assert.equal(hu.appended.length, 0);
  assert.equal(hu.location.href, origins.hu + '/?_gl=keep&source=fixture#downloads');
  hu.decline();
  const revisit = browser({jar, lang:'hu', url:origins.hu + '/?vj_consent=granted'});
  assert.equal(revisit.api.get(), 'denied');
  assert.equal(revisit.appended.length, 0);
  const link = new Anchor(origins.hu + '/?vj_consent=granted&_gl=keep#privacy', {'data-language':'hu'});
  b.click(link);
  assert.equal(link.href, origins.hu + '/?_gl=keep#privacy');
  assert.equal(b.events().length, 0);
});

test('sibling withdrawal stops next interaction, clears GA cookies and synchronizes focus/poll', () => {
  const b = browser({legacy:'granted'});
  const peer = consentBrowser(core, {url:'https://crossamp.vargajoe.eu/', jar:b.jar, now});
  b.document.cookie = '_ga=SYNTHETIC; Domain=.vargajoe.eu; Path=/; Secure';
  peer.api.set('denied');
  b.click(new Anchor('https://mega.nz/file/private#secret', {'data-download':'windows'}));
  assert.equal(b.events('download_click').length, 0);
  assert.equal(b.window['ga-disable-G-SYNTH01'], true);
  assert.equal(b.jar.entries.some(cookie => cookie.name === '_ga'), false);
  peer.api.set('granted');
  b.emit('focus', {}, 'window:');
  assert.equal(b.window['ga-disable-G-SYNTH01'], false);
  assert.equal(b.events('page_view').length, 1);
  peer.api.set('denied');
  b.advance(1000);
  assert.equal(b.window['ga-disable-G-SYNTH01'], true);
  assert.equal(b.choices[1].getAttribute('aria-pressed'), 'true');
});

test('blocked cookies cannot persist grant and denial still stops this page', () => {
  const b = browser({cookiesBlocked:true});
  b.accept();
  assert.equal(b.api.get(), null);
  assert.equal(b.panel.hidden, false);
  assert.equal(b.appended.length, 0);
  b.decline();
  assert.equal(b.api.get(), 'denied');
  assert.equal(b.panel.hidden, true);
});

test('preview, local, private paths and wrong document language stay lazy', () => {
  for (const options of [{url:'https://lampetia.netlify.app/'}, {url:'http://localhost:8000/'},
    {url:origins.en + '/private'}, {url:origins.en + ':8443/'}, {documentLang:'hu'}]) {
    const b = browser({...options, legacy:'granted'});
    assert.equal(b.appended.length, 0);
    assert.equal(b.window.dataLayer, undefined);
    assert.equal(b.preferences.hidden, true);
    assert.equal(b.storage.get('vj_analytics_consent'), 'granted');
    assert.equal(b.jar.writes.length, 0);
  }
});
