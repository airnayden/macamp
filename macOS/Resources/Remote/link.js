// The line to the Mac: asks it things, tells it what to do, and listens to what changes.
//
// It never gives up. A phone goes to sleep in a pocket, the Wi-Fi drops, the Mac restarts:
// the page has to be right again by itself, without anybody loading it anew.

const API = '/api/v1/';
/// The Mac says something at least every eight seconds.
const SILENCE = 20000;
/// A line that is back sooner than this was never worth a word.
const PATIENCE = 4000;

export class Link {
  /// `state` runs with everything the Mac tells, `up` and `down` when the line comes and
  /// goes, `stranger` when this phone has no key, or none any more.
  constructor({ state, up, down, stranger }) {
    this.on = { state, up, down, stranger };
    this.isUp = false;
    this.isWanted = false;
    this.lastWord = 0;
  }

  /// `{ status, body }`; `status` is 0 when nobody answered.
  async ask(what, body, patience = 12000) {
    const giveUp = new AbortController();
    const alarm = setTimeout(() => giveUp.abort(), patience);
    try {
      const answer = await fetch(API + what, {
        method: body === undefined ? 'GET' : 'POST',
        headers: body === undefined ? {} : { 'Content-Type': 'application/json' },
        body: body === undefined ? undefined : JSON.stringify(body),
        credentials: 'same-origin', cache: 'no-store', signal: giveUp.signal,
      });
      let said = null;
      try { said = await answer.json(); } catch { /* It has nothing to say but the number. */ }
      if (answer.status === 401 && this.isWanted) this.lose();
      return { status: answer.status, body: said };
    } catch {
      return { status: 0, body: null };
    } finally {
      clearTimeout(alarm);
    }
  }

  /// Starts to listen, and goes on until `stop`.
  start() {
    this.isWanted = true;
    this.listen();
    clearInterval(this.watch);
    this.watch = setInterval(() => {
      if (!this.isWanted || document.hidden) return;
      if (Date.now() - this.lastWord > SILENCE) { this.fall(); this.listen(); }
    }, 1000);
  }

  stop() {
    this.isWanted = false;
    clearInterval(this.watch);
    clearTimeout(this.again);
    clearTimeout(this.doubt);
    this.doubt = null;
    this.source?.close();
    this.source = null;
  }

  /// Now, not at the next turn.
  retry() {
    if (this.isWanted) this.listen();
  }

  listen() {
    clearTimeout(this.again);
    this.source?.close();
    const source = this.source = new EventSource(`${API}events`);
    this.lastWord = Date.now();
    source.addEventListener('state', (event) => {
      if (source !== this.source) return;
      this.hear();
      this.on.state(JSON.parse(event.data));
    });
    source.addEventListener('beat', () => { if (source === this.source) this.hear(); });
    source.addEventListener('error', () => {
      if (source !== this.source) return;
      this.waver();
      // The browser tries again by itself after a line that broke, but not after a refusal.
      if (source.readyState === EventSource.CLOSED) this.findOut();
    });
  }

  hear() {
    this.lastWord = Date.now();
    clearTimeout(this.doubt);
    this.doubt = null;
    if (this.isUp) return;
    this.isUp = true;
    this.on.up();
  }

  waver() {
    this.doubt ??= setTimeout(() => this.fall(), PATIENCE);
  }

  fall() {
    clearTimeout(this.doubt);
    this.doubt = null;
    this.isUp = false;
    this.on.down();
  }

  async findOut() {
    const { status, body } = await this.ask('hello', undefined, 4000);
    if (!this.isWanted) return;
    if (status === 200 && !body?.isPaired) return this.lose();
    clearTimeout(this.again);
    this.again = setTimeout(() => this.isWanted && this.listen(), 1500);
  }

  lose() {
    this.stop();
    this.isUp = false;
    this.on.stranger();
  }
}

/// Sends the newest of many values, one at a time: a fader moves faster than the Wi-Fi.
export function newest(send) {
  let isBusy = false, next = null;
  return async function put(value) {
    next = { value };
    if (isBusy) return;
    isBusy = true;
    while (next) {
      const { value: now } = next;
      next = null;
      await send(now);
    }
    isBusy = false;
  };
}
