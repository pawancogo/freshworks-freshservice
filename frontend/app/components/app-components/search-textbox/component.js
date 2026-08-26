
// We have excluded this file in production build. Need to revisite this codebase

import Component from '@ember/component';
import { get, set, computed } from '@ember/object';
import { oneWay } from '@ember/object/computed';

export default Component.extend({
  classNames: ['search'],
  classNameBindings: ['loading:--loading'],
  loading: false,

  defaultValue: '',
  val: oneWay('defaultValue'),
  showClear: computed('val', function () {
    return this.val.length > 0;
  }),

  onKeyup() {},
  onEnter() {},
  onClear() {},

  actions: {
    clear() {
      get(this, 'onClear')('');
      set(this, 'val', '');
    }
  }
});
