// MacAMP's phone remote: what is on the screen, and what its keys do.
//
// The Mac tells the whole state every time something changes (`take`), and everything visible
// is painted from it. A key shows at once what it is going to do and then tells the Mac; what
// the Mac says afterwards counts.
import {
  attribute, cassette, changeIcon, clock, cover, curve, fader, icon, lit, make, showCover, text, wave,
} from './parts.js';
import { Link, newest } from './link.js';

const page = document.documentElement;
const app = document.getElementById('app');
const HERTZ = ['32', '64', '125', '250', '500', '1k', '2k', '4k', '8k', '16k'];
const SHADES = { neon: '#060310', day: '#FAF4FA', tube: '#090504' };

let words = {};
let state = null;
let heardAt = 0;
/// How often the Mac has told its state; says whether a press was answered.
let told = 0;
let playlists = [];
let isConnected = false;

// ---------------------------------------------------------------- The state

const elapsed = () => {
  if (!state?.song) return 0;
  const since = state.isPlaying ? (performance.now() - heardAt) / 1000 : 0;
  return Math.min(state.duration || Infinity, state.elapsed + since);
};

function take(next) {
  // MacAMP was updated while this page stayed open. Its new self has a new page.
  if (state && state.version !== next.version) return location.reload();
  const before = state;
  state = next;
  heardAt = performance.now();
  if (page.dataset.look !== state.look) wear(state.look);
  paint();
  if (before?.listsVersion !== state.listsVersion) lists.changed();
  if (before?.queueVersion !== state.queueVersion || before?.repeats !== state.repeats) queue.changed();
}

/// Does something: `guess` is how things will stand when it is done.
async function act(command, guess) {
  if (guess && state) take({ ...state, elapsed: elapsed(), ...guess });
  const before = told;
  const { status } = await link.ask('do', command);
  if (status === 401) return false;
  if (status !== 200) {
    if (status) say(words.failed, 'close');
    else link.waver();
    refresh();
    return false;
  }
  // Normally the news is quicker than this. Without any, the guess may have been wrong.
  setTimeout(() => { if (told === before) refresh(); }, 1500);
  return true;
}

async function refresh() {
  const { status, body } = await link.ask('state');
  if (status === 200 && body) take(body);
}

function wear(look) {
  page.dataset.look = look;
  document.querySelector('meta[name=theme-color]').content = SHADES[look] ?? SHADES.neon;
  try { localStorage.setItem('look', look); } catch { /* Then it starts in the evening. */ }
}

// ---------------------------------------------------------------- Small things

const key = (name, label, press, kind = '') => make(
  'button', { class: `key ${kind}`, press }, name && icon(name, 20), make('span', { class: 'label', text: label }),
);
const bare = (name, label, press, size = 25) => make('button', { class: 'bare', 'aria-label': label, press }, icon(name, size));

const saying = make('p', { class: 'say', role: 'status', hidden: true });
let quiet = 0;

function say(what, sign = 'check') {
  clearTimeout(quiet);
  saying.replaceChildren(icon(sign, 20), make('span', { text: what }));
  saying.hidden = false;
  quiet = setTimeout(() => { saying.hidden = true; }, 2600);
}

/// A song in a list. `press` plays it.
function row(song, press, withLength = false) {
  const song_id = song.id ?? null;
  return make(
    'li', { class: 'row', 'data-song': song_id, 'data-key': song.key },
    make(
      'button', { class: 'go', press },
      cover(song_id === null ? null : `/api/v1/cover?song=${song_id}`),
      make('span', { class: 'what' }, make('b', { text: song.title }), make('span', { class: 'who', text: song.artist ?? '' })),
      make('span', { class: 'meter', 'aria-hidden': 'true' }, make('i'), make('i'), make('i'), make('i')),
    ),
    withLength
      ? make('span', { class: 'length', text: song.seconds ? clock(song.seconds) : '' })
      : song_id !== null && make('button', { class: 'bare', 'aria-label': `${words.add}: ${song.title}`, press: () => sheet.open(song) }, icon('plus')) || null,
  );
}

function markRows() {
  const { id = null, key: entry = null } = state?.song ?? {};
  for (const element of app.querySelectorAll('.row')) {
    const isThis = element.dataset.key ? element.dataset.key === entry : id !== null && element.dataset.song === String(id);
    element.classList.toggle('on', isThis);
    attribute(element.firstChild, 'aria-current', isThis && 'true');
  }
}

// ---------------------------------------------------------------- Now

const now = (() => {
  let parts;

  function build() {
    const drawing = wave();
    const seeking = fader({
      label: words.place, max: 1, looks: [...drawing.parts, make('i', { class: 'hand' })],
      says: (value) => `${clock(value)} / ${clock(state?.duration)}`,
      moved: () => tick(),
      left: (to) => act({ do: 'seek', to }, { elapsed: to }),
    });
    parts = {
      drawing, seeking, waveOf: null,
      cover: make('span', { class: 'cover', role: 'img' }, icon('tape')),
      title: make('h1'), artist: make('span'), album: make('span', { class: 'album' }),
      time: make('span', { class: 'time', role: 'timer' }), format: make('span', { class: 'format' }), rest: make('span', { class: 'rest' }),
      add: bare('plus', words.add, () => state?.song && sheet.open(state.song)),
      heart: bare('heart', words.love, love),
      shuffle: key('shuffle', words.shuffle, () => act({ do: 'shuffle', on: !state.shuffle }, { shuffle: !state.shuffle }), 'shuffle'),
      repeat: key('repeat', words.repeat, () => {
        const to = { off: 'all', all: 'one', one: 'off' }[state.repeats] ?? 'off';
        act({ do: 'repeat', to }, { repeats: to });
      }, 'repeat'),
      keys: make('div', { class: 'keys', role: 'group', 'aria-label': words.lists }),
    };
    return make(
      'section', { class: 'view now' },
      make('div', { class: 'art' }, make('div', { class: 'stage' }, make('img', { class: 'amplifier', src: '/amplifier.webp', alt: '', loading: 'lazy', draggable: 'false' }), parts.cover)),
      make('div', { class: 'title' }, parts.title, make('p', {}, parts.artist, parts.album)),
      make('div', { class: 'actions' }, parts.add, parts.heart),
      make('div', { class: 'glass' }, make('div', { class: 'readout' }, parts.time, parts.format, parts.rest), make('div', { class: 'dial' }, seeking.element)),
      make('div', { class: 'modes' }, parts.shuffle, parts.repeat),
      parts.keys,
    );
  }

  function love() {
    const { song } = state;
    if (song?.id == null) return;
    const on = !song.isFavourite;
    act({ do: 'favourite', song: song.id, on }, { song: { ...song, isFavourite: on } });
  }

  function paint() {
    const { song, duration } = state;
    text(parts.title, song ? song.title : words.silent);
    text(parts.artist, song ? song.artist : words.silentHint);
    text(parts.album, song?.album ? (song.artist ? ', ' : '') + song.album : '');
    text(parts.format, song?.format);
    showCover(parts.cover, song?.hasCover ? `/api/v1/cover?key=${song.key}` : null);
    attribute(parts.cover, 'aria-label', song?.album ?? song?.title ?? words.silent);
    const isKnown = song?.id != null;
    parts.add.hidden = parts.heart.hidden = !isKnown;
    lit(parts.heart, !!song?.isFavourite);
    attribute(parts.heart, 'aria-label', song?.isFavourite ? words.unlove : words.love);
    lit(parts.shuffle, state.shuffle);
    lit(parts.repeat, state.repeats !== 'off');
    changeIcon(parts.repeat.querySelector('svg'), state.repeats === 'one' ? 'repeat-one' : 'repeat');
    text(parts.repeat.querySelector('.label'), state.repeats === 'one' ? words.repeatSong : words.repeat);
    parts.seeking.input.disabled = !song || !duration;
    if (parts.waveOf !== (song?.key ?? null)) readWave(song?.key ?? null);
    for (const element of parts.keys.children) lit(element, element.dataset.list === String(state.playlist));
    tick();
  }

  async function readWave(entry) {
    parts.waveOf = entry;
    parts.drawing.show(null);
    if (!entry) return;
    // Measuring a song the Mac never played takes it a while.
    const { status, body } = await link.ask(`wave?key=${entry}`, undefined, 60000);
    if (parts.waveOf !== entry) return;
    if (status === 200 && Array.isArray(body)) parts.drawing.show(body);
    else if (status === 0) parts.waveOf = undefined;
  }

  function tick() {
    if (!parts || !state) return;
    const whole = Math.ceil(state.duration || 0);
    parts.seeking.show(Math.floor(elapsed()), Math.max(1, whole));
    const at = parts.seeking.isHeld ? parts.seeking.value : elapsed();
    parts.drawing.past(whole ? Math.min(1, parts.seeking.value / whole) : 0);
    const shown = clock(at);
    if (parts.time.dataset.shows !== shown) {
      parts.time.dataset.shows = shown;
      parts.time.setAttribute('aria-label', shown);
      parts.time.replaceChildren(...[...shown].map((sign) => make('i', { class: sign === ':' ? 'colon' : 'digit', text: sign })));
    }
    text(parts.rest, state.song && state.duration ? `-${clock(state.duration - at)}` : '');
    text(plate.time, state.song ? clock(at) : '');
  }

  /// The listener's own keys first; the rest are the first playlists there are.
  function paintKeys() {
    const chosen = [...playlists.filter((list) => list.hasKey), ...playlists.filter((list) => !list.hasKey)].slice(0, 6);
    parts.keys.replaceChildren(...chosen.map((list) => make(
      'button', {
        class: 'key list', 'data-list': list.id, 'aria-label': `${words.play}: ${list.name}`,
        press: () => act({ do: 'playPlaylist', playlist: list.id }),
      },
      make('span', { class: 'label', text: list.name }), stripes(list.colours),
    )));
    parts.keys.hidden = !chosen.length;
    for (const element of parts.keys.children) lit(element, element.dataset.list === String(state?.playlist));
  }

  return { build, paint, paintKeys, tick };
})();

function stripes(colours) {
  const all = make('span', { class: 'stripes', 'aria-hidden': 'true' });
  for (const colour of colours) {
    const one = make('i');
    one.style.background = colour;
    all.append(one);
  }
  return all;
}

// ---------------------------------------------------------------- Up next

const queue = (() => {
  let list, isStale = true;

  const build = () => make('section', { class: 'view scroll next', hidden: true }, list = make('div'));

  async function load() {
    isStale = false;
    const { status, body } = await link.ask('queue');
    if (status !== 200) return void (isStale = true);
    const part = (heading, songs) => (songs.length ? [
      make('h2', { text: heading }),
      make('ul', {}, ...songs.map((song) => row(song, () => act({ do: 'jump', key: song.key }), true))),
    ] : []);
    const repeats = state?.repeats === 'one';
    const rest = repeats ? [] : body.following;
    const isEmpty = !body.queued.length && !rest.length;
    list.replaceChildren(
      ...part(words.queue, body.queued), ...part(body.heading ?? words.afterThat, rest),
      ...(repeats || isEmpty ? [make('p', { class: 'none', text: repeats ? words.repeatsSong : words.nothingNext })] : []),
    );
    markRows();
  }

  return {
    build,
    show() { if (isStale) load(); },
    changed() { isStale = true; if (tabs.shown === 'next') load(); },
  };
})();

// ---------------------------------------------------------------- Playlists

const lists = (() => {
  let shelf, one, view, opened = null;

  const build = () => (view = make('section', { class: 'view scroll lists', hidden: true }, shelf = make('ul', { class: 'shelf' }), one = make('div', { class: 'one', hidden: true })));

  async function load() {
    const { status, body } = await link.ask('playlists');
    if (status !== 200) return;
    playlists = body;
    shelf.replaceChildren(...playlists.map((list) => make(
      'li', { class: 'tape', 'data-list': list.id },
      make('button', { class: 'open', press: () => open(list.id) }, cassette(list.name, list.colours), make('b', { text: list.name }), make('span', { class: 'who', text: list.length })),
      make('button', { class: 'start', 'aria-label': `${words.play}: ${list.name}`, press: () => act({ do: 'playPlaylist', playlist: list.id }) }, icon('play', 19)),
    )));
    if (!playlists.length) shelf.replaceChildren(make('li', { class: 'none', text: words.noLists }));
    now.paintKeys();
    paint();
  }

  function paint() {
    for (const element of shelf.children) element.classList.toggle('on', element.dataset.list === String(state?.playlist));
  }

  async function open(id) {
    const { status, body } = await link.ask(`playlist?id=${id}`);
    if (status !== 200) return say(words.failed, 'close');
    opened = id;
    paintOne(body);
    shelf.hidden = true;
    one.hidden = false;
    view.scrollTop = 0;
  }

  function paintOne(list) {
    const known = playlists.find((other) => other.id === list.id);
    const songs = make('ul');
    const quick = make('button', { class: 'key quick', title: words.keyHint, press: () => choose(list.id, quick) }, make('i', { class: 'dot' }), make('span', { class: 'label', text: words.key }));
    lit(quick, !!known?.hasKey);
    const start = (shuffled) => act({ do: 'playPlaylist', playlist: list.id, shuffled });
    one.replaceChildren(
      make('div', { class: 'about' }, cassette(list.name, known?.colours ?? ['#F7CE62', '#F0714E', '#63201C']), make('div', {}, make('h1', { text: list.name }), make('p', { class: 'who', text: list.length }), quick)),
      make('div', { class: 'line' }, make('button', { class: 'key back', 'aria-label': words.allLists, press: close }, icon('back')), key('shuffle', words.shuffle, () => start(true)), key('play', words.play, () => start(false), 'main')),
      songs,
    );
    if (!list.songs.length) one.append(make('p', { class: 'none', text: words.noSongs }));
    fill(list, songs, 0);
  }

  /// Long playlists come in pieces.
  function fill(list, songs, start) {
    songs.append(...list.songs.map((song, place) => row(song, () => act({ do: 'playPlaylist', playlist: list.id, place: start + place }))));
    markRows();
    if (list.next == null) return;
    const more = key(null, words.more, async () => {
      more.disabled = true;
      const { status, body } = await link.ask(`playlist?id=${list.id}&from=${list.next}`);
      more.disabled = false;
      if (status !== 200) return say(words.failed, 'close');
      more.remove();
      fill(body, songs, list.next);
    }, 'more');
    one.append(more);
  }

  async function choose(id, quick) {
    const on = quick.getAttribute('aria-pressed') !== 'true';
    lit(quick, on);
    if (await act({ do: 'key', playlist: id, on })) load();
    else lit(quick, !on);
  }

  function close() {
    opened = null;
    one.hidden = true;
    shelf.hidden = false;
    one.replaceChildren();
  }

  async function changed() {
    await load();
    if (opened === null) return;
    const { status, body } = await link.ask(`playlist?id=${opened}`);
    if (opened === null) return;
    if (status === 404) return close();
    if (status !== 200) return;
    const place = view.scrollTop;
    paintOne(body);
    view.scrollTop = place;
  }

  return { build, paint, changed, close, load };
})();

// ---------------------------------------------------------------- Search

const search = (() => {
  let field, clear, heading, songs, none, turn = 0, pause = 0, isPressed = false;

  /// A tap on a song takes the keyboard away before it counts as a tap. If the page moved in
  /// between, the tap would land on something else, so everything stays until it is over.
  function settle() {
    if (!page.classList.contains('typing')) return;
    setTimeout(() => {
      if (isPressed || document.activeElement === field) return;
      page.classList.remove('typing');
      page.style.removeProperty('--high');
    }, 60);
  }

  addEventListener('pointerdown', () => { isPressed = true; }, true);
  for (const end of ['pointerup', 'pointercancel']) addEventListener(end, () => { isPressed = false; settle(); }, true);

  function build() {
    field = make('input', {
      type: 'search', inputmode: 'search', enterkeyhint: 'search', placeholder: words.ask, 'aria-label': words.ask,
      autocomplete: 'off', autocapitalize: 'off', autocorrect: 'off', spellcheck: 'false', maxlength: 200,
    });
    clear = bare('close', words.clear, () => { field.value = ''; look(); field.focus(); }, 18);
    clear.hidden = true;
    field.addEventListener('input', () => { clearTimeout(pause); clear.hidden = !field.value; pause = setTimeout(look, 220); });
    field.addEventListener('focus', () => page.classList.add('typing'));
    field.addEventListener('blur', settle);
    const form = make('form', { class: 'field', role: 'search' }, icon('search'), field, clear);
    form.addEventListener('submit', (event) => { event.preventDefault(); clearTimeout(pause); look(); field.blur(); });
    return make(
      'section', { class: 'view find', hidden: true }, form,
      make('div', { class: 'scroll' }, heading = make('h2', { 'aria-live': 'polite' }), songs = make('ul'), none = make('p', { class: 'none', hidden: true })),
    );
  }

  async function look() {
    const mine = ++turn, asked = field.value.trim();
    clear.hidden = !field.value;
    const { status, body } = await link.ask(`search?q=${encodeURIComponent(asked)}`);
    if (mine !== turn || status !== 200) return;
    text(heading, body.heading);
    songs.replaceChildren(...body.songs.map((song) => row(song, () => act({ do: 'playFound', song: song.id, search: asked }))));
    songs.parentElement.scrollTop = 0;
    const isFound = body.songs.length > 0;
    heading.hidden = !isFound;
    // Nobody has favourites on the first day; the empty field says enough then.
    none.hidden = isFound || !asked;
    text(none, words.noMatch);
    markRows();
  }

  return { build, show() { if (!field.value) look(); } };
})();

// ---------------------------------------------------------------- Sound

const sound = (() => {
  let chosen, strip, bands, line, names = '', quietUntil = 0;
  const place = (gain) => (Math.max(-12, Math.min(12, gain)) + 12) / 24;
  const inDecibels = (gain) => `${gain > 0 ? '+' : ''}${Number(gain.toFixed(1))}`.replace('-', '−');

  function build() {
    line = curve();
    strip = make('div', { class: 'strip', role: 'group', 'aria-label': words.equalizer });
    const board = make('div', { class: 'board' });
    bands = HERTZ.map((hertz, index) => {
      const send = newest((to) => link.ask('do', { do: 'band', band: index, to }));
      const level = make('span', { class: 'level', 'aria-hidden': 'true' });
      const slide = fader({
        label: `${hertz} ${words.hertz}`, min: -12, max: 12, upright: true, says: (gain) => `${inDecibels(gain)} dB`,
        looks: [make('i', { class: 'rail' }), make('i', { class: 'knob' })],
        moved: (gain) => { text(level, inDecibels(gain)); draw(); mark(null); quietUntil = Date.now() + 900; send(gain); },
        left: () => { quietUntil = Date.now() + 900; },
      });
      const name = make('span', { class: 'hertz', 'aria-hidden': 'true', text: hertz });
      [level, slide.element, name].forEach((part, line) => { part.style.gridArea = `${line + 1} / ${index + 1}`; });
      board.append(level, slide.element, name);
      return { level, slide };
    });
    board.append(line.part);
    return make(
      'section', { class: 'view scroll sound', hidden: true },
      make('div', { class: 'panel' }, make('div', { class: 'top' }, make('h1', { text: words.equalizer }), chosen = make('span', { class: 'chosen' })), strip, board),
    );
  }

  const draw = () => line.show(bands.map(({ slide }) => place(slide.value)));

  function mark(preset) {
    text(chosen, preset ?? words.custom);
    for (const element of strip.children) lit(element, element.dataset.name === preset);
  }

  function paint() {
    const { preset, presets, gains } = state.equalizer;
    if (names !== presets.join('\n')) {
      names = presets.join('\n');
      strip.replaceChildren(...presets.map((name) => make(
        'button', { class: 'key preset', 'data-name': name, press: () => { quietUntil = 0; act({ do: 'preset', name }); } },
        make('i', { class: 'dot' }), make('span', { class: 'label', text: name }),
      )));
    }
    if (Date.now() < quietUntil || bands.some(({ slide }) => slide.isHeld)) return;
    gains.forEach((gain, index) => {
      if (!bands[index]) return;
      bands[index].slide.show(gain);
      text(bands[index].level, inDecibels(gain));
    });
    draw();
    mark(preset ?? null);
  }

  return {
    build, paint,
    show() { strip.querySelector('.lit')?.scrollIntoView({ block: 'nearest', inline: 'center' }); },
  };
})();

// ---------------------------------------------------------------- A song into a playlist or the queue

const sheet = (() => {
  let shade, body, before, song;

  const build = () => (shade = make('div', { class: 'shade', hidden: true }, make('button', { class: 'around', 'aria-label': words.close, tabindex: '-1', press: close }), body = make('div', { class: 'sheet', role: 'dialog', 'aria-modal': 'true' })));

  async function open(which) {
    song = which;
    before = document.activeElement;
    const choices = make('div', { class: 'choices' });
    const done = key(null, words.done, close);
    const run = async (command, answer) => { close(); if (await act(command)) say(answer); };
    attribute(body, 'aria-label', song.title);
    body.replaceChildren(
      make('div', { class: 'about' }, cover(`/api/v1/cover?song=${song.id}`), make('span', { class: 'what' }, make('b', { text: song.title }), make('span', { class: 'who', text: song.artist ?? '' })), done),
      make('div', { class: 'line' }, key('after', words.playNext, () => run({ do: 'playNext', song: song.id }, words.playsNext)), key('queue', words.enqueue, () => run({ do: 'enqueue', song: song.id }, words.queued))),
      make('h2', { text: words.addTo }), choices,
    );
    shade.hidden = false;
    for (const part of [head, middle, plate.element]) part.inert = true;
    done.focus({ preventScroll: true });
    const asked = song.id;
    const { status, body: found } = await link.ask(`playlists?song=${asked}`);
    if (song?.id !== asked) return;
    if (status !== 200) return say(words.failed, 'close');
    const open = found.filter((list) => list.takesSongs);
    choices.replaceChildren(...open.map(choice));
    if (!open.length) choices.append(make('p', { class: 'none', text: words.noLists }));
  }

  function choice(list) {
    const length = make('span', { class: 'who', text: list.hasSong ? words.there : list.length });
    const sign = icon(list.hasSong ? 'check' : 'plus');
    const button = make(
      'button', { class: 'to', 'aria-disabled': list.hasSong && 'true', press: async () => {
        if (button.getAttribute('aria-disabled')) return;
        attribute(button, 'aria-disabled', 'true');
        if (!await act({ do: 'add', song: song.id, playlist: list.id })) return attribute(button, 'aria-disabled', null);
        changeIcon(sign, 'check');
        button.classList.add('added');
        text(length, words.there);
      } },
      cassette(list.name, list.colours, true), make('span', { class: 'what' }, make('b', { text: list.name }), length), sign,
    );
    return button;
  }

  function close() {
    if (shade.hidden) return;
    song = null;
    shade.hidden = true;
    for (const part of [head, middle, plate.element]) part.inert = false;
    before?.focus?.({ preventScroll: true });
  }

  return { build, open, close };
})();

// ---------------------------------------------------------------- The plate at the bottom

const plate = (() => {
  let parts, quietUntil = 0;
  const send = newest((to) => link.ask('do', { do: 'volume', to }));

  function build() {
    const slide = fader({
      label: words.volume, max: 100, looks: [make('i', { class: 'rail' }, make('i')), make('i', { class: 'knob' })],
      moved: (to) => { quietUntil = Date.now() + 900; send(to); hear(to); },
      left: () => { quietUntil = Date.now() + 900; },
    });
    const control = (name, label, press, size) => make('button', { class: name, 'aria-label': label, press }, icon(name, size));
    parts = {
      slide, cover: make('span', { class: 'cover', 'aria-hidden': 'true' }, icon('tape')), title: make('b'), artist: make('span', { class: 'who' }), time: make('span', { class: 'length' }),
      previous: control('previous', words.previous, () => act({ do: 'previous' }), 26),
      play: make('button', { class: 'play', press: () => act({ do: state.isPlaying ? 'pause' : 'play' }, { isPlaying: !state.isPlaying }) }, icon('play', 34)),
      next: control('next', words.following, () => act({ do: 'next' }), 26),
      mute: bare('sound', words.mute, () => act({ do: 'mute' }), 24),
      level: make('span', { class: 'level', 'aria-hidden': 'true' }),
    };
    parts.song = make('button', { class: 'song', 'aria-label': words.showSong, press: () => tabs.show('now') }, parts.cover, make('span', { class: 'what' }, parts.title, parts.artist), parts.time);
    parts.tube = make('div', { class: 'tube', role: 'group' }, make('i', { class: 'cap' }), parts.previous, parts.play, parts.next, make('i', { class: 'cap' }));
    parts.element = make('footer', { class: 'plate' }, parts.song, parts.tube, make('div', { class: 'volume' }, parts.mute, slide.element, parts.level));
    return parts.element;
  }

  function hear(level) {
    text(parts.level, String(level));
    changeIcon(parts.mute.firstChild, level ? 'sound' : 'mute');
    attribute(parts.mute, 'aria-label', level ? words.mute : words.unmute);
    parts.mute.classList.toggle('off', !level);
  }

  function paint() {
    const { song, isPlaying } = state;
    text(parts.title, song?.title ?? words.silent);
    text(parts.artist, song?.artist);
    showCover(parts.cover, song?.hasCover ? `/api/v1/cover?key=${song.key}` : null);
    changeIcon(parts.play.firstChild, isPlaying ? 'pause' : 'play');
    attribute(parts.play, 'aria-label', isPlaying ? words.pause : words.play);
    parts.tube.classList.toggle('dim', !isPlaying);
    for (const button of [parts.previous, parts.play, parts.next]) button.disabled = !song;
    if (Date.now() < quietUntil || parts.slide.isHeld) return;
    parts.slide.show(state.volume);
    hear(state.volume);
  }

  return { build, paint, get element() { return parts.element; }, get time() { return parts.time; } };
})();

// ---------------------------------------------------------------- The head, and which view is open

const views = { now, next: queue, lists, find: search, sound };

const tabs = (() => {
  const keys = {}, sections = {};
  let shown = 'now';

  function show(name) {
    if (name === shown && name === 'lists') lists.close();
    shown = name;
    page.dataset.tab = name;
    for (const other of Object.keys(views)) {
      sections[other].hidden = other !== name;
      attribute(keys[other], 'aria-current', other === name && 'page');
    }
    views[name].show?.();
  }

  return {
    get shown() { return shown; },
    show,
    build() {
      const bar = make('nav', { class: 'tabs' });
      for (const [name, view] of Object.entries(views)) {
        sections[name] = view.build();
        bar.append(keys[name] = make('button', { text: words[name], press: () => show(name) }));
      }
      return { bar, sections: Object.values(sections) };
    },
  };
})();

let head, middle, status;

function build() {
  const { bar, sections } = tabs.build();
  const lamp = (words) => make('li', {}, make('i', { class: 'dot' }), make('span', { text: words }));
  status = make('p', { class: 'status' }, make('i', { class: 'lamp' }), make('span', { role: 'status' }));
  head = make('header', {}, status, bar);
  middle = make(
    'main', {}, ...sections,
    make(
      'section', { class: 'panel lost' }, make('h1', { text: words.lost }), make('p', { text: words.lostHint }),
      make('ul', {}, lamp(words.lostWifi), lamp(words.lostAwake), lamp(words.lostOff)),
      key(null, words.again, () => link.retry(), 'main'),
    ),
  );
  app.replaceChildren(head, middle, plate.build(), code.build(), sheet.build(), saying);
  page.lang = words.language;
  tabs.show('now');
}

function paint() {
  const { song, isPlaying } = state;
  text(status.lastChild, isPlaying ? words.playing : words.paused);
  status.firstChild.className = isPlaying ? 'lamp lit' : 'lamp';
  document.title = song ? `${song.title} · MacAMP` : 'MacAMP';
  now.paint();
  plate.paint();
  lists.paint();
  sound.paint();
  markRows();
}

// ---------------------------------------------------------------- A phone the Mac doesn't know

const code = (() => {
  let boxes, note, pad, typed = '', isBusy = false, isLocked = false, poll = 0, silent = 0;

  function build() {
    boxes = make('div', { class: 'boxes', role: 'img', 'aria-label': words.code }, ...Array.from({ length: 6 }, () => make('span')));
    note = make('p', { class: 'note', role: 'status', text: words.codeHint });
    pad = make('div', { class: 'pad' });
    for (const digit of '123456789') pad.append(make('button', { class: 'key', text: digit, press: () => enter(digit) }));
    pad.append(
      make('span'), make('button', { class: 'key', text: '0', press: () => enter('0') }),
      make('button', { class: 'key', 'aria-label': words.delete, press: () => erase() }, icon('delete', 24)),
    );
    return make('section', { class: 'code' }, make('h1', { text: words.code }), note, boxes, pad);
  }

  function paint() {
    [...boxes.children].forEach((box, place) => {
      text(box, typed[place] ?? '');
      box.className = place === typed.length && !isLocked ? 'next' : '';
    });
    boxes.setAttribute('aria-label', `${words.code}: ${typed}`);
    for (const button of pad.querySelectorAll('button')) button.disabled = isLocked;
  }

  function tell(what, isWrong) {
    text(note, what);
    note.classList.toggle('wrong', !!isWrong);
  }

  function erase() {
    if (isBusy) return;
    typed = typed.slice(0, -1);
    paint();
  }

  async function enter(digit) {
    if (isBusy || isLocked || typed.length > 5) return;
    typed += digit;
    if (typed.length === 1 && note.classList.contains('wrong')) tell(words.codeHint);
    paint();
    if (typed.length < 6) return;
    isBusy = true;
    const { status, body } = await link.ask('pair', { code: typed, hasTouch: hasTouch() });
    isBusy = false;
    typed = '';
    if (status === 200) return connect(true);
    if (status === 429) lock(true);
    else if (status === 410) tell(words.noCode, true);
    else if (status === 403 && body?.says) tell(body.says, true);
    else tell(status ? words.failed : words.lost, true);
    paint();
  }

  function lock(isOn) {
    isLocked = isOn;
    tell(isOn ? words.blocked : words.codeHint, isOn);
    paint();
  }

  /// Sees when the Mac takes codes again, and when it is gone.
  async function look() {
    if (document.hidden || isBusy) return;
    const { status, body } = await link.ask('hello', undefined, 2500);
    if (page.dataset.screen !== 'code' || isBusy) return;
    silent = status ? 0 : silent + 1;
    if (silent === 2) return tell(words.lost, true);
    if (!body) return;
    if (body.isPaired) return connect(false);
    if (!!body.blockedSeconds !== isLocked) return lock(!!body.blockedSeconds);
    const hint = [words.noCode, words.lost].includes(note.textContent) && body.takesCode;
    if (hint) tell(words.codeHint);
  }

  document.addEventListener('keydown', (event) => {
    if (page.dataset.screen !== 'code' || event.metaKey || event.ctrlKey || event.altKey) return;
    if (/^[0-9]$/.test(event.key)) enter(event.key);
    if (event.key === 'Backspace') erase();
  });
  document.addEventListener('paste', (event) => {
    if (page.dataset.screen !== 'code') return;
    for (const digit of (event.clipboardData?.getData('text') ?? '').replace(/\D/g, '').slice(0, 6)) enter(digit);
  });

  return {
    build,
    show(what) {
      isConnected = false;
      sheet.close();
      page.dataset.screen = 'code';
      document.title = 'MacAMP';
      typed = '';
      isLocked = false;
      tell(what ?? words.codeHint, !!what);
      paint();
      clearInterval(poll);
      poll = setInterval(look, 3000);
      look();
    },
    hide() { clearInterval(poll); },
  };
})();

const hasTouch = () => navigator.maxTouchPoints > 0;

// ---------------------------------------------------------------- The line

let wasDown = false, isNew = false;

const link = new Link({
  state(next) { told += 1; take(next); },
  up() {
    page.dataset.screen = 'remote';
    if (isNew) say(words.welcome);
    else if (wasDown) say(words.back);
    if (wasDown && state) { queue.changed(); lists.changed(); }
    isNew = wasDown = false;
  },
  down() {
    wasDown = true;
    sheet.close();
    page.dataset.screen = 'lost';
    text(status.lastChild, words.looking);
    status.firstChild.className = 'lamp wait';
  },
  stranger: () => code.show(),
});

function connect(isFirst) {
  code.hide();
  isNew = isFirst;
  isConnected = true;
  if (page.dataset.screen === 'code') page.dataset.screen = 'wait';
  link.start();
}

/// A phone in a pocket holds no line open. The Mac may go to sleep then, and shows it as
/// not connected.
document.addEventListener('visibilitychange', () => {
  if (!isConnected) return;
  if (document.hidden) link.stop();
  else link.start();
});
window.addEventListener('pageshow', (event) => { if (event.persisted && isConnected) link.start(); });
window.addEventListener('online', () => link.retry());
document.addEventListener('keydown', (event) => { if (event.key === 'Escape') sheet.close(); });
setInterval(() => { if (!document.hidden && page.dataset.screen === 'remote') now.tick(); }, 250);

/// The keyboard of an iPhone lies over the page instead of making it smaller.
window.visualViewport?.addEventListener('resize', () => {
  const { height } = window.visualViewport;
  if (page.classList.contains('typing') && window.innerHeight - height > 120) page.style.setProperty('--high', `${height}px`);
  else page.style.removeProperty('--high');
});

/// The picture on the Mac holds an address of numbers, which every phone finds but the
/// router may give away tomorrow. Where the Mac's name works too, the phone is better off
/// there. Away from home, through Tailscale, it doesn't.
async function moveToName(address, token) {
  const { hostname } = location;
  const isTailscale = /^100\.(6[4-9]|[7-9]\d|1[01]\d|12[0-7])\./.test(hostname);
  if (!address || !/^\d+(\.\d+){3}$/.test(hostname) || isTailscale || hostname.startsWith('127.')) return false;
  const giveUp = new AbortController();
  const alarm = setTimeout(() => giveUp.abort(), 1500);
  try {
    const answer = await fetch(`${address}/api/v1/hello`, { signal: giveUp.signal, cache: 'no-store' });
    if (!answer.ok) return false;
    location.replace(`${address}/#t=${encodeURIComponent(token)}`);
    return true;
  } catch {
    return false;
  } finally {
    clearTimeout(alarm);
  }
}

/// Asks until there is an answer.
async function insist(what) {
  for (;;) {
    const { status, body } = await link.ask(what, undefined, 5000);
    if (status === 200 && body) return body;
    await new Promise((next) => setTimeout(next, 1500));
  }
}

async function begin() {
  try { wear(localStorage.getItem('look') ?? 'neon'); } catch { /* A private window. */ }
  // It is good for one phone and one time, so it needn't stay in the address.
  const token = new URLSearchParams(location.hash.slice(1)).get('t');
  if (location.hash) history.replaceState(null, '', location.pathname);
  words = await insist('words');
  build();
  const hello = await insist('hello');
  if (token) {
    if (await moveToName(hello.lastingAddress, token)) return;
    const { status } = await link.ask('pair', { token, hasTouch: hasTouch() });
    if (status === 200) return connect(true);
    if (!hello.isPaired) return code.show(words.noCode);
  }
  if (hello.isPaired) connect(false);
  else code.show();
}

window.addEventListener('hashchange', () => { if (location.hash.includes('t=')) location.reload(); });
begin();
