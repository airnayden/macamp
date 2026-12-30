// The parts the page is put together from: elements, icons, cassettes and faders.
//
// Titles and names come from the listener's files, so text only ever goes in as text, never
// as HTML. Styles are set from here and not in attributes, which the Mac's
// Content-Security-Policy would refuse.

const SVG = 'http://www.w3.org/2000/svg';

/// `make('button', { class: 'key', press: f, 'aria-label': 'Play' }, icon('play'), 'Play')`
///
/// `press` is a click, `text` the content; `null`, `undefined` and `false` leave an attribute
/// out.
export function make(tag, given = {}, ...inside) {
  const element = document.createElement(tag);
  if (tag === 'button') element.type = 'button';
  for (const [name, value] of Object.entries(given)) {
    if (name === 'press') element.addEventListener('click', value);
    else if (name === 'text') element.textContent = value;
    else attribute(element, name, value);
  }
  element.append(...inside.filter((part) => part !== null && part !== undefined));
  return element;
}

export function attribute(element, name, value) {
  if (value === null || value === undefined || value === false) element.removeAttribute(name);
  else if (element.getAttribute(name) !== String(value)) element.setAttribute(name, value === true ? '' : value);
}

export function text(element, value) {
  const wanted = value ?? '';
  if (element.textContent !== wanted) element.textContent = wanted;
}

/// Says to the eye and to VoiceOver that a key is on.
export function lit(key, isOn) {
  key.classList.toggle('lit', isOn);
  attribute(key, 'aria-pressed', isOn ? 'true' : 'false');
}

function draw(tag, given = {}, ...inside) {
  const element = document.createElementNS(SVG, tag);
  for (const [name, value] of Object.entries(given)) element.setAttribute(name, value);
  element.append(...inside);
  return element;
}

/// One of the pictures `index.html` keeps.
export function icon(name, size = 22) {
  return draw(
    'svg', { class: `icon i-${name}`, width: size, height: size, 'aria-hidden': 'true' },
    draw('use', { href: `#i-${name}` }),
  );
}

export function changeIcon(svg, name) {
  const wanted = `#i-${name}`;
  if (svg.firstChild.getAttribute('href') !== wanted) svg.firstChild.setAttribute('href', wanted);
}

/// A playlist, as the cassette it is on the Mac. `small` leaves the lettering out.
export function cassette(name, colours, small = false) {
  const [band, stripe, shell] = colours;
  const reel = (x) => [
    draw('circle', { cx: x, cy: 58, r: 9, fill: '#F4ECDC' }), draw('circle', { cx: x, cy: 58, r: 4, fill: '#14101A' }),
  ];
  const lettering = (given, words) => {
    const element = draw('text', { 'font-weight': 700, 'font-family': 'Play, sans-serif', ...given });
    element.textContent = words;
    return element;
  };
  // Twenty letters are as many as the label takes; the whole name stands below.
  const short = [...name].length > 20 ? `${[...name].slice(0, 19).join('').trim()}…` : name;
  return draw(
    'svg', { class: 'cassette', viewBox: '0 0 160 101', 'aria-hidden': 'true' },
    draw('rect', { x: .5, y: .5, width: 159, height: 100, rx: 7, fill: '#26222B', stroke: '#57505F' }),
    draw('rect', { x: 10, y: 8, width: 140, height: 68, rx: 4, fill: '#F4ECDC' }),
    draw('rect', { x: 10, y: 55, width: 140, height: 7, fill: band }),
    draw('rect', { x: 10, y: 62, width: 140, height: 7, fill: stripe }),
    draw('path', { d: 'M10 69h140v3a4 4 0 01-4 4H14a4 4 0 01-4-4z', fill: shell }),
    draw('rect', { x: 15, y: 13, width: 12, height: 12, rx: 2, fill: shell }),
    ...(small ? [] : [
      lettering({ x: 21, y: 22.5, 'font-size': 9.5, fill: '#fff', 'text-anchor': 'middle' }, 'A'),
      lettering({ x: 32, y: 22.5, 'font-size': 10, fill: '#2A1838' }, short),
    ]),
    draw('rect', { x: 32, y: 41, width: 96, height: 33, rx: 16.5, fill: '#14101A', stroke: '#CFC3AB' }),
    ...reel(53), ...reel(107),
    draw('path', { d: 'M40 100l5-16h70l5 16z', fill: '#1B181F', stroke: '#4A4452' }),
  );
}

/// How loud the song is along its way, twice: what is past, and all of it.
export function wave() {
  const all = draw('path', { class: 'all' }), past = draw('path', { class: 'past', fill: 'url(#past-neon)' });
  const sheet = (path, name) => draw(
    'svg', { class: `wave ${name}`, viewBox: '0 0 720 46', preserveAspectRatio: 'none', 'aria-hidden': 'true' }, path,
  );
  const front = sheet(past, 'front');
  let drawn = '';
  return {
    parts: [sheet(all, 'behind'), front],
    /// `levels` are `0...100`; without any the line is low and even.
    show(levels) {
      const steps = levels?.length ? levels : Array(72).fill(9);
      const wide = 720 / steps.length;
      const path = steps.map((level, place) => {
        const height = (Math.max(6, Math.min(100, level)) * .46).toFixed(1);
        return `M${(place * wide).toFixed(1)} 46h${(wide * .64).toFixed(1)}v-${height}h-${(wide * .64).toFixed(1)}z`;
      }).join('');
      if (path === drawn) return;
      drawn = path;
      all.setAttribute('d', path);
      past.setAttribute('d', path);
    },
    past(part) { front.style.clipPath = `inset(-6px ${((1 - part) * 100).toFixed(2)}% -6px -2px)`; },
  };
}

/// The line through the faders of the equalizer.
export function curve() {
  const line = draw('path', { fill: 'none', 'vector-effect': 'non-scaling-stroke' });
  return {
    part: draw('svg', { class: 'curve', viewBox: '0 0 100 100', preserveAspectRatio: 'none', 'aria-hidden': 'true' }, line),
    /// `places` are `0...1` from the bottom.
    show(places) {
      const wide = 100 / places.length;
      const dots = places.map((place, index) => [(index + .5) * wide, (1 - place) * 100]);
      line.setAttribute('d', dots.map(([x, y], index) => {
        if (!index) return `M${x.toFixed(2)} ${y.toFixed(2)}`;
        const middle = (x - wide / 2).toFixed(2);
        return `C${middle} ${dots[index - 1][1].toFixed(2)} ${middle} ${y.toFixed(2)} ${x.toFixed(2)} ${y.toFixed(2)}`;
      }).join(''));
    },
  };
}

/// A fader. The finger moves the whole of it, and a range input underneath is there for the
/// keyboard and for VoiceOver: on its own it could only be taken by its knob, and only
/// exactly there.
///
/// `moved` runs along the way, `left` once at the end.
export function fader({ label, min = 0, max, step = 1, upright = false, says = String, looks = [], moved, left }) {
  const input = make('input', { type: 'range', min, max, step, 'aria-label': label });
  const element = make('div', { class: upright ? 'fader upright' : 'fader' }, input, ...looks);
  let limit = max, value = min, held = null, isHeld = false;

  const place = () => (limit > min ? (value - min) / (limit - min) : 0);
  const draw = () => {
    element.style.setProperty('--at', place().toFixed(4));
    input.value = value;
    attribute(input, 'aria-valuetext', says(value));
  };
  const where = (event) => {
    const box = element.getBoundingClientRect();
    return upright ? 1 - (event.clientY - box.top) / box.height : (event.clientX - box.left) / box.width;
  };
  const set = (part) => {
    const wanted = min + Math.min(1, Math.max(0, part)) * (limit - min);
    const next = Math.min(limit, Math.max(min, Math.round(wanted / step) * step));
    if (next === value) return;
    value = next;
    draw();
    moved?.(value);
  };
  const let_go = () => {
    if (!isHeld) return;
    isHeld = false;
    left?.(value);
  };

  element.addEventListener('pointerdown', (event) => {
    if (event.button || input.disabled) return;
    event.preventDefault();
    element.setPointerCapture?.(event.pointerId);
    const box = element.getBoundingClientRect(), at = where(event);
    // On the knob the finger takes it along from where it is; beside it, it calls it over.
    held = Math.abs(at - place()) * (upright ? box.height : box.width) < 24 ? at - place() : 0;
    isHeld = true;
    set(at - held);
  });
  element.addEventListener('pointermove', (event) => { if (isHeld) set(where(event) - held); });
  for (const end of ['pointerup', 'pointercancel', 'lostpointercapture']) element.addEventListener(end, let_go);
  input.addEventListener('input', () => { value = Number(input.value); draw(); moved?.(value); });
  input.addEventListener('change', () => left?.(Number(input.value)));

  draw();
  return {
    element, input,
    get isHeld() { return isHeld; },
    get value() { return value; },
    /// What the Mac says; not while a finger says something else.
    show(next, end = limit) {
      if (isHeld) return;
      if (end !== limit) { limit = end; input.max = end; }
      if (next === value && end === limit && input.value === String(value)) { element.style.setProperty('--at', place().toFixed(4)); return; }
      value = Math.min(limit, Math.max(min, next));
      draw();
    },
  };
}

/// `3:07`, `1:02:45`
export function clock(seconds) {
  const whole = Math.max(0, Math.floor(seconds || 0));
  const two = (number) => String(number).padStart(2, '0');
  const hours = Math.floor(whole / 3600), minutes = Math.floor(whole / 60) % 60;
  return hours ? `${hours}:${two(minutes)}:${two(whole % 60)}` : `${minutes}:${two(whole % 60)}`;
}

/// The cover of a song in a list. It is asked for when it comes into sight, and never more
/// than two at a time: a browser keeps six lines to the Mac at the most, and a press on Pause
/// must not have to wait behind a cover that is being looked up on the internet.
const waiting = [];
let loading = 0;
const sight = 'IntersectionObserver' in window ? new IntersectionObserver((entries) => {
  for (const { isIntersecting, target } of entries) {
    const place = waiting.indexOf(target);
    if (isIntersecting && place < 0) waiting.push(target);
    if (!isIntersecting && place >= 0) waiting.splice(place, 1);
  }
  loadCovers();
}, { rootMargin: '120px' }) : null;

function loadCovers() {
  while (loading < 2 && waiting.length) {
    const image = waiting.shift();
    sight?.unobserve(image);
    loading += 1;
    const over = () => { loading -= 1; loadCovers(); };
    image.addEventListener('load', () => { image.classList.add('here'); over(); }, { once: true });
    image.addEventListener('error', over, { once: true });
    image.src = image.dataset.src;
  }
}

/// `address` is `null` for a song that can't have one.
export function cover(address, kind = '') {
  const box = make('span', { class: `cover ${kind}`, 'aria-hidden': 'true' }, icon('tape'));
  if (!address) return box;
  const image = make('img', { alt: '', draggable: 'false', 'data-src': address });
  box.append(image);
  if (sight) sight.observe(image);
  else { waiting.push(image); loadCovers(); }
  return box;
}

/// A cover that changes with the song: the one in place stays until the next is here.
export function showCover(box, address) {
  if ((box.dataset.shows ?? '') === (address ?? '')) return;
  box.dataset.shows = address ?? '';
  const old = [...box.querySelectorAll('img')];
  if (!address) return old.forEach((image) => image.remove());
  const image = make('img', { alt: '', draggable: 'false' });
  image.addEventListener('load', () => {
    if (box.dataset.shows !== address) return image.remove();
    image.classList.add('here');
    old.forEach((other) => other.remove());
  });
  image.addEventListener('error', () => {
    image.remove();
    if (box.dataset.shows === address) old.forEach((other) => other.remove());
  });
  image.src = address;
  box.append(image);
}
