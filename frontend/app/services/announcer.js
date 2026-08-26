import Service from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { A } from '@ember/array';
import { alias } from '@ember/object/computed';
import { timeout } from 'ember-concurrency';

const MAX_CONCURRENT_MESSAGES = 3;
const DEFAULT_TONE = 'polite';

export default class AnnouncerService extends Service {
  @tracked messages = A([]);
  maxMessageLimit = MAX_CONCURRENT_MESSAGES;

  async announce(message, { delay = 0, tone = DEFAULT_TONE } = {}) {
    let _msgs = this.messages;
    
    delay && await timeout(delay);

    _msgs.pushObject({ message, tone });

    (_msgs.length > this.maxMessageLimit) && _msgs.shift();
    this.set('messages', _msgs);
  }

  @alias('announce') a;

  immediate(message) {
    this.announce(message, { tone: 'assertive' });
  }
}
